-- Free Bags - all bags in one window.
--
-- Read in EllesmereUI's Bags (no code copied):
--   * a slot is the game's own item button (ContainerFrameItemButtonTemplate) on a parent frame that carries the
--     bag ID; the button carries the slot. Using, moving and selling items then go through the game's own code;
--   * secure buttons are never created in combat: the pool is made at login, and a missing one waits for combat end;
--   * the game's bag windows are kept closed out of sight (moved into a hidden frame), except Forever's keyring;
--   * opening and closing follow the game's own functions through post-hooks (ToggleBackpack, ToggleBag, OpenAllBags,
--     CloseAllBags, ToggleAllBags); one key press can call two of them, so a second toggle in the same frame is ignored.

local ADDON, ns = ...
local UI = LibStub("LibFreeUI-1.0")
local C = UI.C

local win, slots, parents = nil, {}, {}
local query = ""
local lastToggle = -1
local pendingCombat = false

local BAGS = {}
for b = 0, (NUM_BAG_SLOTS or 4) do BAGS[#BAGS + 1] = b end

-- ------------------------------------------------------------ pure helpers
-- does an item match the search? (name or type, case-insensitive; empty query matches all)
function ns.Matches(q, name, kind)
    if not q or q == "" then return true end
    q = q:lower()
    if name and name:lower():find(q, 1, true) then return true end
    if kind and kind:lower():find(q, 1, true) then return true end
    return false
end
-- grid position of the i-th slot (1-based) -> x, y offsets
function ns.SlotXY(i, cols, size, gap)
    local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
    return col * (size + gap), -row * (size + gap)
end
function ns.MoneyText(c)
    c = math.floor(c or 0)
    return string.format("|cffffd25a%dg|r |cffc7c7cf%ds|r |cffeda55f%dc|r", math.floor(c / 10000), math.floor(c / 100) % 100, c % 100)
end

-- new item? (setting on, slot filled, game says new; any error = not new)
function ns.IsNew(P, info, bag, slot)
    if not (P.newGlow and info and C_NewItems and C_NewItems.IsNewItem) then return false end
    local ok, new = pcall(C_NewItems.IsNewItem, bag, slot)
    return ok and new == true
end

-- ------------------------------------------------------------ slots
local function Parent(bag)
    if parents[bag] then return parents[bag] end
    local f = CreateFrame("Frame", nil, win.grid)
    f:SetID(bag); f:SetAllPoints()
    parents[bag] = f
    return f
end

local function MakeSlot(bag, slot)
    if InCombatLockdown() then return nil end
    local key = bag * 100 + slot
    if slots[key] then return slots[key] end
    local btn = CreateFrame("ItemButton", nil, Parent(bag), "ContainerFrameItemButtonTemplate")
    btn:SetID(slot)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn.fbBag, btn.fbSlot = bag, slot
    btn.fbLevel = btn:CreateFontString(nil, "OVERLAY"); UI.SetFont(btn.fbLevel, 11, "OUTLINE")
    btn.fbLevel:SetPoint("TOPLEFT", 2, -2)
    btn.fbEmpty = btn:CreateTexture(nil, "BACKGROUND", nil, -1); btn.fbEmpty:SetAllPoints(); btn.fbEmpty:SetColorTexture(1, 1, 1, 0.05)
    -- new item: our own soft glow (the template's NewItemTexture is not on every client), cleared on hover
    btn.fbNew = btn:CreateTexture(nil, "OVERLAY", nil, 2); btn.fbNew:SetAllPoints()
    btn.fbNew:SetTexture("Interface\\Buttons\\UI-ActionButton-Border"); btn.fbNew:SetBlendMode("ADD")
    btn.fbNew:SetTexCoord(0.2, 0.8, 0.2, 0.8); btn.fbNew:SetVertexColor(1, 0.8, 0.3, 0.9); btn.fbNew:Hide()
    btn:HookScript("OnEnter", function(self)
        if self.fbNew:IsShown() then
            self.fbNew:Hide()
            if C_NewItems and C_NewItems.RemoveNewItem then C_NewItems.RemoveNewItem(self.fbBag, self.fbSlot) end
        end
    end)
    slots[key] = btn
    return btn
end

local function Fill(btn, P)
    local bag, slot = btn.fbBag, btn.fbSlot
    local info = C_Container.GetContainerItemInfo(bag, slot)
    local tex = info and info.iconFileID
    if SetItemButtonTexture then SetItemButtonTexture(btn, tex) end
    if SetItemButtonCount then SetItemButtonCount(btn, info and info.stackCount or 0) end
    if SetItemButtonDesaturated then SetItemButtonDesaturated(btn, info and info.isLocked) end
    local q = info and info.quality
    if SetItemButtonQuality then SetItemButtonQuality(btn, (P.qualityBorders and q and q >= 2) and q or nil, info and info.hyperlink) end
    btn.fbEmpty:SetShown(not info)
    btn.fbNew:SetShown(ns.IsNew(P, info, bag, slot))
    -- cooldown
    if btn.Cooldown and C_Container.GetContainerItemCooldown and CooldownFrame_Set then
        local start, dur, enable = C_Container.GetContainerItemCooldown(bag, slot)
        CooldownFrame_Set(btn.Cooldown, start, dur, enable)
    end
    -- item level on equipment
    local lvl = ""
    if P.itemLevel and info and info.hyperlink and C_Item.GetDetailedItemLevelInfo then
        local equip = select(9, C_Item.GetItemInfo(info.hyperlink))
        if equip and equip ~= "" and equip ~= "INVTYPE_BAG" and (q or 0) >= 1 then lvl = C_Item.GetDetailedItemLevelInfo(info.hyperlink) or "" end
    end
    btn.fbLevel:SetText(lvl)
    -- search and junk
    local alpha = 1
    if info then
        local name, _, _, _, _, kind = C_Item.GetItemInfo(info.hyperlink or "")
        if not ns.Matches(query, name, kind) then alpha = 0.2
        elseif P.junkDim and q == 0 then alpha = 0.55 end
    end
    btn:SetAlpha(alpha)
end

local function Layout()
    if not win then return end
    local P = ns.P()
    local cols, size, gap = tonumber(P.columns) or 12, tonumber(P.slotSize) or 36, tonumber(P.spacing) or 4
    local i, free, total = 0, 0, 0
    for _, bag in ipairs(BAGS) do
        local n = C_Container.GetContainerNumSlots(bag) or 0
        for slot = 1, n do
            local btn = slots[bag * 100 + slot] or MakeSlot(bag, slot)
            if not btn then pendingCombat = true else
                i = i + 1
                total = total + 1
                btn:SetSize(size, size)
                btn:ClearAllPoints()
                local x, y = ns.SlotXY(i, cols, size, gap)
                btn:SetPoint("TOPLEFT", win.grid, "TOPLEFT", x, y)
                Fill(btn, P)
                if not C_Container.GetContainerItemInfo(bag, slot) then free = free + 1 end
                btn:Show()
            end
        end
        -- slots beyond a smaller bag
        for slot = n + 1, 40 do local b = slots[bag * 100 + slot]; if b then b:Hide() end end
    end
    local rowsN = math.max(1, math.ceil(i / cols))
    win.grid:SetSize(cols * (size + gap) - gap, rowsN * (size + gap) - gap)
    win:SetSize(win.grid:GetWidth() + 20, win.grid:GetHeight() + 92)
    win.free:SetText(free .. " / " .. total .. " free")
    win.money:SetText(ns.MoneyText(GetMoney()))
    win:SetScale(tonumber(P.scale) or 1)
end
ns.LayoutBags = Layout

-- ------------------------------------------------------------ window
local function Place()
    local P = ns.P()
    win:ClearAllPoints()
    if P.pos then win:SetPoint("CENTER", UIParent, "CENTER", P.pos.x, P.pos.y)
    else win:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -60, 110) end
end

local function Build()
    win = CreateFrame("Frame", "FreeBagsFrame", UIParent)
    win:SetFrameStrata("HIGH"); win:SetToplevel(true); win:EnableMouse(true); win:SetMovable(true); win:SetClampedToScreen(true)
    tinsert(UISpecialFrames, "FreeBagsFrame")
    local bg = win:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(unpack(C.bg))
    local top = win:CreateTexture(nil, "BORDER"); top:SetHeight(2); top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetColorTexture(unpack(C.accent))
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local cx, cy = self:GetCenter(); local ux, uy = UIParent:GetCenter(); local s = self:GetScale()
        ns.P().pos = { x = math.floor(cx * s - ux + 0.5) / s, y = math.floor(cy * s - uy + 0.5) / s }
        Place()
    end)
    local title = win:CreateFontString(nil, "OVERLAY"); UI.SetFont(title, 14); title:SetPoint("TOPLEFT", 10, -10); title:SetText("Bags")
    title:SetTextColor(unpack(C.text))
    -- search
    local search = CreateFrame("EditBox", nil, win); search:SetSize(180, 22); search:SetPoint("TOPLEFT", 60, -6)
    search:SetAutoFocus(false); search:SetTextInsets(6, 6, 0, 0); UI.SetFont(search, 12); search:SetTextColor(unpack(C.text))
    local sbg = search:CreateTexture(nil, "BACKGROUND"); sbg:SetAllPoints(); sbg:SetColorTexture(unpack(C.control))
    local ph = search:CreateFontString(nil, "OVERLAY"); UI.SetFont(ph, 12); ph:SetPoint("LEFT", 6, 0); ph:SetTextColor(unpack(C.muted)); ph:SetText("Search")
    search:SetScript("OnTextChanged", function(self, user)
        ph:SetShown(self:GetText() == "")
        if user then query = self:GetText() or ""; Layout() end
    end)
    search:SetScript("OnEscapePressed", function(self) self:SetText(""); query = ""; ph:Show(); self:ClearFocus(); Layout() end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    win.search = search
    -- sort and close
    local close = CreateFrame("Button", nil, win); close:SetSize(22, 22); close:SetPoint("TOPRIGHT", -6, -6)
    local x = close:CreateFontString(nil, "OVERLAY"); UI.SetFont(x, 16); x:SetPoint("CENTER"); x:SetText("×"); x:SetTextColor(unpack(C.dim))
    close:SetScript("OnClick", function() win:Hide() end)
    local sort = CreateFrame("Button", nil, win); sort:SetSize(46, 22); sort:SetPoint("RIGHT", close, "LEFT", -6, 0)
    local sbg2 = sort:CreateTexture(nil, "BACKGROUND"); sbg2:SetAllPoints(); sbg2:SetColorTexture(unpack(C.control))
    local st = sort:CreateFontString(nil, "OVERLAY"); UI.SetFont(st, 12); st:SetPoint("CENTER"); st:SetText("Sort"); st:SetTextColor(unpack(C.text))
    sort:SetScript("OnClick", function()
        if InCombatLockdown() then ns.Print("not during a fight.") return end
        if C_Container.SortBags then C_Container.SortBags() elseif SortBags then SortBags() end
    end)
    -- grid and footer
    win.grid = CreateFrame("Frame", nil, win); win.grid:SetPoint("TOPLEFT", 10, -38)
    win.free = win:CreateFontString(nil, "OVERLAY"); UI.SetFont(win.free, 12); win.free:SetPoint("BOTTOMLEFT", 10, 12); win.free:SetTextColor(unpack(C.dim))
    win.money = win:CreateFontString(nil, "OVERLAY"); UI.SetFont(win.money, 12); win.money:SetPoint("BOTTOMRIGHT", -10, 12)
    win:SetScript("OnShow", function() Layout() end)
    win:SetScript("OnHide", function() search:ClearFocus() end)
    win:Hide()
    Place()
end

function ns.ToggleBags(force)
    if not win then return end
    local now = GetTime()
    if not force and now == lastToggle then return end   -- one key press may call two toggles
    lastToggle = now
    win:SetShown(not win:IsShown())
end
local function OpenBags() if win and not win:IsShown() then win:Show() end end
local function CloseBags() if win and win:IsShown() then win:Hide() end end

-- ------------------------------------------------------------ the game's bag windows
local hidden
local function ParkBlizzard()
    if not hidden then
        hidden = CreateFrame("Frame"); hidden:Hide(); hidden:SetAllPoints(UIParent)
        local home = ContainerFrameContainer or UIParent
        hidden:SetFrameStrata(home:GetFrameStrata()); hidden:SetFrameLevel(home:GetFrameLevel())
    end
    local KEYRING = Enum and Enum.BagIndex and Enum.BagIndex.Keyring
    for i = 1, 13 do
        local f = _G["ContainerFrame" .. i]
        local keyring = KEYRING and f and f:IsShown() and f.MatchesBagID and f:MatchesBagID(KEYRING)
        if f and not keyring then f:SetParent(hidden) end
    end
    if ContainerFrameCombinedBags then ContainerFrameCombinedBags:SetParent(hidden) end
end

local function TakeOver()
    local KEYRING = Enum and Enum.BagIndex and Enum.BagIndex.Keyring
    ParkBlizzard()
    hooksecurefunc("ToggleAllBags", function() ns.ToggleBags(); ParkBlizzard() end)
    hooksecurefunc("ToggleBackpack", function() ns.ToggleBags(); ParkBlizzard() end)
    hooksecurefunc("ToggleBag", function(id)
        if KEYRING and id == KEYRING then
            local f = ContainerFrameUtil_GetShownFrameForID and ContainerFrameUtil_GetShownFrameForID(KEYRING)
            if f then f:SetParent(ContainerFrameContainer or UIParent) end
            return
        end
        ns.ToggleBags(); ParkBlizzard()
    end)
    hooksecurefunc("OpenAllBags", function() OpenBags(); ParkBlizzard() end)
    hooksecurefunc("CloseAllBags", function() CloseBags() end)
end

ns.Module("bags", function()
    Build()
    -- make the slot pool now, out of combat
    for _, bag in ipairs(BAGS) do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do MakeSlot(bag, slot) end
    end
    if ns.P().enabled then TakeOver() end
    local function Dirty() if win:IsShown() then ns.Safe("layout", Layout) end end
    for _, e in ipairs({ "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "PLAYER_MONEY", "INVENTORY_SEARCH_UPDATE", "BAG_CONTAINER_UPDATE" }) do
        ns.On(e, Dirty)
    end
    ns.On("PLAYER_REGEN_ENABLED", function() if pendingCombat then pendingCombat = false; Dirty() end end)
    ns.OnSetting(function() Place(); Dirty() end)
end)
