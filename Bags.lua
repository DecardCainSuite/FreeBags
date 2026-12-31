-- Free Bags - all bags in one window, and the bank in a second one (0.3).
--
-- Read in EllesmereUI's Bags (no code copied):
--   * a slot is the game's own item button (ContainerFrameItemButtonTemplate) on a parent frame that carries the
--     bag ID; the button carries the slot. Using, moving and selling items then go through the game's own code;
--   * secure buttons are never created in combat: the pool is made at login (bank: when it opens), and a missing
--     one waits for combat end;
--   * the game's bag windows are kept closed out of sight (moved into a hidden frame), except Forever's keyring;
--     the game's bank window too, while the bank is open (closing ours closes the bank);
--   * opening and closing follow the game's own functions through post-hooks (ToggleBackpack, ToggleBag, OpenAllBags,
--     CloseAllBags, ToggleAllBags); one key press can call several of them (ToggleAllBags calls OpenAllBags or
--     CloseAllBags inside): 0.3.1 remembers whether the window was open at the first call of the frame and every
--     call of that frame works from it (0.3.0 could open then close at once: "nothing shows").

local ADDON, ns = ...
local UI = LibStub("LibFreeUI-1.0")
local LFM = LibStub("LibFreeMedia-1.0", true)
local C = UI.C

local slots, parents = {}, {}
local query = ""
local hookFrame, startShown = -1, false
local pendingCombat = false
local win, bankWin
local hidden

local function P() return ns.P() end

-- ------------------------------------------------------------ bag lists
local function BagList()
    local out = {}
    for b = 0, (NUM_BAG_SLOTS or 4) do out[#out + 1] = b end
    local rb = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
    if rb and rb > (NUM_BAG_SLOTS or 4) then out[#out + 1] = rb end
    return out
end
ns.BagList = BagList

-- 0.6.0: Forever's bank is the base bank plus up to eight bank bags, each one a Characterbanktab container
-- (ElvUI: tab 1 = the base bank, tabs 2-9 = the bank bags; 6 to 14 when the client names no ID). The keyring and
-- the reagent bag are never bank containers: 0.5.x listed them, so the keys showed in the bank window.
-- Pure apart from reading the client's IDs. Returns the 9 tab IDs in order (nil-free).
function ns.BankTabIDs()
    local E = Enum and Enum.BagIndex or {}
    local out = {}
    for k = 1, 9 do out[k] = E["CharacterBankTab_" .. k] or (5 + k) end
    return out
end
function ns.BankList()
    local E = Enum and Enum.BagIndex or {}
    local out, seen = {}, {}
    local function add(id)
        if id == nil or seen[id] or id == E.Keyring or id == E.ReagentBag then return end
        seen[id] = true; out[#out + 1] = id
    end
    add(E.Bank or BANK_CONTAINER or -1)
    for k, id in ipairs(ns.BankTabIDs()) do
        -- a bank bag the character has not bought (or a tab the client does not show) has no slots: skipped
        if not (ns.bankHidden and ns.bankHidden[k]) then add(id) end
    end
    return out
end

-- 0.6.0: a diagnosis for the developer (/fbags banks): the bank containers and the keyring's ID as the client gives them
function ns.BankDiag()
    local E = Enum and Enum.BagIndex or {}
    ns.Print("keyring ID = " .. tostring(E.Keyring) .. " · reagent bag ID = " .. tostring(E.ReagentBag) .. " · Bank ID = " .. tostring(E.Bank or BANK_CONTAINER))
    local ids = { E.Bank or BANK_CONTAINER or -1 }
    for _, id in ipairs(ns.BankTabIDs()) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do
        ns.Print("  container " .. tostring(id) .. ": " .. (C_Container.GetContainerNumSlots(id) or 0) .. " slots" ..
            (id == E.Keyring and "  (keyring, excluded)" or ""))
    end
    local n = C_Container.GetContainerNumSlots(E.Keyring or -2) or 0
    ns.Print("  keyring slots: " .. n)
end

-- 0.6.2: the Sort buttons' diagnosis (/fbags sortdiag). Counts the slots the client reports as locked in each list,
-- so that a "locked" refusal can be matched to what is really locked. Reads only; changes nothing.
local function CountLocked(list)
    local locked, total = 0, 0
    for _, bag in ipairs(list) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            total = total + 1
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.isLocked then locked = locked + 1 end
        end
    end
    return locked, total
end
ns.CountLocked = CountLocked

-- Set by each Sort click: what the click asked the client to do, and the locked slots it saw at that moment.
ns.lastSort = nil

function ns.SortDiag()
    local function state(btn)
        if not btn then return "none" end
        return "shown=" .. tostring(btn:IsShown()) .. " enabled=" .. tostring(btn.IsEnabled and btn:IsEnabled())
    end
    ns.Print("sort · combat=" .. tostring(InCombatLockdown()) .. " · bags " .. state(win and win.sortB) ..
        " · bank " .. state(bankWin and bankWin.sortB) .. " (bank window shown=" .. tostring(bankWin and bankWin:IsShown()) .. ")")
    local focus = GetMouseFocus and GetMouseFocus()
    local CC = C_Container or {}
    ns.Print("  sort calls: SortBank=" .. tostring(CC.SortBank ~= nil) .. " SortBankBags=" .. tostring(CC.SortBankBags ~= nil) ..
        " SortBags=" .. tostring(CC.SortBags ~= nil))
    if CC.GetBackpackAutosortDisabled and CC.GetBankAutosortDisabled then
        ns.Print("  autosort disabled: backpack=" .. tostring(CC.GetBackpackAutosortDisabled()) .. " bank=" .. tostring(CC.GetBankAutosortDisabled()))
    end
    ns.Print("  mouse focus: " .. tostring(focus and (focus:GetName() or "(unnamed frame)") or "none"))
    local bl, bt = CountLocked(BagList())
    local kl, kt = CountLocked(ns.BankList())
    ns.Print("  bag slots locked: " .. bl .. " / " .. bt .. " · bank slots locked: " .. kl .. " / " .. kt)
    if C_Bank and C_Bank.FetchBankLockedReason and Enum and Enum.BankType then
        for _, name in ipairs({ "Character", "Account" }) do
            local bt2 = Enum.BankType[name]
            if bt2 ~= nil then
                local ok, reason = pcall(C_Bank.FetchBankLockedReason, bt2)
                ns.Print("  C_Bank.FetchBankLockedReason(" .. name .. ") = " .. (ok and tostring(reason) or ("error: " .. tostring(reason))))
            end
        end
    else
        ns.Print("  C_Bank.FetchBankLockedReason: not available")
    end
    local s = ns.lastSort
    if s then
        ns.Print("  last sort click: " .. s.where .. " · " .. s.when .. " · locked seen " .. s.locked .. " / " .. s.total ..
            " · " .. s.result .. " · contents order " .. tostring(s.changed) .. " 2 s later")
    else
        ns.Print("  last sort click: none this session")
    end
end

-- What is in each slot, in order (item IDs only): compared before and after a sort to tell whether the order changed
local function Fingerprint(list)
    local parts = {}
    for _, bag in ipairs(list) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            parts[#parts + 1] = info and tostring(info.itemID or info.hyperlink or "?") or "-"
        end
    end
    return table.concat(parts, ",")
end

-- Sorts through the client's own function, recording what was locked when the click was made, and whether the
-- slots' contents changed order a moment later ("changed" / "unchanged"; "unknown" when no timer is available).
local function RunSort(where, list, fn)
    local locked, total = CountLocked(list)
    local before = Fingerprint(list)
    local ok, err = pcall(fn)
    local rec = { where = where, when = date and date("%H:%M:%S") or "?", locked = locked, total = total,
                  result = ok and "called the client's sort" or ("error: " .. tostring(err)), changed = "pending" }
    ns.lastSort = rec
    if not ok then rec.changed = "unknown"; error(err, 0) end
    if C_Timer and C_Timer.After then
        C_Timer.After(2, function()
            rec.changed = (Fingerprint(list) ~= before) and "changed" or "unchanged"
        end)
    else
        rec.changed = "unknown"
    end
end
ns.RunSort = RunSort

-- ------------------------------------------------------------ pure helpers
-- 0.5.1: the search box reads two things. Item-level operators (ilvl>=600, ilvl<500, ilvl=580, ilvl:580-600, the
-- range inclusive; several apply together) and the rest, which is the name or type text. Returns
-- { text = "lowercase text, trimmed", ilvl = true when an operator was read, lo = lowest level or nil, hi = highest or nil }
function ns.ParseQuery(q)
    local low = (q or ""):lower()
    local out = { ilvl = false }
    local function bound(l, h)
        out.ilvl = true
        if l and (out.lo == nil or l > out.lo) then out.lo = l end
        if h and (out.hi == nil or h < out.hi) then out.hi = h end
    end
    -- ranges first, so that "ilvl:580-600" is not read as "ilvl:580"
    low = low:gsub("ilvl%s*:%s*(%d+)%s*%-%s*(%d+)", function(a, b)
        a, b = tonumber(a), tonumber(b)
        if a > b then a, b = b, a end
        bound(a, b); return " "
    end)
    low = low:gsub("ilvl%s*>=%s*(%d+)", function(a) bound(tonumber(a), nil); return " " end)
    low = low:gsub("ilvl%s*<=%s*(%d+)", function(a) bound(nil, tonumber(a)); return " " end)
    low = low:gsub("ilvl%s*>%s*(%d+)", function(a) bound(tonumber(a) + 1, nil); return " " end)
    low = low:gsub("ilvl%s*<%s*(%d+)", function(a) bound(nil, tonumber(a) - 1); return " " end)
    low = low:gsub("ilvl%s*[:=]%s*(%d+)", function(a) a = tonumber(a); bound(a, a); return " " end)
    out.text = low:gsub("%s+", " "):match("^%s*(.-)%s*$")
    return out
end
-- does an item match the search? name or type text (case-insensitive) and, when the query has an item-level
-- operator, the item's level (ilvl: nil when unknown, never matches). An empty query matches all.
function ns.Matches(q, name, kind, ilvl)
    local f = ns.ParseQuery(q)
    if f.text == "" and not f.ilvl then return true end
    if f.ilvl then
        if type(ilvl) ~= "number" or (f.lo and ilvl < f.lo) or (f.hi and ilvl > f.hi) then return false end
    end
    if f.text == "" then return true end
    name, kind = ns.Str(name), ns.Str(kind)   -- secret values are never compared
    if name and name:lower():find(f.text, 1, true) then return true end
    if kind and kind:lower():find(f.text, 1, true) then return true end
    return false
end
-- the item's level from its link: nil when unknown or secret (never compared or printed then)
function ns.ItemLevelOf(link)
    if not link or not (C_Item and C_Item.GetDetailedItemLevelInfo) then return nil end
    local ok, v = pcall(C_Item.GetDetailedItemLevelInfo, link)
    if not ok or ns.IsSecret(v) or type(v) ~= "number" then return nil end
    return v
end
-- grid position of the i-th slot (1-based) -> x, y offsets
function ns.SlotXY(i, cols, size, gap)
    local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
    return col * (size + gap), -row * (size + gap)
end
-- next position when a new bag starts a new row (split mode): i = slots placed so far
function ns.NextRowStart(i, cols)
    if i % cols == 0 then return i end
    return i + (cols - i % cols)
end
-- pure (0.3.1): the groups of slots of the bag window, in order. normal = list of bag IDs (backpack, bags, maybe
-- the reagent bag); reagent = the reagent bag's ID (or nil); split = the reagent bag apart; keyring = keyring ID shown
-- (or nil). Returns { { bags = {...}, label = nil | "Reagents" | "Keyring", key = "main" | "reagent" | "keyring" } }
function ns.Sections(normal, reagent, split, keyring)
    local main, out = {}, {}
    for _, b in ipairs(normal) do if not (split and b == reagent) then main[#main + 1] = b end end
    out[1] = { bags = main, key = "main" }
    if split and reagent then
        local has = false
        for _, b in ipairs(normal) do if b == reagent then has = true end end
        if has then out[#out + 1] = { bags = { reagent }, label = "Reagents", key = "reagent" } end
    end
    if keyring then out[#out + 1] = { bags = { keyring }, label = "Keyring", key = "keyring" } end
    return out
end
-- pure (0.4.1): what a special bag holds, from its family bits (0 = any item)
local FAMILIES = { { 1, "arrows" }, { 2, "bullets" }, { 4, "soul shards" }, { 8, "leatherworking" }, { 16, "inscription" },
                   { 32, "herbs" }, { 64, "enchanting" }, { 128, "engineering" }, { 256, "keys" }, { 512, "gems" },
                   { 1024, "mining" }, { 2048, "soulbound gear" }, { 32768, "fishing" }, { 65536, "cooking" } }
function ns.FamilyText(family)
    family = tonumber(family) or 0
    if family == 0 then return nil end
    local out = {}
    for _, f in ipairs(FAMILIES) do
        if math.floor(family / f[1]) % 2 == 1 then out[#out + 1] = f[2] end
    end
    if #out == 0 then return "special items" end
    return table.concat(out, ", ")
end
-- pure (0.4.1): split bags into normal ones and special ones (quiver, ammo pouch, soul bag...) given familyOf(bag)
function ns.SplitSpecial(bags, familyOf)
    local normal, special = {}, {}
    for _, b in ipairs(bags) do
        local f = familyOf(b) or 0
        if f ~= 0 then special[#special + 1] = { bag = b, family = f } else normal[#normal + 1] = b end
    end
    return normal, special
end
local function BagFamily(bag)
    if bag == 0 or not C_Container.GetContainerNumFreeSlots then return 0 end
    local ok, _, fam = pcall(C_Container.GetContainerNumFreeSlots, bag)
    return ok and tonumber(fam) or 0
end
local function BagTitle(bag)
    local n = (C_Container.GetBagName and C_Container.GetBagName(bag)) or (GetBagName and GetBagName(bag))
    return n or "Special bag"
end
-- height of the band between two groups (label + line)
ns.SECTION_GAP = 20
-- 0.4.0: categories (as Baganator / AdiBags): the bags' items in labelled groups, in this order, empty slots last.
-- Item classes (Enum.ItemClass): 0 consumable, 1 container, 2 weapon, 4 armor, 5 reagent, 6 projectile, 7 trade goods,
-- 9 recipe, 11 quiver, 12 quest, 13 key, 15 miscellaneous.
ns.CATEGORIES = {
    { key = "new", label = "New" }, { key = "quest", label = "Quest items" }, { key = "equip", label = "Equipment" },
    { key = "consum", label = "Consumables" }, { key = "trade", label = "Trade goods and reagents" },
    { key = "ammo", label = "Ammunition and bags" }, { key = "other", label = "Other" }, { key = "junk", label = "Junk" },
}
-- pure: the category key of an item (quality, classID, quest item?, new?)
function ns.Category(quality, classID, isQuest, isNew)
    if isNew then return "new" end
    if isQuest or classID == 12 then return "quest" end   -- before junk: a grey quest item stays a quest item
    if quality == 0 then return "junk" end
    if classID == 2 or classID == 4 then return "equip" end
    if classID == 0 then return "consum" end
    if classID == 5 or classID == 7 or classID == 9 then return "trade" end
    if classID == 1 or classID == 6 or classID == 11 then return "ammo" end
    return "other"
end
-- pure: order inside a category: better quality first, then name, then place in the bags
function ns.CategoryLess(a, b)
    if (a.q or 0) ~= (b.q or 0) then return (a.q or 0) > (b.q or 0) end
    if (a.name or "") ~= (b.name or "") then return (a.name or "") < (b.name or "") end
    return a.order < b.order
end


function ns.MoneyText(c)
    c = math.floor(c or 0)
    return string.format("|cffffd25a%dg|r |cffc7c7cf%ds|r |cffeda55f%dc|r", math.floor(c / 10000), math.floor(c / 100) % 100, c % 100)
end

-- new items: our own count per item, taken at login. An item is new when you now have more of it than at login
-- (or than when you last hovered it). The game's own "new item" flags came back on every slot at each /reload on
-- Forever, and sorting or moving items does not change the counts.
-- pure: totals = { [itemID] = count now }, base = { [itemID] = count known }; lowers base when you have fewer
function ns.NewCounts(totals, base)
    local new = {}
    for id, n in pairs(totals) do
        local b = base[id]
        if b == nil then new[id] = true
        elseif n < b then base[id] = n
        elseif n > b then new[id] = true end
    end
    for id in pairs(base) do if not totals[id] then base[id] = 0 end end
    return new
end
local baseCounts, newIDs = nil, {}
-- 0.6.2: held = the item IDs that were new since the bags were opened. They stay in the "New" group, hovered or not,
-- until the bags close (by item ID: sorting or moving a stack changes nothing). lastTotals = counts at the last layout.
local held, lastTotals = {}, {}
local function Totals()
    local t = {}
    for _, bag in ipairs(BagList()) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then t[info.itemID] = (t[info.itemID] or 0) + (info.stackCount or 1) end
        end
    end
    -- worn equipment counts too: taking an item off is not a new item (equipping it moves it, the total is the same)
    if GetInventoryItemID then
        for slot = 1, 19 do
            local id = GetInventoryItemID("player", slot)
            if id then t[id] = (t[id] or 0) + 1 end
        end
    end
    return t
end
function ns.TakeBaseline() baseCounts = Totals(); newIDs = {}; held = {} end
local function RefreshNew()
    if not baseCounts then return end      -- taken a few seconds after login, once the bags are known
    lastTotals = Totals()
    newIDs = ns.NewCounts(lastTotals, baseCounts)
    for id in pairs(newIDs) do held[id] = true end
end
-- the item belongs in the "New" group: new, or new earlier while the bags were open
function ns.InNewGroup(Pr, info)
    return Pr.newGlow and info and info.itemID and (newIDs[info.itemID] or held[info.itemID]) and true or false
end
-- the bags have closed: what the "New" group showed goes to its own category next time, hovered or not. An item that
-- came after the last layout was never shown and stays new. Without that group, the glow still waits for a hover.
function ns.FileNew()
    held = {}
    local p = P()
    if not baseCounts or not p.categories or p.newFirst == false then return end
    for id in pairs(newIDs) do baseCounts[id] = lastTotals[id] or 0 end
    newIDs = {}
end
function ns.IsNew(Pr, info)
    return Pr.newGlow and info and info.itemID and newIDs[info.itemID] and true or false
end
local function Seen(itemID)
    if not itemID or not baseCounts then return end
    local t = Totals()
    baseCounts[itemID] = t[itemID] or 0
    newIDs[itemID] = nil
end

-- the template's own glows (new item, shop item): never ours to show
local function QuietTemplate(btn)
    for _, k in ipairs({ "NewItemTexture", "BattlepayItemTexture" }) do
        local t = btn[k]
        -- alpha 0 as well as Hide: the game may show the texture again on its own pass, which then stays invisible
        if type(t) == "table" and t.Hide then if t.SetAlpha then t:SetAlpha(0) end; t:Hide() end
    end
    for _, k in ipairs({ "flashAnim", "newitemglowAnim" }) do
        local a = btn[k]
        if type(a) == "table" and a.Stop then a:Stop() end
    end
end

-- pure: the window's corner offset from the screen's same corner (scaled units of the window)
function ns.CornerOffset(corner, l, b, r, t, sw, sh)
    local x = corner:find("LEFT") and l or (r - sw)
    local y = corner:find("BOTTOM") and b or (t - sh)
    return x, y
end

-- ------------------------------------------------------------ slots
local function Parent(w, bag)
    local key = (w == bankWin and "b" or "p") .. bag
    if parents[key] then return parents[key] end
    local f = CreateFrame("Frame", nil, w.grid)
    f:SetID(bag); f:SetAllPoints()
    parents[key] = f
    return f
end

local LEVEL_POINTS = { TOPLEFT = { "TOPLEFT", 2, -2 }, TOPRIGHT = { "TOPRIGHT", -2, -2 },
                       BOTTOMLEFT = { "BOTTOMLEFT", 2, 2 }, CENTER = { "CENTER", 0, 0 } }

local function StyleSlot(btn)
    local p = P()
    local font = p.font or "ARIALN"
    if LFM then
        LFM:SetFont(btn.fbLevel, font, tonumber(p.levelSize) or 11, "OUTLINE")
        local count = btn.Count or (btn.GetName and btn:GetName() and _G[btn:GetName() .. "Count"])
        if type(count) == "table" then LFM:SetFont(count, font, tonumber(p.countSize) or 12, "OUTLINE") end
    end
    local lp = LEVEL_POINTS[p.levelPos or "TOPLEFT"] or LEVEL_POINTS.TOPLEFT
    btn.fbLevel:ClearAllPoints(); btn.fbLevel:SetPoint(lp[1], lp[2], lp[3])
    btn.fbEmpty:SetColorTexture(1, 1, 1, tonumber(p.emptyAlpha) or 0.05)
end

local function MakeSlot(w, bag, slot)
    if InCombatLockdown() then return nil end
    local key = bag * 100 + slot
    if slots[key] then return slots[key] end
    local btn = CreateFrame("ItemButton", nil, Parent(w, bag), "ContainerFrameItemButtonTemplate")
    btn:SetID(slot)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn.fbBag, btn.fbSlot, btn.fbBank = bag, slot, (w == bankWin)
    btn.fbLevel = btn:CreateFontString(nil, "OVERLAY"); UI.SetFont(btn.fbLevel, 11, "OUTLINE")
    btn.fbEmpty = btn:CreateTexture(nil, "BACKGROUND", nil, -1); btn.fbEmpty:SetAllPoints()
    -- new item: our own soft glow (the template's NewItemTexture is not on every client), cleared on hover
    btn.fbNew = btn:CreateTexture(nil, "OVERLAY", nil, 2); btn.fbNew:SetAllPoints()
    btn.fbNew:SetTexture("Interface\\Buttons\\UI-ActionButton-Border"); btn.fbNew:SetBlendMode("ADD")
    btn.fbNew:SetTexCoord(0.2, 0.8, 0.2, 0.8); btn.fbNew:SetVertexColor(1, 0.8, 0.3, 0.9); btn.fbNew:Hide()
    btn:HookScript("OnEnter", function(self)
        if self.fbSpecial and GameTooltip and not C_Container.GetContainerItemInfo(self.fbBag, self.fbSlot) then
            local title, what = strsplit("|", self.fbSpecial)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine("Empty " .. title .. " slot", 1, 0.54, 0.24)
            GameTooltip:AddLine("This bag holds " .. what .. " only.", 0.93, 0.94, 0.96, true)
            GameTooltip:Show()
        end
        if self.fbNew:IsShown() then
            self.fbNew:Hide()
            local info = C_Container.GetContainerItemInfo(self.fbBag, self.fbSlot)
            Seen(info and info.itemID)
            -- 0.6.2: no new layout here (the item left for its category under the mouse): only the glow goes, on every
            -- stack of this item
            for _, b in pairs(slots) do
                if b.fbNew:IsShown() then b.fbNew:SetShown(ns.IsNew(P(), C_Container.GetContainerItemInfo(b.fbBag, b.fbSlot))) end
            end
        end
    end)
    StyleSlot(btn)
    slots[key] = btn
    return btn
end

-- pure (0.3.1): item level only on gear you wear (weapons and armour). This client says
-- "INVTYPE_NON_EQUIP_IGNORE" for everything else (0.3.0 showed a level on hearthstones, food, reagents...)
local NO_LEVEL = { [""] = true, INVTYPE_NON_EQUIP_IGNORE = true, INVTYPE_NON_EQUIP = true, INVTYPE_BAG = true,
                   INVTYPE_QUIVER = true, INVTYPE_AMMO = true, INVTYPE_TABARD = true, INVTYPE_BODY = true }
function ns.ShowsItemLevel(equipLoc, classID)
    if type(equipLoc) ~= "string" or NO_LEVEL[equipLoc] then return false end
    if not equipLoc:find("^INVTYPE_") then return false end
    if classID ~= nil and classID ~= 2 and classID ~= 4 then return false end   -- 2 weapon, 4 armour
    return true
end

local function Fill(btn, p)
    local bag, slot = btn.fbBag, btn.fbSlot
    local info = C_Container.GetContainerItemInfo(bag, slot)
    local tex = info and info.iconFileID
    if SetItemButtonTexture then SetItemButtonTexture(btn, tex) end
    if SetItemButtonCount then SetItemButtonCount(btn, info and info.stackCount or 0) end
    if SetItemButtonDesaturated then SetItemButtonDesaturated(btn, info and info.isLocked) end
    local q = info and info.quality
    local bq = tonumber(p.borderQuality) or 2
    if SetItemButtonQuality then SetItemButtonQuality(btn, (p.qualityBorders and q and q >= bq) and q or nil, info and info.hyperlink) end
    btn.fbEmpty:SetShown(not info)
    btn.fbNew:SetShown(not btn.fbBank and ns.IsNew(p, info) or false)
    QuietTemplate(btn)
    -- cooldown
    if btn.Cooldown and C_Container.GetContainerItemCooldown and CooldownFrame_Set then
        local start, dur, enable = C_Container.GetContainerItemCooldown(bag, slot)
        CooldownFrame_Set(btn.Cooldown, start, dur, enable)
    end
    -- item level on equipment
    local lvl = ""
    if p.itemLevel and info and info.hyperlink and C_Item.GetDetailedItemLevelInfo then
        -- GetItemInfoInstant answers without the item cache, so the level shows on the first layout too
        local equip, classID
        if C_Item.GetItemInfoInstant then
            local _, _, _, eq, _, cid = C_Item.GetItemInfoInstant(info.hyperlink); equip, classID = eq, cid
        else
            local _, _, _, _, _, _, _, _, eq, _, _, cid = C_Item.GetItemInfo(info.hyperlink); equip, classID = eq, cid
        end
        if ns.ShowsItemLevel(equip, classID) and (q or 0) >= (tonumber(p.levelQuality) or 1) then
            lvl = C_Item.GetDetailedItemLevelInfo(info.hyperlink) or ""
        end
        if lvl ~= "" and q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] then
            local c = ITEM_QUALITY_COLORS[q]; btn.fbLevel:SetTextColor(c.r, c.g, c.b)
        else btn.fbLevel:SetTextColor(1, 1, 1) end
    end
    btn.fbLevel:SetText(lvl)
    -- search and junk
    local alpha = 1
    if info then
        -- the item name (and level, with an ilvl operator) is only needed while a search is typed
        local name, kind, lvl
        local f = ns.ParseQuery(query)
        if f.text ~= "" then name, _, _, _, _, kind = C_Item.GetItemInfo(info.hyperlink or "") end
        if f.ilvl then lvl = ns.ItemLevelOf(info.hyperlink) end
        if not ns.Matches(query, name, kind, lvl) then alpha = tonumber(p.searchAlpha) or 0.2
        elseif p.junkDim and q == 0 then alpha = tonumber(p.junkAlpha) or 0.55 end
    end
    btn:SetAlpha(alpha)
    return info ~= nil
end

local BagFree   -- defined with the bag buttons below
local Place   -- defined below the layout; the layout re-anchors the bank window
local function Layout(w)
    if not w then return end
    local p = P()
    local isBank = w == bankWin
    -- 0.6.2: the top-left corner is kept when the height changes (hiding a bank bag must not move the window)
    local wasShown, oldL, oldT = w:IsShown(), w:GetLeft(), w:GetTop()
    local cols = tonumber(isBank and p.bankColumns or p.columns) or 12
    local size, gap = tonumber(p.slotSize) or 36, tonumber(p.spacing) or 4
    local pad = tonumber(p.padding) or 10
    local list = w.bags()
    if not isBank then RefreshNew() end
    if p.reverse then local r = {} for i = #list, 1, -1 do r[#r + 1] = list[i] end list = r end
    local i, free, total, keptEmpty = 0, 0, 0, false
    -- 0.3.1: groups (bags, reagent bag apart, keyring) with a labelled line between them
    local KR = Enum and Enum.BagIndex and Enum.BagIndex.Keyring
    local RB = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
    local sections
    if isBank then sections = { { bags = list, key = "main" } }
    else
        local kr = (p.showKeyring and KR and (C_Container.GetContainerNumSlots(KR) or 0) > 0) and KR or nil
        sections = ns.Sections(list, RB, p.splitReagent ~= false, kr)
    end
    -- 0.4.1: special bags (quiver, ammo pouch, soul bag, profession bags) get their own labelled group
    for _, btn in pairs(slots) do if btn.fbBank == isBank then btn.fbSpecial = nil end end
    if p.splitSpecial ~= false and sections[1] and sections[1].bags then
        local normal, special = ns.SplitSpecial(sections[1].bags, BagFamily)
        if #special > 0 then
            sections[1].bags = normal
            for k, sp in ipairs(special) do
                local what = ns.FamilyText(sp.family)
                local f, n = BagFree(sp.bag)
                table.insert(sections, 1 + k, { bags = { sp.bag }, key = "special",
                    label = BagTitle(sp.bag) .. "  ·  " .. what .. " only  (" .. f .. " / " .. n .. " free)",
                    special = BagTitle(sp.bag) .. "|" .. what })
            end
        end
    end
    -- 0.4.0: categories: the main group becomes one group per category (prepared slots), then the empty slots
    -- 0.8.0: in the bank too, with its own switch (no "New" group there: new items are counted in the bags only)
    local byCategory = p.categories
    if isBank then byCategory = p.bankCategories end
    if byCategory and sections[1] then
        local buckets, empties, order = {}, {}, 0
        for _, bag in ipairs(sections[1].bags) do
            local n = C_Container.GetContainerNumSlots(bag) or 0
            for slot = 1, n do
                local btn = slots[bag * 100 + slot] or MakeSlot(w, bag, slot)
                if not btn then pendingCombat = true else
                    StyleSlot(btn)
                    order = order + 1
                    if Fill(btn, p) then
                        local info = C_Container.GetContainerItemInfo(bag, slot)
                        local classID, name
                        if info and info.itemID and C_Item.GetItemInfoInstant then
                            local _, _, _, _, _, cid = C_Item.GetItemInfoInstant(info.itemID); classID = cid
                        end
                        if info and info.hyperlink then name = C_Item.GetItemInfo(info.hyperlink) end
                        local qi = C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bag, slot)
                        local key = ns.Category(info and info.quality, classID, qi and (qi.isQuestItem or qi.questID) and true or false,
                            not isBank and p.newFirst ~= false and ns.InNewGroup(p, info) or false)
                        buckets[key] = buckets[key] or {}
                        table.insert(buckets[key], { btn = btn, q = info and info.quality, name = name, order = order })
                    else empties[#empties + 1] = btn end
                end
            end
            for slot = n + 1, 98 do local b = slots[bag * 100 + slot]; if b then b:Hide() else break end end
        end
        local out = {}
        for _, c in ipairs(ns.CATEGORIES) do
            local list = buckets[c.key]
            if list and #list > 0 then
                table.sort(list, ns.CategoryLess)
                local btns = {}
                for k, e in ipairs(list) do btns[k] = e.btn end
                out[#out + 1] = { slotsList = btns, label = c.label .. "  (" .. #list .. ")", key = "cat" }
            end
        end
        if #empties > 0 then
            if p.hideEmpty then
                -- 0.8.0: the hidden ones still count in the footer's free slots
                free, total = free + #empties - 1, total + #empties - 1
                for k = 2, #empties do empties[k]:Hide() end
                empties = { empties[1] }
            end
            out[#out + 1] = { slotsList = empties, label = "Empty", key = "empty" }
        end
        for k = 2, #sections do out[#out + 1] = sections[k] end
        sections = out
    end
    local extra = 0
    w.seps = w.seps or {}
    for _, sp in ipairs(w.seps) do sp.line:Hide(); sp.label:Hide() end
    local nsep = 0
    for si, sec in ipairs(sections) do
    if si > 1 or sec.slotsList then
        -- a new row, then a band with the group's name and a thin line
        i = ns.NextRowStart(i, cols)
        local rowsBefore = i / cols
        local y0 = -(rowsBefore * (size + gap) + extra)
        nsep = nsep + 1
        local sp = w.seps[nsep]
        if not sp then
            sp = { label = w.grid:CreateFontString(nil, "OVERLAY"), line = w.grid:CreateTexture(nil, "ARTWORK") }
            UI.SetFont(sp.label, 11); sp.label:SetTextColor(unpack(C.muted))
            sp.line:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.35); sp.line:SetHeight(1)
            w.seps[nsep] = sp
        end
        sp.label:ClearAllPoints(); sp.label:SetPoint("TOPLEFT", w.grid, "TOPLEFT", 0, y0 - 2)
        sp.label:SetText(sec.label or "")
        sp.line:ClearAllPoints()
        local lw = (sp.label.GetStringWidth and sp.label:GetStringWidth()) or 50
        sp.line:SetPoint("TOPLEFT", w.grid, "TOPLEFT", math.floor(lw + 0.5) + 6, y0 - 8)
        sp.line:SetPoint("TOPRIGHT", w.grid, "TOPRIGHT", 0, y0 - 8)
        sp.label:Show(); sp.line:Show()
        extra = extra + ns.SECTION_GAP
        keptEmpty = false
    end
    if sec.slotsList then
        for _, btn in ipairs(sec.slotsList) do
            total = total + 1
            if sec.key == "empty" then free = free + 1 end
            i = i + 1
            btn:SetSize(size, size)
            btn:ClearAllPoints()
            local x, y = ns.SlotXY(i, cols, size, gap)
            btn:SetPoint("TOPLEFT", w.grid, "TOPLEFT", x, y - extra)
            btn:Show()
        end
    end
    -- 0.6.2: the keyring always shows its first empty slot (a real slot: a key dragged onto it is put in the keyring),
    -- so the next empty one appears as soon as one fills, up to the keyring's real capacity
    local firstEmpty
    if sec.key == "keyring" then
        for _, bag in ipairs(sec.bags) do
            for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
                if not C_Container.GetContainerItemInfo(bag, slot) then firstEmpty = firstEmpty or { bag, slot } end
            end
        end
    end
    local counted = sec.key ~= "keyring" and sec.key ~= "special"   -- footer = normal bags only
    for bi, bag in ipairs(sec.bags or {}) do
        local n = C_Container.GetContainerNumSlots(bag) or 0
        if p.splitBags and bi > 1 and n > 0 then i = ns.NextRowStart(i, cols) end
        local from, to, step = 1, n, 1
        if p.reverse then from, to, step = n, 1, -1 end
        for slot = from, to, step do
            local btn = slots[bag * 100 + slot] or MakeSlot(w, bag, slot)
            if not btn then pendingCombat = true else
                if counted then total = total + 1 end
                btn.fbSpecial = sec.special
                StyleSlot(btn)
                local filled = Fill(btn, p)
                if not filled and counted then free = free + 1 end
                local show = filled or not p.hideEmpty or not keptEmpty
                -- 0.4.1: the keyring shows only your keys and one empty slot (0.6.2: always the first empty one)
                if sec.key == "keyring" then show = filled or (firstEmpty ~= nil and firstEmpty[1] == bag and firstEmpty[2] == slot) end
                if not filled and p.hideEmpty then keptEmpty = true end
                if show then
                    i = i + 1
                    btn:SetSize(size, size)
                    btn:ClearAllPoints()
                    local x, y = ns.SlotXY(i, cols, size, gap)
                    btn:SetPoint("TOPLEFT", w.grid, "TOPLEFT", x, y - extra)
                    btn:Show()
                else btn:Hide() end
            end
        end
        -- slots beyond a smaller bag
        for slot = n + 1, 98 do local b = slots[bag * 100 + slot]; if b then b:Hide() else break end end
    end
    end   -- sections
    -- the keyring's slots when it is not shown
    if not isBank and KR and not p.showKeyring then
        for slot = 1, 98 do local b = slots[KR * 100 + slot]; if b then b:Hide() else break end end
    end
    -- 0.6.2: a slot button left over from a bag that is hidden now, or not in this window, must not stay on screen
    local shownKeys = {}
    for _, sec in ipairs(sections) do
        -- 0.6.1: a category group lists its buttons, not its bags
        for _, btn in ipairs(sec.slotsList or {}) do shownKeys[btn.fbBag * 100 + btn.fbSlot] = true end
        for _, bag in ipairs(sec.bags or {}) do
            for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do shownKeys[bag * 100 + slot] = true end
        end
    end
    for key, btn in pairs(slots) do
        if btn.fbBank == isBank and not shownKeys[key] and btn:IsShown() then btn:Hide() end
    end
    local rowsN = math.max(1, math.ceil(i / cols))
    local usedCols = math.min(cols, math.max(i, 1))
    if not p.hideEmpty then usedCols = cols end
    local head = (p.showTitle ~= false or isBank) and 38 or (pad + 28)
    -- 0.3.1: the bag slots in a band under the header
    if w.bagBar then
        local shown = not isBank and p.showBagBar ~= false
        w.bagBar:SetShown(shown)
        if shown then
            w.bagBar:ClearAllPoints(); w.bagBar:SetPoint("TOPLEFT", pad, -head); w.bagBar:SetPoint("RIGHT", w, "RIGHT", -pad, 0)
            ns.UpdateBagBar(w.bagBar)
            head = head + w.bagBar:GetHeight() + 6
        end
    end
    local foot = (isBank or p.showFree ~= false or p.showMoney ~= false) and 40 or pad   -- 0.8.0: the bank's footer holds Take Reagents
    -- 0.6.2: the bank's bag slots and the purchase button sit under the header, as the bags' band does
    if isBank and w.bankBar then
        w.bankBar:ClearAllPoints(); w.bankBar:SetPoint("TOPLEFT", w, "TOPLEFT", pad, -head)
        ns.UpdateBankBar(w.bankBar)
        head = head + w.bankBar:GetHeight() + 6
    end
    -- 0.6.0: the Deposit button reads what it will move
    if w == win and w.depositB and w.depositB.text then w.depositB.text:SetText(ns.DepositLabel()) end
    if w.takeB and w.takeB.text then w.takeB.text:SetText(ns.TakeLabel()) end   -- 0.8.0
    w.grid:ClearAllPoints(); w.grid:SetPoint("TOPLEFT", pad, -head)
    w.grid:SetSize(usedCols * (size + gap) - gap, rowsN * (size + gap) - gap + extra)
    -- w:SetSize(math.max(w.grid:GetWidth() + 2 * pad, 300), w.grid:GetHeight() + head + foot)   -- 0.3.0
    local minW = isBank and 440 or 420          -- 0.3.1: room for the header's buttons (0.6.0: the bank's band)
    w:SetSize(math.max(w.grid:GetWidth() + 2 * pad, minW), w.grid:GetHeight() + head + foot)
    -- the search box takes what the buttons leave
    if w.search and w.rightW then w.search:SetWidth(math.max(80, math.min(220, w:GetWidth() - 64 - w.rightW - 10))) end
    if w.toggles then for _, t in ipairs(w.toggles) do t:Paint() end end
    w.bg:SetColorTexture(C.bg[1], C.bg[2], C.bg[3], tonumber(p.bgAlpha) or 0.97)
    w.free:SetText(free .. " / " .. total .. " free"); w.free:SetShown(p.showFree ~= false)
    w.money:SetText(ns.MoneyText(GetMoney())); w.money:SetShown(p.showMoney ~= false and not isBank)
    w.title:SetShown(p.showTitle ~= false or isBank)
    w.sortB:SetShown(p.showSort ~= false)
    -- 0.6.1: the Sort button's state is read from the game at each layout (it was only set on the combat events)
    if w.sortB.SetEnabled then w.sortB:SetEnabled(not InCombatLockdown()) end
    if w.junkB then
        w.junkB:ClearAllPoints()
        if p.showSort ~= false then w.junkB:SetPoint("RIGHT", w.sortB, "LEFT", -4, 0)
        else w.junkB:SetPoint("TOPRIGHT", -34, -6) end
        w.junkB:SetShown(p.showJunk ~= false)
        w.junkB.icon:SetAlpha(ns.AtMerchant() and 1 or 0.45)
    end
    -- 0.3.1: the three toggles left of the others, with a small gap
    if w.toggles then
        local anchor = (w.junkB and w.junkB:IsShown() and w.junkB) or (w.sortB:IsShown() and w.sortB) or nil
        local prev
        for _, t in ipairs(w.toggles) do
            t:ClearAllPoints()
            if prev then t:SetPoint("RIGHT", prev, "LEFT", -4, 0)
            elseif anchor then t:SetPoint("RIGHT", anchor, "LEFT", -10, 0)
            else t:SetPoint("TOPRIGHT", -34, -6) end
            prev = t
        end
    end
    w:SetScale(tonumber(p.scale) or 1)
    if isBank and wasShown and oldL and oldT then
        local sc = w:GetScale()
        local sh = UIParent:GetHeight() / sc
        local newX, newY = oldL, oldT - sh
        local cur = p.bankPos
        if not (cur and cur.corner == "TOPLEFT" and cur.x == math.floor(newX + 0.5) and cur.y == math.floor(newY + 0.5)) then
            p.bankPos = { corner = "TOPLEFT", x = math.floor(newX + 0.5), y = math.floor(newY + 0.5) }
            p.bankPosV = 2
            Place(w)
        end
    end
end
ns.LayoutBags = function() Layout(win); if bankWin and bankWin:IsShown() then Layout(bankWin) end end

-- ------------------------------------------------------------ window
Place = function(w)
    local p = P()
    local posKey = w == bankWin and "bankPos" or "pos"
    local pos = p[posKey]
    w:ClearAllPoints()
    if pos and pos.corner then
        w:SetPoint(pos.corner, UIParent, pos.corner, pos.x, pos.y)
    elseif pos and pos.x then
        w:SetPoint("CENTER", UIParent, "CENTER", pos.x, pos.y)      -- 0.2 position
    elseif w == bankWin then
        -- not moved yet: beside the bags, on the side with more room
        local l, r = win and win:GetLeft(), win and win:GetRight()
        local sw = UIParent:GetWidth() / (win and win:GetScale() or 1)
        if l and r and (sw - r) > l then
            w:SetPoint("BOTTOMLEFT", win, "BOTTOMRIGHT", 12, 0)
        elseif l then
            w:SetPoint("BOTTOMRIGHT", win, "BOTTOMLEFT", -12, 0)
        else
            w:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 60, -120)
        end
    else
        w:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -60, 110)
    end
end

local function SavePlace(w)
    local p = P()
    local corner = w == bankWin and "TOPLEFT" or (p.anchor or "BOTTOMRIGHT")
    local s = w:GetScale()
    local sw, sh = UIParent:GetWidth() / s, UIParent:GetHeight() / s
    local x, y = ns.CornerOffset(corner, w:GetLeft(), w:GetBottom(), w:GetRight(), w:GetTop(), sw, sh)
    p[w == bankWin and "bankPos" or "pos"] = { corner = corner, x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
    Place(w)
end
-- the anchor setting changed: keep the window where it is, re-anchored on the new corner
function ns.ReAnchor() if win then SavePlace(win) end end

local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
-- 0.3.1: square icon button with a tooltip (sort, sell grey items)
local function IconButton(parent, icon, title, lines)
    local b = CreateFrame("Button", nil, parent); b:SetSize(22, 22)
    local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(unpack(C.control))
    local t = b:CreateTexture(nil, "ARTWORK"); t:SetSize(16, 16); t:SetPoint("CENTER"); t:SetTexture(MEDIA .. icon)
    t:SetVertexColor(unpack(C.dim))
    b.icon = t
    b:SetScript("OnEnter", function(self)
        bg:SetColorTexture(unpack(C.hover)); t:SetVertexColor(unpack(C.accent))
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(title, 1, 0.54, 0.24)
        for _, l in ipairs(type(lines) == "function" and lines() or lines or {}) do GameTooltip:AddLine(l, 0.8, 0.8, 0.8, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() bg:SetColorTexture(unpack(C.control)); t:SetVertexColor(unpack(C.dim)); GameTooltip:Hide() end)
    return b
end

-- 0.3.1: an icon button that switches a setting on / off (lit in orange when on)
local function ToggleButton(parent, icon, title, key, onText, offText)
    local b = IconButton(parent, icon, title, function()
        return { P()[key] and onText or offText, "Click to " .. (P()[key] and "hide." or "show.") }
    end)
    function b:Paint()
        local on = P()[key] and true or false
        self.icon:SetVertexColor(unpack(on and C.accent or C.muted))
    end
    b:HookScript("OnLeave", function(self) self:Paint() end)
    b:SetScript("OnClick", function(self)
        P()[key] = not P()[key]
        self:Paint()
        if GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
        ns.LayoutBags()
    end)
    return b
end

-- ------------------------------------------------------------ 0.3.1: the bag slots band
-- backpack, the 4 bags and the reagent bag, as in the game's bag bar (Free Data Bars hides that one): the bag's
-- icon, its free slots; hover = its slots stand out in the window and its tooltip; drag a bag in or out.
local function InvID(bag)
    if bag == 0 then return nil end
    if C_Container.ContainerIDToInventoryID then
        local ok, v = pcall(C_Container.ContainerIDToInventoryID, bag)
        if ok and v then return v end
    end
    if ContainerIDToInventoryID then local ok, v = pcall(ContainerIDToInventoryID, bag); if ok and v then return v end end
end
local EMPTY_BAG = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag"
local BACKPACK = "Interface\\Buttons\\Button-Backpack-Up"
function BagFree(bag)
    local n = C_Container.GetContainerNumSlots(bag) or 0
    local f = 0
    if n > 0 and C_Container.GetContainerNumFreeSlots then f = C_Container.GetContainerNumFreeSlots(bag) or 0
    else for slot = 1, n do if not C_Container.GetContainerItemInfo(bag, slot) then f = f + 1 end end end
    return f, n
end
local function SpotBag(bag)
    for _, btn in pairs(slots) do
        if btn:IsShown() and not btn.fbBank then btn:SetAlpha(btn.fbBag == bag and 1 or 0.2) end
    end
end
local function PutIn(bag)
    if not CursorHasItem or not CursorHasItem() then return false end
    if bag == 0 then if PutItemInBackpack then PutItemInBackpack() end
    else local inv = InvID(bag); if inv and PutItemInBag then PutItemInBag(inv) end end
    return true
end
local function BagSlot(bar, bag)
    local b = CreateFrame("Button", nil, bar)
    b:SetSize(28, 28)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp"); b:RegisterForDrag("LeftButton")
    local bd = b:CreateTexture(nil, "BACKGROUND"); bd:SetAllPoints(); bd:SetColorTexture(0, 0, 0, 1)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 1, -1); b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.count = b:CreateFontString(nil, "OVERLAY"); UI.SetFont(b.count, 10, "OUTLINE"); b.count:SetPoint("BOTTOMRIGHT", -1, 2)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.15)
    b.bag = bag
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        local inv = InvID(bag)
        -- pcall: a failing game call leaves the plain line below, never an error on hover
        local shown = inv and GetInventoryItemTexture and GetInventoryItemTexture("player", inv)
            and pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", inv)
        if not shown then GameTooltip:AddLine(bag == 0 and "Backpack" or (self.reagent and "Reagent bag slot" or "Empty bag slot"), 1, 0.54, 0.24) end
        local f, n = BagFree(bag)
        if n > 0 then GameTooltip:AddLine(string.format("%d / %d free", f, n), 0.8, 0.8, 0.8) end
        if bag ~= 0 then GameTooltip:AddLine("Drag a bag here to equip it; drag it out to take it off.", 0.5, 0.52, 0.56, true) end
        GameTooltip:Show()
        SpotBag(bag)
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide(); ns.LayoutBags() end)
    b:SetScript("OnReceiveDrag", function() PutIn(bag) end)
    b:SetScript("OnClick", function()
        if PutIn(bag) then return end
        local inv = InvID(bag)
        if inv and PickupBagFromSlot and GetInventoryItemTexture("player", inv) then PickupBagFromSlot(inv) end
    end)
    b:SetScript("OnDragStart", function()
        local inv = InvID(bag)
        if inv and PickupBagFromSlot and GetInventoryItemTexture("player", inv) then PickupBagFromSlot(inv) end
    end)
    return b
end
local function BuildBagBar(w)
    local bar = CreateFrame("Frame", nil, w)
    bar:SetHeight(36)
    local bg = bar:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(unpack(C.panel))
    bar.slots = {}
    local RB = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
    for _, bag in ipairs(BagList()) do
        local s = BagSlot(bar, bag)
        s.reagent = (bag == RB)
        bar.slots[#bar.slots + 1] = s
    end
    return bar
end
function ns.UpdateBagBar(bar)
    local x = 4
    local RB = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
    for _, s in ipairs(bar.slots) do
        if s.reagent then x = x + 10 end                 -- the reagent bag a little apart
        s:ClearAllPoints(); s:SetPoint("LEFT", bar, "LEFT", x, 0)
        x = x + 32
        local tex
        if s.bag == 0 then tex = BACKPACK
        else local inv = InvID(s.bag); tex = inv and GetInventoryItemTexture and GetInventoryItemTexture("player", inv) end
        s.icon:SetTexture(tex or EMPTY_BAG)
        s.icon:SetDesaturated(not tex)
        local f, n = BagFree(s.bag)
        s.count:SetText(n > 0 and f or "")
    end
end

local function SmallButton(parent, text, w)
    local b = CreateFrame("Button", nil, parent); b:SetSize(w, 22)
    local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(unpack(C.control))
    local t = b:CreateFontString(nil, "OVERLAY"); UI.SetFont(t, 12); t:SetPoint("CENTER"); t:SetText(text); t:SetTextColor(unpack(C.text))
    b.text = t   -- 0.6.0: the Deposit button's label changes with the search
    b:SetScript("OnEnter", function() bg:SetColorTexture(unpack(C.hover)) end)
    b:SetScript("OnLeave", function() bg:SetColorTexture(unpack(C.control)) end)
    return b
end

local sortButtons = {}   -- every window's Sort button (greyed out in combat)
local function Build(name, titleText, bags, onClose, onSort, onJunk)
    local w = CreateFrame("Frame", name, UIParent)
    w:SetFrameStrata("HIGH"); w:SetToplevel(true); w:EnableMouse(true); w:SetMovable(true); w:SetClampedToScreen(true)
    tinsert(UISpecialFrames, name)
    w.bags = bags
    w.bg = w:CreateTexture(nil, "BACKGROUND"); w.bg:SetAllPoints(); w.bg:SetColorTexture(unpack(C.bg))
    local top = w:CreateTexture(nil, "BORDER"); top:SetHeight(2); top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetColorTexture(unpack(C.accent))
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart", function(self) if not P().locked then self:StartMoving() end end)
    w:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); if not P().locked then SavePlace(self) end end)
    w.title = w:CreateFontString(nil, "OVERLAY"); UI.SetFont(w.title, 14); w.title:SetPoint("TOPLEFT", 10, -10); w.title:SetText(titleText)
    w.title:SetTextColor(unpack(C.text))
    -- search
    local search = CreateFrame("EditBox", nil, w); search:SetSize(180, 22); search:SetPoint("TOPLEFT", 64, -6)
    search:SetAutoFocus(false); search:SetTextInsets(6, 6, 0, 0); UI.SetFont(search, 12); search:SetTextColor(unpack(C.text))
    local sbg = search:CreateTexture(nil, "BACKGROUND"); sbg:SetAllPoints(); sbg:SetColorTexture(unpack(C.control))
    local ph = search:CreateFontString(nil, "OVERLAY"); UI.SetFont(ph, 12); ph:SetPoint("LEFT", 6, 0); ph:SetTextColor(unpack(C.muted)); ph:SetText("Search")
    search:SetScript("OnTextChanged", function(self, user)
        ph:SetShown(self:GetText() == "")
        if user then query = self:GetText() or ""; ns.LayoutBags() end
    end)
    search:SetScript("OnEscapePressed", function(self) self:SetText(""); query = ""; ph:Show(); self:ClearFocus(); ns.LayoutBags() end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    w.search = search
    -- sort and close
    local close = CreateFrame("Button", nil, w); close:SetSize(22, 22); close:SetPoint("TOPRIGHT", -6, -6)
    local x = close:CreateFontString(nil, "OVERLAY"); UI.SetFont(x, 16); x:SetPoint("CENTER"); x:SetText("×"); x:SetTextColor(unpack(C.dim))
    close:SetScript("OnClick", function() w:Hide(); if onClose then onClose() end end)
    -- w.sortB = SmallButton(w, "Sort", 46)   -- 0.3.0: a text button; 0.3.1: an icon
    w.sortB = IconButton(w, "sort", "Sort", { "Sorts the items of these bags." })
    w.sortB:SetPoint("RIGHT", close, "LEFT", -6, 0)
    if onJunk then
        w.junkB = IconButton(w, "junk", "Sell grey items", function()
            local v, n = ns.JunkValue(ns.JunkList())
            local out = { n > 0 and string.format("%d grey item%s: %s.", n, n > 1 and "s" or "", ns.MoneyText(v)) or "No grey item to sell." }
            out[#out + 1] = ns.AtMerchant() and "Click to sell them all." or "Talk to a vendor first."
            return out
        end)
        w.junkB:SetPoint("RIGHT", w.sortB, "LEFT", -4, 0)
        w.junkB:SetScript("OnClick", function() onJunk() end)
        -- 0.3.1 (only the bags window): bag slots band, reagent bag apart, keyring
        local kr = ToggleButton(w, "keyring", "Keyring", "showKeyring", "The keyring is shown under the bags.", "The keyring is hidden.")
        local rg = ToggleButton(w, "reagents", "Reagent bag apart", "splitReagent", "The reagent bag has its own group of slots.", "The reagent bag's slots follow the others.")
        local bb = ToggleButton(w, "bags", "Bag slots", "showBagBar", "Your bags are shown under the title: hover one to see its slots.", "The bag slots are hidden.")
        local cg = ToggleButton(w, "categories", "Categories", "categories", "Items in groups: new, quest, equipment, consumables, trade goods, other, junk.", "Items in bag order.")
        w.toggles = { kr, rg, bb, cg }
        w.rightW = 6 + 22 + 6 + 22 + 4 + 22 + 10 + 4 * 26
        w.bagBar = BuildBagBar(w)
    else
        -- 0.8.0: the bank has the Categories button as well, with its own setting
        w.toggles = { ToggleButton(w, "categories", "Categories", "bankCategories", "The bank's items in groups: quest, equipment, consumables, trade goods, other, junk.", "The bank's items in bag order.") }
        w.rightW = 6 + 22 + 6 + 22 + 10 + 26
    end
    w.sortB:SetScript("OnClick", function()
        if InCombatLockdown() then ns.Print("not during a fight.") return end
        onSort()
    end)
    -- greyed out during a fight (the click above still checks); see PLAYER_REGEN_* in the module below
    sortButtons[#sortButtons + 1] = w.sortB
    w.sortB:SetEnabled(not InCombatLockdown())
    -- grid and footer
    w.grid = CreateFrame("Frame", nil, w); w.grid:SetPoint("TOPLEFT", 10, -38)
    w.free = w:CreateFontString(nil, "OVERLAY"); UI.SetFont(w.free, 12); w.free:SetPoint("BOTTOMLEFT", 10, 12); w.free:SetTextColor(unpack(C.dim))
    w.money = w:CreateFontString(nil, "OVERLAY"); UI.SetFont(w.money, 12); w.money:SetPoint("BOTTOMRIGHT", -10, 12)
    w:SetScript("OnShow", function(self) Layout(self) end)
    w:SetScript("OnHide", function() search:ClearFocus() end)
    w:Hide()
    Place(w)
    return w
end

-- first call of this frame: remember whether the window was open (every call of the frame works from that)
local function Begin()
    local now = GetTime()
    if now ~= hookFrame then hookFrame = now; startShown = win:IsShown() and true or false end
end
function ns.ToggleBags(force)
    if not win then return end
    if force then hookFrame = -1 end
    Begin()
    win:SetShown(not startShown)
end
function ns.ShowBags() if win then Begin(); if not win:IsShown() then win:Show() end end end
local function CloseBags() if win then Begin(); if win:IsShown() then win:Hide() end end end

-- ------------------------------------------------------------ the game's bag and bank windows
local function Hidden()
    if not hidden then
        hidden = CreateFrame("Frame"); hidden:Hide(); hidden:SetAllPoints(UIParent)
        local home = ContainerFrameContainer or UIParent
        hidden:SetFrameStrata(home:GetFrameStrata()); hidden:SetFrameLevel(home:GetFrameLevel())
    end
    return hidden
end
local function ParkBlizzard()
    local h = Hidden()
    local KEYRING = Enum and Enum.BagIndex and Enum.BagIndex.Keyring
    for i = 1, 13 do
        local f = _G["ContainerFrame" .. i]
        local keyring = KEYRING and f and f:IsShown() and f.MatchesBagID and f:MatchesBagID(KEYRING)
        if f and not keyring then f:SetParent(h) end
    end
    if ContainerFrameCombinedBags then ContainerFrameCombinedBags:SetParent(h) end
end

local function TakeOver()
    local KEYRING = Enum and Enum.BagIndex and Enum.BagIndex.Keyring
    ParkBlizzard()
    hooksecurefunc("ToggleAllBags", function() ns.Safe("toggle", function() ns.ToggleBags(); ParkBlizzard() end) end)
    hooksecurefunc("ToggleBackpack", function() ns.Safe("toggle", function() ns.ToggleBags(); ParkBlizzard() end) end)
    hooksecurefunc("ToggleBag", function(id) ns.Safe("toggle", function()
        if KEYRING and id == KEYRING and P().showKeyring then ns.ToggleBags(); ParkBlizzard(); return end
        if KEYRING and id == KEYRING then
            local f = ContainerFrameUtil_GetShownFrameForID and ContainerFrameUtil_GetShownFrameForID(KEYRING)
            if f then f:SetParent(ContainerFrameContainer or UIParent) end
            return
        end
        ns.ToggleBags(); ParkBlizzard()
    end) end)   -- hook bodies in ns.Safe: an error never breaks the game's bag toggle
    hooksecurefunc("OpenAllBags", function() ns.Safe("open", function() ns.ShowBags(); ParkBlizzard() end) end)
    hooksecurefunc("CloseAllBags", function() ns.Safe("close", CloseBags) end)
end

-- bank: the game's window stays open (the bank session needs it) but out of sight; ours shows the items
local function BankOpened()
    if not P().bank or not bankWin then return end
    if BankFrame then
        bankWin.gameParent = bankWin.gameParent or BankFrame:GetParent()
        BankFrame:SetParent(Hidden())
    end
    for _, bag in ipairs(bankWin.bags()) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do MakeSlot(bankWin, bag, slot) end
    end
    ns.ShowBags()
    Place(bankWin)
    if bankWin.bankBar then ns.SetupBankBuy(bankWin.bankBar.buy) end   -- 0.6.0: the game's purchase button may exist only now
    bankWin:Show()
    if win and win.depositB then win.depositB:Show() end   -- 0.5.1
end
local function BankClosed()
    if bankWin then bankWin:Hide() end
    if BankFrame and bankWin and bankWin.gameParent then BankFrame:SetParent(bankWin.gameParent) end
    if win and win.depositB then win.depositB:Hide() end
    if ns.SaveBank then ns.Safe("snapshot", ns.SaveBank) end   -- 0.5.1: this character's bank, for the Alts view
end

-- ------------------------------------------------------------ 0.5.1: deposit into the bank
-- With the bank open, the Deposit button puts into the bank the bag items that the search box finds (a name, a
-- type, or ilvl>=600). Nothing moves on its own: a press starts it; one item every 0.25 s, out of combat only.
-- The game's own bag-use action moves an item into the open bank (the same call the grey-item sale uses).
-- 0.6.0: with no search, the button is "Deposit Reagents" and moves the reagents of the bags (classes Reagent and
-- Trade goods); with a search it reads "Deposit <search>" and moves what the search finds, as before.
function ns.IsReagentClass(classID)
    local R = Enum and Enum.ItemClass
    return classID ~= nil and (classID == ((R and R.Reagent) or 5) or classID == ((R and R.Tradegoods) or 7))
end
local function ActionLabel(verb)
    local q = (query or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if q == "" then return verb .. " Reagents" end
    if #q > 14 then q = q:sub(1, 13) .. "…" end
    return verb .. " " .. q
end
function ns.DepositLabel() return ActionLabel("Deposit") end
function ns.TakeLabel() return ActionLabel("Take") end

local depositing = false
local function Deposit()
    if depositing then return end
    if InCombatLockdown() then ns.Print("not during a fight.") return end
    if not (bankWin and bankWin:IsShown()) then ns.Print("open the bank first.") return end
    local reagents = (query or ""):match("^%s*$") ~= nil
    -- 0.6.2: Deposit Reagents uses the game's own deposit (as ElvUI's bank buttons do): every reagent the game would
    -- deposit goes in at once, including the ones our class test misses (Light Feather, Waylaid Crate)
    if reagents and C_Bank and C_Bank.AutoDepositItemsIntoBank and Enum and Enum.BankType and Enum.BankType.Character ~= nil then
        ns.Print("depositing your reagents in the bank.")
        C_Bank.AutoDepositItemsIntoBank(Enum.BankType.Character)
        return
    end
    local list = {}
    for _, bag in ipairs(BagList()) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.hyperlink and not info.isLocked then
                local name, _, _, _, _, kind, _, _, _, _, _, classID = C_Item.GetItemInfo(info.hyperlink)
                local ok
                if reagents then
                    -- GetItemInfoInstant answers without the item cache: the class is known on the first press too
                    if classID == nil and C_Item.GetItemInfoInstant then classID = select(6, C_Item.GetItemInfoInstant(info.hyperlink)) end
                    ok = ns.IsReagentClass(classID)
                else ok = ns.Matches(query, name, kind, ns.ItemLevelOf(info.hyperlink)) end
                if ok then list[#list + 1] = { bag = bag, slot = slot, id = info.itemID } end
            end
        end
    end
    if #list == 0 then
        ns.Print(reagents and "no reagent in your bags." or ("no item in your bags matches \"" .. query .. "\"."))
        return
    end
    ns.Print("depositing " .. #list .. " " .. (reagents and "reagent" or "item") .. (#list > 1 and "s" or "") .. " in the bank.")
    -- 0.6.2: all at once (one pass in this frame), not one item every 0.25 s
    for _, it in ipairs(list) do
        if InCombatLockdown() or not (bankWin and bankWin:IsShown()) then ns.Print("deposit stopped.") return end
        -- the slot may have changed since the list was made: move only the same item, not locked
        local info = C_Container.GetContainerItemInfo(it.bag, it.slot)
        if info and not ns.IsSecret(info.itemID) and info.itemID == it.id and not info.isLocked then
            C_Container.UseContainerItem(it.bag, it.slot)
        end
    end
end
ns.Deposit = Deposit

-- ------------------------------------------------------------ 0.8.0: Take Reagents, the way back from the bank
-- The bank's reagents go to the bags. The game has no such call of its own, so each stack is moved as a right click on
-- it does (the game's own bank button calls UseContainerItem with the bank container and the slot, nothing else).
-- A reagent: the classes above, or what the game itself marks as a crafting reagent (17th value of GetItemInfo): its own
-- deposit takes those too. With a search, the button takes what the search finds, as Deposit does.
-- Only the bank bags shown in the window are emptied, and only the stacks the bags have room for.
local function SharesFamily(a, b)
    a, b = tonumber(a) or 0, tonumber(b) or 0
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then return true end
        a, b = math.floor(a / 2), math.floor(b / 2)
    end
    return false
end
-- pure: the stacks that fit. stacks = { { id, count, max, family, reagent } }, rooms = { { free, family, reagent } }
-- (reagent = the reagent bag), spare = { [id] = room left in the bags' stacks of this item }. Special bags fill first.
function ns.PlanTake(stacks, rooms, spare)
    local out, left = {}, {}
    local function Room(st)
        local normal
        for _, r in ipairs(rooms) do
            if r.free > 0 then
                if r.reagent then if st.reagent then return r end
                elseif (r.family or 0) == 0 then normal = normal or r
                elseif SharesFamily(r.family, st.family) then return r end
            end
        end
        return normal
    end
    for _, st in ipairs(stacks) do
        local have = spare[st.id] or 0
        local ok = st.count <= have
        if not ok then
            local r = Room(st)
            if r then r.free = r.free - 1; have = have + math.max(st.max or 1, st.count); ok = true end
        end
        if ok then spare[st.id] = have - st.count; out[#out + 1] = st else left[#left + 1] = st end
    end
    return out, left
end

local function TakeFromBank()
    if InCombatLockdown() then ns.Print("not during a fight.") return end
    if not (bankWin and bankWin:IsShown()) then ns.Print("open the bank first.") return end
    local reagents = (query or ""):match("^%s*$") ~= nil
    local stacks, loading = {}, false
    for _, bag in ipairs(ns.BankList()) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.hyperlink and info.itemID and not info.isLocked then
                local name, _, _, _, _, kind, _, max, _, _, _, classID, _, _, _, _, crafting = C_Item.GetItemInfo(info.hyperlink)
                if classID == nil and C_Item.GetItemInfoInstant then classID = select(6, C_Item.GetItemInfoInstant(info.hyperlink)) end
                local isReagent = ns.IsReagentClass(classID) or crafting == true
                local ok
                if reagents then ok = isReagent else ok = ns.Matches(query, name, kind, ns.ItemLevelOf(info.hyperlink)) end
                if ok then
                    stacks[#stacks + 1] = { bag = bag, slot = slot, id = info.itemID, count = info.stackCount or 1, max = max,
                                            reagent = isReagent, family = C_Item.GetItemFamily and C_Item.GetItemFamily(info.itemID) }
                elseif name == nil then loading = true end   -- the client is still fetching this item: not known yet
            end
        end
    end
    if #stacks == 0 then
        ns.Print(loading and "the bank's items are still loading: click again in a moment."
            or (reagents and "no reagent in your bank." or ("no item in your bank matches \"" .. query .. "\".")))
        return
    end
    -- the room in the bags: free slots per bag, and what the stacks already there can still take
    local RB = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
    local wanted, rooms, spare = {}, {}, {}
    for _, st in ipairs(stacks) do wanted[st.id] = st.max or 1 end
    for _, bag in ipairs(BagList()) do
        local free = 0
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if not info then free = free + 1
            elseif info.itemID and wanted[info.itemID] then
                spare[info.itemID] = (spare[info.itemID] or 0) + math.max(0, wanted[info.itemID] - (info.stackCount or 1))
            end
        end
        rooms[#rooms + 1] = { free = free, family = BagFamily(bag), reagent = bag == RB }
    end
    local list, left = ns.PlanTake(stacks, rooms, spare)
    local word = reagents and "reagent" or "item"
    local function Stacks(n) return n .. " " .. word .. " stack" .. (n > 1 and "s" or "") end
    if #list == 0 then ns.Print("your bags are full: " .. Stacks(#left) .. " left in the bank.") return end
    ns.Print("taking " .. Stacks(#list) .. " from the bank." .. (#left > 0 and (" Your bags are full: " .. Stacks(#left) .. " left in the bank.") or "")
        .. (loading and " Some items were still loading: click again for the rest." or ""))
    for _, it in ipairs(list) do C_Container.UseContainerItem(it.bag, it.slot) end
end
ns.TakeFromBank = TakeFromBank

-- ------------------------------------------------------------ 0.6.0: the bank's bag slots and the purchase
-- Forever's bank bags are slots of the Characterbanktab container (ElvUI reads them the same way): slot 1 is the base
-- bank, slots 2-9 are the bank bags, bought one at a time. The game's own purchase button is the one that buys:
-- our button is a secure click that forwards to it (as ElvUI does), so the cost and the confirmation stay the game's.
-- Nothing here is shown when the client lacks these calls.
ns.bankHidden = ns.bankHidden or {}   -- session only: a bank bag hidden from our bank window (click its slot)
local function BankType() return Enum and Enum.BankType and Enum.BankType.Character end
local function BankPurchased()
    local bt = BankType()
    if not (bt and C_Bank and C_Bank.FetchNumPurchasedBankTabs) then return nil end
    local ok, n = pcall(C_Bank.FetchNumPurchasedBankTabs, bt)
    return ok and tonumber(n) or nil
end
local function BankCanBuy()
    local bt = BankType()
    if not (bt and C_Bank and C_Bank.CanPurchaseBankTab) then return false end
    local ok, v = pcall(C_Bank.CanPurchaseBankTab, bt)
    return ok and v and true or false
end
local function BankCost()
    local bt = BankType()
    if not (bt and C_Bank and C_Bank.FetchNextPurchasableBankTabData) then return nil end
    local ok, d = pcall(C_Bank.FetchNextPurchasableBankTabData, bt)
    return ok and type(d) == "table" and tonumber(d.tabCost) or nil
end
local function NativePurchaseButton()
    local panel = _G.BankPanel
    local prompt = panel and panel.PurchasePrompt
    local cost = prompt and prompt.TabCostFrame
    return cost and cost.PurchaseButton
end
-- point the secure button at the game's purchase button (out of combat only; tried again each time the bank opens)
function ns.SetupBankBuy(btn)
    if not btn or InCombatLockdown() then return false end
    local native = NativePurchaseButton()
    if not native then return false end
    btn:SetAttribute("type", "click")
    btn:SetAttribute("clickbutton", native)
    btn:RegisterForClicks("AnyUp", "AnyDown")
    return true
end

-- 0.6.2: the bank bag slots. Slot 1 is the base bank: always there, never offered for purchase (ElvUI treats it the
-- same way, and Baganator starts its purchase slots at 2). Slot k >= 2 is bought when k <= FetchNumPurchasedBankTabs
-- (ElvUI's rule). The next slot to buy is the one after the bought ones; the game's first purchase may be free.
local function BankOwned(k)
    if k == 1 then return true end
    local n = BankPurchased()
    return n ~= nil and k <= n
end
local function BankNext(k)
    if k == 1 then return false end
    local n = BankPurchased()
    return n ~= nil and k == math.max(n, 1) + 1
end
-- state of slot k: "bag" (bought, holds a bag), "empty" (bought, free), "buy" (the next one to buy), "locked"
local function BankSlotState(k, hasBag)
    if BankOwned(k) then return hasBag and "bag" or "empty" end
    if BankNext(k) then return "buy" end
    return "locked"
end
ns.BankOwned, ns.BankSlotState = BankOwned, BankSlotState
local function BankBagHas(k)
    local CBT = Enum and Enum.BagIndex and Enum.BagIndex.Characterbanktab
    if not (CBT and ItemLocation and C_Item and C_Item.DoesItemExist) then return false, nil end
    local ok, loc = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, CBT, k)
    if not (ok and loc) then return false, nil end
    local okE, has = pcall(C_Item.DoesItemExist, loc)
    if not (okE and has) then return false, nil end
    local okI, t = pcall(C_Item.GetItemIcon, loc)
    return true, (okI and t) or nil
end

local function BankBagSlot(bar, k)
    local b = CreateFrame("Button", nil, bar)
    b:SetSize(28, 28)
    b:RegisterForClicks("LeftButtonUp")
    b:RegisterForDrag("LeftButton")
    local bd = b:CreateTexture(nil, "BACKGROUND"); bd:SetAllPoints(); bd:SetColorTexture(0, 0, 0, 1)
    b.state = b:CreateTexture(nil, "BORDER"); b.state:SetPoint("TOPLEFT", 1, -1); b.state:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 1, -1); b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.15)
    b.k = k
    -- the bag in the slot can be taken out and another put in, by drag or by click: the same call as the game's own bank
    -- (BankItemButtonBagMixin) and ElvUI. Slot 1 is the base bank: nothing goes in or out of it.
    local function Swap()
        if k == 1 or not BankOwned(k) then return end
        local CB = Enum and Enum.BagIndex and Enum.BagIndex.Characterbanktab
        if not CB then return end
        ns.bankHidden[k] = nil   -- the bag put in shows its items
        C_Container.PickupContainerItem(CB, k)
    end
    b:SetScript("OnDragStart", Swap)
    b:SetScript("OnReceiveDrag", Swap)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(k == 1 and "Base bank" or ("Bank bag slot " .. k), 1, 0.54, 0.24)
        local st = BankSlotState(k, (BankBagHas(k)))
        if k == 1 then
            GameTooltip:AddLine(ns.bankHidden[k] and "Click to show its items here." or "Click to hide its items here.", 0.5, 0.52, 0.56, true)
        elseif st == "bag" then
            GameTooltip:AddLine("Bought, holds a bag. Drag it out to take it off.", 0.8, 0.8, 0.8, true)
            GameTooltip:AddLine(ns.bankHidden[k] and "Click to show its items here." or "Click to hide its items here.", 0.5, 0.52, 0.56, true)
        elseif st == "empty" then
            GameTooltip:AddLine("Bought, empty. Drop a bag here.", 0.8, 0.8, 0.8, true)
        elseif st == "buy" then
            local cost = BankCost()
            local price = cost == nil and "" or (cost == 0 and ": free" or (": " .. ns.MoneyText(cost)))
            GameTooltip:AddLine("Next to buy" .. price .. ". Use Buy bag slot.", 0.8, 0.8, 0.8, true)
        else
            GameTooltip:AddLine("Locked: buy the slots before it first.", 0.8, 0.8, 0.8, true)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function()
        -- 0.6.4: a bag picked up with a click is dropped with a click: the client sends OnClick then, not OnReceiveDrag
        if CursorHasItem and CursorHasItem() then return Swap() end
        if GetCursorInfo and GetCursorInfo() then return end   -- a spell or money in hand
        if k ~= 1 and BankSlotState(k, (BankBagHas(k))) ~= "bag" then return end   -- no bag here: nothing to hide
        ns.bankHidden[k] = not ns.bankHidden[k] or nil
        ns.LayoutBags()
    end)
    return b
end

ns.BankBagSlot = BankBagSlot   -- for the tests
local function BuildBankBar(w)
    local bar = CreateFrame("Frame", nil, w)
    bar:SetSize(420, 32)
    local bg = bar:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(unpack(C.panel))
    bar.slots = {}
    for k = 1, 9 do bar.slots[k] = BankBagSlot(bar, k) end
    local buy = CreateFrame("Button", "FreeBagsBuyBankBag", bar, "InsecureActionButtonTemplate")
    buy:SetSize(150, 24); buy:SetPoint("RIGHT", bar, "RIGHT", -3, 0)
    local bbg = buy:CreateTexture(nil, "BACKGROUND"); bbg:SetAllPoints(); bbg:SetColorTexture(unpack(C.control))
    buy.bg = bbg
    buy.text = buy:CreateFontString(nil, "OVERLAY"); UI.SetFont(buy.text, 11); buy.text:SetPoint("CENTER"); buy.text:SetTextColor(unpack(C.text))
    buy:SetScript("OnEnter", function(self)
        bbg:SetColorTexture(unpack(C.hover))
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Buy bag slot", 1, 0.54, 0.24)
        local cost = BankCost()
        if cost then GameTooltip:AddLine(ns.MoneyText(cost), 1, 1, 1) end
        GameTooltip:Show()
    end)
    buy:SetScript("OnLeave", function() bbg:SetColorTexture(unpack(C.control)); GameTooltip:Hide() end)
    bar.buy = buy
    return bar
end

-- colours of the slot states: bought and empty, bought with a bag, next to buy, locked
local STATE_COLOR = {
    empty  = { 0.145, 0.151, 0.170, 1 },
    bag    = { 0.070, 0.074, 0.085, 1 },
    buy    = { 1.000, 0.540, 0.240, 0.45 },
    locked = { 0.030, 0.032, 0.040, 1 },
}
function ns.UpdateBankBar(bar)
    local n = BankPurchased()
    local x = 4
    for k, s in ipairs(bar.slots) do
        s:ClearAllPoints(); s:SetPoint("LEFT", bar, "LEFT", x, 0); x = x + 30
        local hasBag, icon = BankBagHas(k)
        local st = BankSlotState(k, hasBag)
        local c = STATE_COLOR[st]
        s.state:SetColorTexture(c[1], c[2], c[3], c[4])
        if st == "bag" and icon then s.icon:SetTexture(icon); s.icon:SetDesaturated(false)
        elseif st == "bag" then s.icon:SetTexture(EMPTY_BAG); s.icon:SetDesaturated(false)
        elseif st == "empty" then s.icon:SetTexture(EMPTY_BAG); s.icon:SetDesaturated(false)
        elseif st == "buy" then s.icon:SetTexture(EMPTY_BAG); s.icon:SetDesaturated(true)
        else s.icon:SetTexture(EMPTY_BAG); s.icon:SetDesaturated(true) end
        s.icon:SetAlpha(st == "locked" and 0.25 or (st == "buy" and 0.6 or 1))
        s:SetAlpha(ns.bankHidden[k] and 0.35 or 1)
    end
    local buy = bar.buy
    local canBuy = BankCanBuy()
    buy:SetShown(canBuy)
    if canBuy then
        local cost = BankCost()
        buy.text:SetText(cost and ("Buy bag slot  " .. ns.MoneyText(cost)) or "Buy bag slot")
        if not buy.secureSet then buy.secureSet = ns.SetupBankBuy(buy) end
    end
end

-- ------------------------------------------------------------ selling grey items
-- pure: total value of the grey items in a list of { quality, price, count }
function ns.JunkValue(list)
    local v, n = 0, 0
    for _, it in ipairs(list) do
        if it.quality == 0 and (it.price or 0) > 0 then v = v + it.price * (it.count or 1); n = n + 1 end
    end
    return v, n
end
-- grey items in the bags that sell for something: list of { quality, price, count, bag, slot }
function ns.JunkList()
    local out = {}
    for _, bag in ipairs(BagList()) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.quality == 0 and not info.hasNoValue and not info.isLocked and info.hyperlink then
                local price = select(11, C_Item.GetItemInfo(info.hyperlink)) or 0
                local classID = select(12, C_Item.GetItemInfo(info.hyperlink))
                local qi = C_Container.GetContainerItemQuestInfo and C_Container.GetContainerItemQuestInfo(bag, slot)
                local quest = classID == 12 or (qi and (qi.isQuestItem or qi.questID))   -- never sell a quest item
                if price > 0 and not quest then out[#out + 1] = { quality = 0, price = price, count = info.stackCount or 1, bag = bag, slot = slot } end
            end
        end
    end
    return out
end
local atMerchant = false
function ns.AtMerchant() return atMerchant end

-- 0.3.1: sold in passes (the server drops requests past its rate limit), as Free QoL does: the game's
-- SellAllJunkItems when it exists, otherwise a few stacks per pass; stops when nothing more sells
local sweep
local function SellJunk(byHand)
    if not byHand and not P().sellJunk then return end
    if not atMerchant then if byHand then ns.Print("talk to a vendor first.") end return end
    if sweep then return end
    local v0, n0 = ns.JunkValue(ns.JunkList())
    if n0 == 0 then if byHand then ns.Print("no grey item to sell.") end return end
    local last, stalls, passes = math.huge, 0, 0
    local function Pass()
        sweep = nil
        local list = ns.JunkList()
        local n = #list
        if not atMerchant or n == 0 or stalls >= 3 or passes >= 15 then
            local left = ns.JunkValue(list)
            local sold = math.max(0, v0 - (atMerchant and left or 0))
            if sold > 0 then ns.Print("sold grey items for " .. ns.MoneyText(sold) .. ".") end
            ns.LayoutBags()
            return
        end
        if n >= last then stalls = stalls + 1 else stalls = 0 end
        last, passes = n, passes + 1
        if C_MerchantFrame and C_MerchantFrame.SellAllJunkItems then C_MerchantFrame.SellAllJunkItems()
        elseif C_Container.UseContainerItem then
            for i = 1, math.min(n, 6) do C_Container.UseContainerItem(list[i].bag, list[i].slot) end
        end
        sweep = C_Timer.NewTimer(stalls > 0 and 0.8 or 0.4, Pass)
    end
    Pass()
end
ns.SellJunk = SellJunk

-- 0.3.1: for Free Data Bars' "bags" block (and anyone else): open / close Free Bags directly.
-- Returns true when Free Bags handles the bags (false: the game's own bag windows are in use).
local takenOver = false
FreeBagsAPI = FreeBagsAPI or {}
function FreeBagsAPI.Toggle() if takenOver and win then ns.ToggleBags(true); return true end return false end
function FreeBagsAPI.IsShown() return win and win:IsShown() or false end

ns.Module("bags", function()
    win = Build("FreeBagsFrame", "Bags", BagList, nil, function()
        RunSort("bags", BagList(), function()
            if C_Container.SortBags then C_Container.SortBags() elseif SortBags then SortBags() end
        end)
    end, function() SellJunk(true) end)
    bankWin = Build("FreeBagsBankFrame", "Bank", ns.BankList, function() if CloseBankFrame then CloseBankFrame() end end, function()
        RunSort("bank", ns.BankList(), function()
            -- 0.6.2: the character bank is sorted by C_Container.SortBank(Enum.BankType.Character), as Baganator does on
            -- Forever; SortBankBags is the older call and is kept only as a fallback
            if C_Container.SortBank and Enum and Enum.BankType and Enum.BankType.Character ~= nil then
                C_Container.SortBank(Enum.BankType.Character)
            elseif C_Container.SortBankBags then C_Container.SortBankBags()
            elseif SortBankBags then SortBankBags() end
        end)
    end)
    -- 0.6.0: the bank's bag slots and Buy bag slot (the purchase is set up again each time the bank opens)
    bankWin.bankBar = BuildBankBar(bankWin)
    ns.SetupBankBuy(bankWin.bankBar.buy)
    -- 0.8.0: the way back: the bank's reagents to the bags. The click calls it directly (no ns.Safe around the moves)
    bankWin.takeB = SmallButton(bankWin, "Take Reagents", 124)
    bankWin.takeB:SetPoint("BOTTOMRIGHT", -10, 9)
    bankWin.takeB:SetScript("OnClick", TakeFromBank)
    bankWin.takeB:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(ns.TakeLabel(), 1, 0.54, 0.24)
        GameTooltip:AddLine("Moves them from the bank to your bags, as many as fit. A bank bag you have hidden is left alone.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    bankWin.takeB:HookScript("OnLeave", function() GameTooltip:Hide() end)
    -- make the slot pool now, out of combat
    for _, bag in ipairs(BagList()) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do MakeSlot(win, bag, slot) end
    end
    local KR = Enum and Enum.BagIndex and Enum.BagIndex.Keyring
    if KR then for slot = 1, (C_Container.GetContainerNumSlots(KR) or 0) do MakeSlot(win, KR, slot) end end
    -- 0.3.1: the bank now opens beside the bags until you move it (forget a 0.3.0 position)
    if P().bankPosV ~= 2 then P().bankPos = nil; P().bankPosV = 2 end
    -- the bags' contents may not be known at login yet: the "new" baseline is taken a little later
    if C_Timer and C_Timer.After then C_Timer.After(5, function() ns.TakeBaseline() end) else ns.TakeBaseline() end
    -- 0.5.1: footer buttons: Deposit (shown only while the bank is open) and Alts (the other characters' items)
    win.depositB = SmallButton(win, "Deposit Reagents", 124)
    win.depositB:SetPoint("BOTTOM", win, "BOTTOM", -66, 12)
    win.depositB:SetScript("OnClick", function() ns.Safe("deposit", Deposit) end)
    win.depositB:Hide()
    win.altsB = SmallButton(win, "Alts", 56)
    win.altsB:SetPoint("BOTTOM", win, "BOTTOM", 76, 12)
    win.altsB:SetScript("OnClick", function() if ns.ToggleAlts then ns.ToggleAlts() end end)
    -- 0.5.1: this character's bags are kept for the Alts view when the window closes
    win:HookScript("OnHide", function() if ns.SaveBags then ns.Safe("snapshot", ns.SaveBags) end end)
    -- 0.6.2: on the next frame, and only if the bags are really closed: hiding the whole interface also fires OnHide
    -- (the window itself still counts as shown), and one key press can close and reopen the window in the same frame
    win:HookScript("OnHide", function()
        C_Timer.After(0, function() if not win:IsShown() then ns.Safe("new items", ns.FileNew) end end)
    end)
    if P().enabled then TakeOver(); takenOver = true end
    -- bursts of bag events (looting, selling, cooldowns) draw once on the next frames, not once per event
    local dirtyQueued = false
    local function DrawNow()
        dirtyQueued = false
        if win:IsShown() then ns.Safe("layout", Layout, win) end
        if bankWin:IsShown() then ns.Safe("layout bank", Layout, bankWin) end
    end
    local function Dirty()
        if not (win:IsShown() or bankWin:IsShown()) then return end
        if not (C_Timer and C_Timer.After) then return DrawNow() end
        if dirtyQueued then return end
        dirtyQueued = true
        C_Timer.After(0.05, DrawNow)
    end
    for _, e in ipairs({ "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "PLAYER_MONEY", "INVENTORY_SEARCH_UPDATE",
                         "BAG_CONTAINER_UPDATE", "PLAYERBANKSLOTS_CHANGED", "PLAYERBANKBAGSLOTS_CHANGED", "GET_ITEM_INFO_RECEIVED" }) do   -- late item data: redraw (item levels, names)
        ns.On(e, Dirty)
    end
    ns.On("BANKFRAME_OPENED", function() ns.Safe("bank", BankOpened) end)
    ns.On("BANK_TAB_SETTINGS_UPDATED", Dirty)   -- 0.6.0: a bag bought: the bag slots and the price follow
    ns.On("BANKFRAME_CLOSED", function() ns.Safe("bank", BankClosed) end)
    ns.On("MERCHANT_SHOW", function() atMerchant = true; ns.Safe("sell", SellJunk); Dirty() end)
    ns.On("MERCHANT_CLOSED", function() atMerchant = false; Dirty() end)
    ns.On("PLAYER_REGEN_ENABLED", function()
        for _, b in ipairs(sortButtons) do b:SetEnabled(true) end
        if pendingCombat then pendingCombat = false; Dirty() end
    end)
    ns.On("PLAYER_REGEN_DISABLED", function() for _, b in ipairs(sortButtons) do b:SetEnabled(false) end end)
    ns.OnSetting(function() Place(win); Place(bankWin); Dirty() end)
end)

-- Free UI layout: bags above the bottom-right corner, bank above the chat (keys BG:bags, BG:bank), profile "Free UI"
local LFL = LibStub("LibFreeLayout-1.0", true)
if LFL and LFL.RegisterApplier then
    LFL:RegisterApplier(ADDON, function(layout)
        local b, k = layout["BG:bags"], layout["BG:bank"]
        if not (b or k) then return end
        local new = ns.profiles and not ns.profiles.store.profiles["Free UI"]
        if ns.profiles then ns.profiles:Set("Free UI", ns.profiles:Current()) end
        local p = P()
        -- 0.7.0: a new profile starts with the categories and the keyring; a later run keeps the player's choice
        if new then p.categories, p.showKeyring = true, true end
        if b then p.anchor = b.point; p.pos = { corner = b.point, x = b.x, y = b.y } end
        if k then p.bankPos = { corner = k.point, x = k.x, y = k.y }; p.bankPosV = 2 end
        ns.Changed()
    end)
end
