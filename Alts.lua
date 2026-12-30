-- Free Bags 0.6.0 - the other characters' bags and bank, as a read-only grid like the bags window.
-- Each character keeps a snapshot. 0.7.1: its bags and keyring a few seconds after login, then two seconds after each
-- change and at logout; its bank while it is open, and when it closes. For every container: its slot count and the items
-- in it (bag, slot, item ID, count, quality, icon, hyperlink). It lives in the account's FreeBagsDB.chars, one record
-- per character under its full name:
--   { name, guid, class, v = 2, at = { bags = time, bank = time, keys = time },
--     slots = { bags = { {id, n, items = { [slot] = {b,s,id,n,q,t,l} }} }, bank = {...}, keys = {...} } }
-- t (0.7.0 and before) was one time for the bags and the bank, whichever was read last.
-- The Alts window picks a character (a list), filters by name or type, and never moves an item.
-- Records written by 0.5.x (item counts only) are ignored until that character's bags are read once.

local ADDON, ns = ...
local UI = LibStub("LibFreeUI-1.0")
local C = UI.C

local COLS, SIZE, GAP = 12, 36, 4
local PITCH = SIZE + GAP
local VIEW_H = 11 * PITCH + 24           -- height of the scrolled part
local HEAD_H, NOTE_H = 24, 24            -- a section's title, and the line of a section never read
local SECTIONS = { { "bags", "Bags" }, { "bank", "Bank" }, { "keys", "Keyring" } }
local WIDTH = COLS * PITCH - GAP + 24
local view, current, rowOffset = nil, nil, 0
local cells, heads = {}, {}

-- ------------------------------------------------------------ snapshots
-- a value the game hides (a secret value in combat, for instance) is not stored
local function Plain(v, kind)
    if v == nil or ns.IsSecret(v) then return nil end
    if kind and type(v) ~= kind then return nil end
    return v
end

-- the containers of a list (bag IDs): each with its slot count and the items found in it
local function Pack(list)
    local out = {}
    for _, bag in ipairs(list) do
        local n = C_Container.GetContainerNumSlots(bag) or 0
        if n > 0 then
            local c = { id = bag, n = n, items = {} }
            for slot = 1, n do
                local info = C_Container.GetContainerItemInfo(bag, slot)
                local id = info and Plain(info.itemID, "number")
                if id then
                    local count = Plain(info.stackCount, "number") or 1
                    c.items[slot] = {
                        b = bag, s = slot, id = id, n = count,
                        q = Plain(info.quality, "number"), t = Plain(info.iconFileID, "number"),
                        l = Plain(info.hyperlink, "string"),
                    }
                end
            end
            out[#out + 1] = c
        end
    end
    return out
end

-- "First Surname": UnitName gives the two parts apart on this client. 0.7.0 kept the first name alone, so two characters
-- with the same first name shared one record.
local function FullName()
    local LFP = LibStub("LibFreeProfiles-1.0", true)
    local name = LFP and LFP.FullName and ns.Str(LFP.FullName())
    if name and name:find(" ", 1, true) then return name end
    local first, surname = UnitName("player")
    first, surname = ns.Str(first), ns.Str(surname)
    if first and surname and surname ~= "" and not first:find(" ", 1, true) then return first .. " " .. surname end
    return name or first
end

-- this character's key: the full name; the game's own id tells apart two characters that would still have the same one
local function CharKey(chars)
    local name, guid = FullName(), UnitGUID and ns.Str(UnitGUID("player")) or nil
    if not name or name == "" then return nil end
    local rec = chars[name]
    if rec and rec.guid and guid and rec.guid ~= guid then return name .. " (" .. guid:sub(-6) .. ")", name, guid end
    return name, name, guid
end

-- 0.7.1: records of 0.7.0 and before ("First-Realm") go under the full name of the character. profileKeys lists the full
-- names of the characters who used the addon: when a single one has this first name, the record is theirs. With none or
-- several nothing says whose it is: the record stays as it is. Pure. Returns the names moved and the ones kept.
function ns.MoveOldNames(chars, profileKeys)
    local owners, old, moved, kept = {}, {}, {}, {}
    for key in pairs(profileKeys or {}) do
        local full = tostring(key):match("^(.-) %- ") or ""
        local first = full:match("^(%S+) ")
        if first then
            owners[first] = owners[first] or {}
            owners[first][full] = true
        end
    end
    for key, rec in pairs(chars) do
        if type(rec) == "table" and rec.realm ~= nil and key == tostring(rec.name) .. "-" .. rec.realm then old[#old + 1] = key end
    end
    table.sort(old)
    for _, key in ipairs(old) do
        local rec, target = chars[key], nil
        if rec.name:find(" ", 1, true) then target = rec.name
        elseif owners[rec.name] then
            target = next(owners[rec.name])
            if next(owners[rec.name], target) then target = nil end
        end
        if target and chars[target] then target = nil end         -- a newer record is there: neither is touched
        if target then
            chars[key], chars[target] = nil, rec
            rec.name = target
            moved[#moved + 1] = key
        else
            kept[#kept + 1] = key
        end
    end
    return moved, kept
end

local function HasItems(list)
    for _, c in ipairs(list or {}) do if next(c.items) then return true end end
    return false
end

-- where = "bags", "bank" or "keys": only the part that was read is replaced (an unloaded bank keeps its last snapshot)
local Draw
local function Save(where)
    local db, P = ns.GetDB(), ns.P()
    if not db or not P or P.altsSnapshot == false then return end
    db.chars = db.chars or {}
    local key, name, guid = CharKey(db.chars)
    if not key then return end
    local list
    if where == "bank" then
        -- a bank bag hidden by a click is still in the bank
        local hidden = ns.bankHidden
        ns.bankHidden = nil
        list = ns.BankList()
        ns.bankHidden = hidden
    elseif where == "keys" then
        local KR = Enum and Enum.BagIndex and Enum.BagIndex.Keyring
        list = KR and { KR } or {}
    else list = ns.BagList() end
    local packed = Pack(list)
    if #packed == 0 then return end
    local rec = db.chars[key] or {}
    rec.slots = rec.slots or {}
    -- slots without a single item: the game has not sent them yet, or has dropped them already (login, logout)
    if where ~= "keys" and not HasItems(packed) and HasItems(rec.slots[where]) then return end
    local cls
    if UnitClass then _, cls = UnitClass("player") end
    rec.name, rec.guid, rec.class, rec.v = name, guid or rec.guid, ns.Str(cls) or rec.class, 2
    rec.bags, rec.bank = nil, nil            -- 0.5.x format, replaced by the slots below
    rec.slots[where] = packed
    rec.at = rec.at or {}
    rec.at[where] = time()
    db.chars[key] = rec
    if Draw then Draw() end
end
function ns.SaveBags() Save("bags"); Save("keys") end
function ns.SaveBank() Save("bank") end

-- ------------------------------------------------------------ the Alts window
local function ItemName(id)
    local name, _, _, _, _, kind = C_Item.GetItemInfo(id)
    return ns.Str(name), ns.Str(kind)
end

local function Records()
    local db = ns.GetDB()
    local keys = {}
    for k, rec in pairs((db and db.chars) or {}) do
        if rec.v == 2 and rec.slots then keys[#keys + 1] = k end
    end
    table.sort(keys)
    return keys, db and db.chars or {}
end

local function ClassColor(rec)
    local cc = rec.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[rec.class]
    return cc and cc.colorStr
end

-- the lines of the current character, section by section: a title, then rows of cells
-- a line is { h, head = "bags", note, used, total } or { h, note = text } or { h, cells = { { item or nil, dim }, ... } }
function ns.AltsLines(rec, q)
    local lines = {}
    for _, sec in ipairs(SECTIONS) do
        local where = sec[1]
        local list = rec.slots and rec.slots[where]
        -- the keyring only when it was read; the bags and the bank always, to say when they are missing
        if list or where ~= "keys" then
            local head = { h = HEAD_H, head = sec[2], where = where, used = 0, total = 0 }
            lines[#lines + 1] = head
            local row
            for _, c in ipairs(list or {}) do
                for slot = 1, c.n do
                    local it = c.items[slot]
                    head.total = head.total + 1
                    if it then head.used = head.used + 1 end
                    local dim = false
                    if it and q ~= "" then
                        local name, kind = ItemName(it.id)
                        dim = not ns.Matches(q, name, kind)
                    end
                    if it or where ~= "keys" then           -- the keyring: its keys only
                        if not row or #row.cells >= COLS then row = { h = PITCH, cells = {} }; lines[#lines + 1] = row end
                        row.cells[#row.cells + 1] = { item = it, dim = dim }
                    end
                end
            end
            if not list then lines[#lines + 1] = { h = NOTE_H, note = where == "bank" and "Not read yet: open the bank with this character." or "Not read yet: log in with this character." }
            elseif not row then lines[#lines + 1] = { h = NOTE_H, note = "No key." } end
        end
    end
    return lines
end

-- when a section was last read. 0.7.0 kept one time for all: that section was read then or before.
function ns.AltsStamp(rec, where, now)
    local t = rec.at and rec.at[where]
    local old = not t and rec.t
    t = t or rec.t
    if not t then return "" end
    local day = date("%Y%m%d", t)
    local text = day == date("%Y%m%d", now) and "today" or day == date("%Y%m%d", now - 86400) and "yesterday" or date("%d/%m", t)
    return (old and "updated by " or "updated ") .. text .. " " .. date("%H:%M", t)
end

local function RecName(key, rec)
    if key:find(" ", 1, true) or key == CharKey(ns.GetDB().chars) then return key end
    return tostring(rec.name) .. " (older data)"
end

local function MakeCell(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(SIZE, SIZE)
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetColorTexture(unpack(C.control))
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 1, -1); b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.edges = {}
    for _, side in ipairs({ "T", "B", "L", "R" }) do
        local e = b:CreateTexture(nil, "OVERLAY")
        if side == "T" then e:SetPoint("TOPLEFT"); e:SetPoint("TOPRIGHT"); e:SetHeight(1)
        elseif side == "B" then e:SetPoint("BOTTOMLEFT"); e:SetPoint("BOTTOMRIGHT"); e:SetHeight(1)
        elseif side == "L" then e:SetPoint("TOPLEFT"); e:SetPoint("BOTTOMLEFT"); e:SetWidth(1)
        else e:SetPoint("TOPRIGHT"); e:SetPoint("BOTTOMRIGHT"); e:SetWidth(1) end
        b.edges[#b.edges + 1] = e
    end
    b.count = b:CreateFontString(nil, "OVERLAY"); UI.SetFont(b.count, 12, "OUTLINE"); b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.15)
    b:SetScript("OnEnter", function(self)
        if not self.item then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local ok = self.item.l and pcall(GameTooltip.SetHyperlink, GameTooltip, self.item.l)
        if not ok then GameTooltip:AddLine(ItemName(self.item.id) or ("item " .. self.item.id), 1, 1, 1) end
        GameTooltip:AddLine("Read only, " .. (self.stamp or "") .. ".", 0.5, 0.52, 0.56, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function SetEdges(b, color)
    for _, e in ipairs(b.edges) do
        if color then e:SetColorTexture(color[1], color[2], color[3], 1); e:Show() else e:Hide() end
    end
end

-- a section's title, as in the bags window: its name, a thin line, then how full it is and when it was read
local function MakeHead(parent)
    local h = { label = parent:CreateFontString(nil, "OVERLAY"), info = parent:CreateFontString(nil, "OVERLAY"), line = parent:CreateTexture(nil, "ARTWORK") }
    UI.SetFont(h.label, 13); h.label:SetTextColor(unpack(C.text))
    UI.SetFont(h.info, 11); h.info:SetTextColor(unpack(C.dim))
    h.line:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], 0.35); h.line:SetHeight(1)
    function h:Shown(on) self.label:SetShown(on); self.info:SetShown(on); self.line:SetShown(on) end
    return h
end

local function DrawHead(h, line, y, rec)
    h.label:ClearAllPoints(); h.info:ClearAllPoints(); h.line:ClearAllPoints()
    h.label:SetPoint("TOPLEFT", view.grid, "TOPLEFT", 0, y - 3)
    h:Shown(true)
    if line.note then
        h.label:SetText(""); h.info:SetText(line.note); h.line:Hide()
        h.info:SetPoint("TOPLEFT", view.grid, "TOPLEFT", 0, y - 3)
        return
    end
    h.label:SetText(line.head)
    h.info:SetPoint("TOPRIGHT", view.grid, "TOPRIGHT", 0, y - 4)
    local stamp = ns.AltsStamp(rec, line.where, time())
    h.info:SetText(line.total == 0 and "" or line.where == "keys" and line.used .. (line.used == 1 and " key" or " keys") .. "  ·  " .. stamp
        or line.used .. " / " .. line.total .. " slots  ·  " .. stamp)
    h.line:SetPoint("LEFT", h.label, "RIGHT", 8, 0); h.line:SetPoint("RIGHT", h.info, "LEFT", -8, 0)
end

function Draw()
    if not view or not view:IsShown() then return end
    local keys, chars = Records()
    for _, c in ipairs(cells) do c:Hide() end
    for _, h in ipairs(heads) do h:Shown(false) end
    if #keys == 0 then
        view.pick:SetPick("No character yet")
        view.foot:SetText("Each character is listed once you have logged in with it.")
        return
    end
    if not current or not chars[current] or not (chars[current].v == 2 and chars[current].slots) then
        local me = CharKey(chars)
        current = me and chars[me] and chars[me].slots and me or keys[1]
    end
    local rec = chars[current]
    view.pick:SetPick(RecName(current, rec))
    local lines = ns.AltsLines(rec, ns.ParseQuery(view.search:GetText() or "").text)
    -- the furthest the list scrolls: its last lines fill the window
    local last, h = #lines, 0
    while last >= 1 and h + lines[last].h <= VIEW_H do h = h + lines[last].h; last = last - 1 end
    local top = last                                      -- lines above the window once scrolled to the end
    rowOffset = math.max(0, math.min(rowOffset, top))
    local y, nc, nh, stamp = 0, 0, 0, nil
    for i, line in ipairs(lines) do
        if line.head then stamp = ns.AltsStamp(rec, line.where, time()) end
        if i > rowOffset then
            if y + line.h > VIEW_H then break end
            if line.cells then
                for col, cell in ipairs(line.cells) do
                    nc = nc + 1
                    local btn = cells[nc]
                    if not btn then btn = MakeCell(view.grid); cells[nc] = btn end
                    btn:ClearAllPoints()
                    btn:SetPoint("TOPLEFT", view.grid, "TOPLEFT", (col - 1) * PITCH, -y)
                    btn:Show()
                    local it = cell.item
                    btn.item, btn.stamp = it, stamp
                    if it then
                        btn.icon:SetTexture(it.t or "Interface\\Icons\\INV_Misc_QuestionMark")
                        btn.count:SetText(it.n and it.n > 1 and it.n or "")
                        local qc = it.q and ITEM_QUALITY_COLORS and it.q >= 2 and ITEM_QUALITY_COLORS[it.q]
                        SetEdges(btn, qc and { qc.r, qc.g, qc.b } or nil)
                    else
                        btn.icon:SetTexture(nil)
                        btn.count:SetText("")
                        SetEdges(btn, nil)
                    end
                    btn:SetAlpha(cell.dim and 0.2 or 1)
                end
            else
                nh = nh + 1
                if not heads[nh] then heads[nh] = MakeHead(view.grid) end
                DrawHead(heads[nh], line, -y, rec)
            end
            y = y + line.h
        end
    end
    view.foot:SetText(top > 0 and "Mouse wheel to scroll  ·  read only" or "Read only")
end

-- the character list, opened from the chooser
local function BuildList(w)
    local f = CreateFrame("Frame", nil, w)
    f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetFrameLevel(w:GetFrameLevel() + 20)
    f:SetPoint("TOPLEFT", w.pick, "BOTTOMLEFT", 0, -2)
    f:SetWidth(240)
    local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(unpack(C.panel))
    f.rows = {}
    f:Hide()
    return f
end

local function FillList()
    local f = view.list
    local keys, chars = Records()
    for _, r in ipairs(f.rows) do r:Hide() end
    local y = -2
    for i, k in ipairs(keys) do
        local r = f.rows[i]
        if not r then
            r = CreateFrame("Button", nil, f); r:SetHeight(20)
            r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.12)
            r.text = r:CreateFontString(nil, "OVERLAY"); UI.SetFont(r.text, 12); r.text:SetPoint("LEFT", 6, 0)
            r:SetScript("OnClick", function(self)
                current = self.key; rowOffset = 0
                f:Hide(); Draw()
            end)
            f.rows[i] = r
        end
        r.key = k
        r:SetPoint("TOPLEFT", f, "TOPLEFT", 0, y); r:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        local rec = chars[k]
        local cc = ClassColor(rec)
        r.text:SetText((cc and ("|c" .. cc) or "") .. RecName(k, rec) .. (cc and "|r" or ""))
        r:Show()
        y = y - 20
    end
    f:SetHeight(math.max(20, -y + 2))
end

local function BuildView()
    local w = CreateFrame("Frame", "FreeBagsAltsFrame", UIParent)
    w:SetSize(WIDTH, 600); w:SetPoint("CENTER"); w:SetFrameStrata("DIALOG"); w:SetToplevel(true)
    w:SetMovable(true); w:EnableMouse(true); w:EnableMouseWheel(true); w:SetClampedToScreen(true)
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart", function(self) self:StartMoving() end)
    w:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    w:SetScript("OnMouseWheel", function(_, delta) rowOffset = math.max(0, rowOffset - delta * 2); Draw() end)
    tinsert(UISpecialFrames, "FreeBagsAltsFrame")
    local bg = w:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(unpack(C.bg))
    local top = w:CreateTexture(nil, "BORDER"); top:SetHeight(2); top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT")
    top:SetColorTexture(unpack(C.accent))
    local title = w:CreateFontString(nil, "OVERLAY"); UI.SetFont(title, 14); title:SetPoint("TOPLEFT", 10, -10)
    title:SetText("Characters"); title:SetTextColor(unpack(C.text))
    local close = CreateFrame("Button", nil, w); close:SetSize(22, 22); close:SetPoint("TOPRIGHT", -6, -6)
    local x = close:CreateFontString(nil, "OVERLAY"); UI.SetFont(x, 16); x:SetPoint("CENTER"); x:SetText("×"); x:SetTextColor(unpack(C.dim))
    close:SetScript("OnClick", function() w:Hide() end)

    -- the character chooser (a list under it)
    local pick = CreateFrame("Button", nil, w); pick:SetSize(240, 22); pick:SetPoint("TOPLEFT", 10, -38)
    local pbg = pick:CreateTexture(nil, "BACKGROUND"); pbg:SetAllPoints(); pbg:SetColorTexture(unpack(C.control))
    pick.text = pick:CreateFontString(nil, "OVERLAY"); UI.SetFont(pick.text, 12); pick.text:SetPoint("LEFT", 6, 0); pick.text:SetTextColor(unpack(C.text))
    local arrow = pick:CreateFontString(nil, "OVERLAY"); UI.SetFont(arrow, 12); arrow:SetPoint("RIGHT", -8, 0); arrow:SetTextColor(unpack(C.dim)); arrow:SetText("v")
    pick:SetScript("OnEnter", function() pbg:SetColorTexture(unpack(C.hover)) end)
    pick:SetScript("OnLeave", function() pbg:SetColorTexture(unpack(C.control)) end)
    pick:SetScript("OnClick", function()
        if view.list:IsShown() then view.list:Hide() else FillList(); view.list:Show() end
    end)
    w.pick = pick
    function pick:SetPick(t) self.text:SetText(t) end
    w.list = BuildList(w)

    local search = CreateFrame("EditBox", nil, w); search:SetSize(228, 22); search:SetPoint("TOPRIGHT", -10, -38)
    search:SetAutoFocus(false); search:SetTextInsets(6, 6, 0, 0); UI.SetFont(search, 12); search:SetTextColor(unpack(C.text))
    local sbg = search:CreateTexture(nil, "BACKGROUND"); sbg:SetAllPoints(); sbg:SetColorTexture(unpack(C.control))
    local ph = search:CreateFontString(nil, "OVERLAY"); UI.SetFont(ph, 12); ph:SetPoint("LEFT", 6, 0); ph:SetTextColor(unpack(C.muted))
    ph:SetText("Filter by name or type")
    search:SetScript("OnTextChanged", function(self, user)
        ph:SetShown(self:GetText() == "")
        if user then rowOffset = 0; Draw() end
    end)
    search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    w.search = search

    w.grid = CreateFrame("Frame", nil, w); w.grid:SetPoint("TOPLEFT", 12, -72)
    w.grid:SetSize(COLS * PITCH - GAP, VIEW_H)

    w.foot = w:CreateFontString(nil, "OVERLAY"); UI.SetFont(w.foot, 11); w.foot:SetPoint("BOTTOMLEFT", 12, 12)
    w.foot:SetTextColor(unpack(C.muted))
    w:SetHeight(72 + VIEW_H + 32)
    w:SetScript("OnShow", function() rowOffset = 0; w.list:Hide(); Draw() end)
    w:Hide()
    return w
end

function ns.ToggleAlts()
    if not view then view = BuildView() end
    if view:IsShown() then view:Hide() else view:Show() end
end

-- ------------------------------------------------------------ start
ns.Module("alts", function()
    local db = ns.GetDB()
    db.chars = db.chars or {}
    -- the bags of this character, a few seconds after login (the game has not read them all before that)
    local ready, queued, changed = false, false, false
    local bankOpen = false
    local function Read()
        queued = false
        if not ready then return end
        changed = false
        ns.Safe("snapshot", ns.SaveBags)
        if bankOpen then ns.Safe("snapshot", ns.SaveBank) end
    end
    C_Timer.After(5, function() ready = true; Read() end)
    -- 0.7.1: then after each change, once for a burst of them
    local function Changed()
        changed = true
        if queued then return end
        queued = true
        C_Timer.After(2, Read)
    end
    for _, e in ipairs({ "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED", "PLAYERBANKBAGSLOTS_CHANGED" }) do ns.On(e, Changed) end
    ns.On("BANKFRAME_OPENED", function() bankOpen = true; Changed() end)
    ns.On("BANKFRAME_CLOSED", function() bankOpen = false end)
    ns.On("PLAYER_LOGOUT", function() if ready and changed then ns.Safe("snapshot", ns.SaveBags) end end)
    -- the names follow as the game learns them
    ns.On("GET_ITEM_INFO_RECEIVED", function() if view and view:IsShown() then Draw() end end)
end)
