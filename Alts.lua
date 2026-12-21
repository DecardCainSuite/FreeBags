-- Free Bags 0.6.0 - the other characters' bags and bank, as a read-only grid like the bags window.
-- Each character keeps a snapshot, taken when its bags window closes (and a few seconds after login) and when its
-- bank closes: for every bag and every bank container, its slot count and the items in it (bag, slot, item ID,
-- count, quality, icon, hyperlink). The snapshot lives in the account's FreeBagsDB.chars, one record per character:
--   { name, realm, class, t (time), v = 2, slots = { bags = { {id, n, items = { [slot] = {b,s,id,n,q,t,l} }} }, bank = {...} } }
-- The Alts window picks a character (a list), filters by name or type, and never moves an item.
-- Records written by 0.5.x (item counts only) are ignored until that character closes its bags or bank once.

local ADDON, ns = ...
local UI = LibStub("LibFreeUI-1.0")
local C = UI.C

local COLS, SIZE, GAP = 12, 36, 4
local PITCH = SIZE + GAP
local ROWS_VISIBLE = 11
local WIDTH = COLS * PITCH - GAP + 24
local view, current, rowOffset = nil, nil, 0
local cells = {}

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

-- where = "bags" or "bank": only the part that was read is replaced (an unloaded bank keeps its last snapshot)
local function Save(where)
    local db, P = ns.GetDB(), ns.P()
    if not db or not P or P.altsSnapshot == false then return end
    local name, realm = ns.Str(UnitName("player")), ns.Str(GetRealmName())
    if not name or not realm or name == "" then return end
    local key = name .. "-" .. realm
    local list = where == "bank" and ns.BankList() or ns.BagList()
    local packed = Pack(list)
    db.chars = db.chars or {}
    local rec = db.chars[key] or { name = name, realm = realm }
    local cls
    if UnitClass then _, cls = UnitClass("player") end
    rec.class = ns.Str(cls) or rec.class
    rec.v = 2
    rec.bags, rec.bank = nil, nil            -- 0.5.x format, replaced by the slots below
    if #packed > 0 then
        rec.slots = rec.slots or {}
        rec.slots[where] = packed
        rec.t = time and time() or rec.t
    end
    db.chars[key] = rec
end
function ns.SaveBags() Save("bags") end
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

-- the grid of the current character: a list of cells, bags first, then the bank on a new row
-- a cell is { item = {...} or nil (empty slot), section = "bags" | "bank", newRow = true on the first cell of a section }
local function BuildGrid(rec, q)
    local cells_, count = {}, 0
    local totals = { bags = 0, bank = 0 }
    for _, where in ipairs({ "bags", "bank" }) do
        local first = true
        for _, c in ipairs((rec.slots and rec.slots[where]) or {}) do
            for slot = 1, c.n do
                local it = c.items[slot]
                if it then totals[where] = totals[where] + it.n end
                local show = true
                if it and q ~= "" then
                    local name, kind = ItemName(it.id)
                    show = ns.Matches(q, name, kind)
                end
                count = count + 1
                cells_[#cells_ + 1] = { item = it, section = where, newRow = (first and where == "bank") or false, dim = it and not show }
                first = false
            end
        end
    end
    return cells_, totals
end

local function Stamp(rec)
    if not (rec.t and date) then return "" end
    return "  ·  as of " .. date("%d/%m %H:%M", rec.t)
end

local function MakeCell(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(SIZE, SIZE)
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetColorTexture(0.07, 0.074, 0.085, 0.9)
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
        GameTooltip:AddLine("Read only, as of this character's last close.", 0.5, 0.52, 0.56, true)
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

local function Draw()
    if not view then return end
    local keys = Records()
    local db = ns.GetDB()
    local chars = (db and db.chars) or {}
    if #keys == 0 then
        view.head:SetText("No character recorded yet.")
        view.stamp:SetText("Close your bags and your bank once on each character: they are then listed here.")
        for _, c in ipairs(cells) do c:Hide() end
        view.foot:SetText("")
        return
    end
    if not current or not chars[current] or not (chars[current].v == 2 and chars[current].slots) then current = keys[1] end
    local rec = chars[current]
    view.pick:SetPick(rec.name .. " - " .. rec.realm .. "  ▾")
    local q = ns.ParseQuery(view.search:GetText() or "").text
    local list, totals = BuildGrid(rec, q)
    -- rows, the bank starting on a new one
    local pos, row, col = {}, 0, 0
    for i, cell in ipairs(list) do
        if (cell.newRow and col > 0) then row = row + 1; col = 0 end
        pos[i] = { row = row, col = col }
        col = col + 1
        if col >= COLS then row = row + 1; col = 0 end
    end
    local totalRows = (col > 0 and row + 1) or row
    rowOffset = math.max(0, math.min(rowOffset, totalRows - ROWS_VISIBLE))
    local shown = 0
    for i, cell in ipairs(list) do
        local p = pos[i]
        local r = p.row - rowOffset
        local btn = cells[i]
        if not btn then btn = MakeCell(view.grid); cells[i] = btn end
        if r >= 0 and r < ROWS_VISIBLE then
            btn:ClearAllPoints()
            btn:SetPoint("TOPLEFT", view.grid, "TOPLEFT", p.col * PITCH, -r * PITCH)
            btn:Show()
            shown = shown + 1
            local it = cell.item
            btn.item = it
            if it then
                btn.icon:SetTexture(it.t or "Interface\\Icons\\INV_Misc_QuestionMark")
                btn.icon:SetDesaturated(false)
                btn.count:SetText(it.n and it.n > 1 and it.n or "")
                local qc = it.q and ITEM_QUALITY_COLORS and it.q >= 2 and ITEM_QUALITY_COLORS[it.q]
                SetEdges(btn, qc and { qc.r, qc.g, qc.b } or nil)
            else
                btn.icon:SetTexture(nil)
                btn.count:SetText("")
                SetEdges(btn, nil)
            end
            btn:SetAlpha(cell.dim and 0.2 or 1)
        else
            btn:Hide()
        end
    end
    for i = #list + 1, #cells do cells[i]:Hide() end
    local bags, bank = totals.bags, totals.bank
    view.head:SetText(rec.name .. "   bags " .. bags .. " · bank " .. bank .. " items" .. (q ~= "" and ("   ·   filter \"" .. q .. "\"") or ""))
    view.stamp:SetText((Stamp(rec):gsub("^  ·  ", "")))
    view.foot:SetText(totalRows > ROWS_VISIBLE and ("rows " .. (rowOffset + 1) .. "-" .. math.min(totalRows, rowOffset + ROWS_VISIBLE) ..
        " of " .. totalRows .. "  ·  mouse wheel to scroll  ·  read only") or "Read only. Items as of this character's last close.")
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
        r.text:SetText((cc and ("|c" .. cc) or "") .. rec.name .. " - " .. rec.realm .. (cc and "|r" or ""))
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
    pick:SetScript("OnEnter", function() pbg:SetColorTexture(unpack(C.hover)) end)
    pick:SetScript("OnLeave", function() pbg:SetColorTexture(unpack(C.control)) end)
    pick:SetScript("OnClick", function()
        if view.list:IsShown() then view.list:Hide() else FillList(); view.list:Show() end
    end)
    w.pick = pick
    function pick:SetPick(t) self.text:SetText(t) end
    w.list = BuildList(w)

    local search = CreateFrame("EditBox", nil, w); search:SetSize(240, 22); search:SetPoint("TOPRIGHT", -10, -38)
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

    w.head = w:CreateFontString(nil, "OVERLAY"); UI.SetFont(w.head, 12); w.head:SetPoint("TOPLEFT", 12, -68)
    w.head:SetTextColor(unpack(C.text))
    w.stamp = w:CreateFontString(nil, "OVERLAY"); UI.SetFont(w.stamp, 11); w.stamp:SetPoint("TOPLEFT", 12, -84)
    w.stamp:SetTextColor(unpack(C.muted))

    w.grid = CreateFrame("Frame", nil, w); w.grid:SetPoint("TOPLEFT", 12, -106)
    w.grid:SetSize(COLS * PITCH - GAP, ROWS_VISIBLE * PITCH - GAP)

    w.foot = w:CreateFontString(nil, "OVERLAY"); UI.SetFont(w.foot, 11); w.foot:SetPoint("BOTTOMLEFT", 12, 12)
    w.foot:SetTextColor(unpack(C.muted))
    w:SetHeight(106 + ROWS_VISIBLE * PITCH + 40)
    w:SetScript("OnShow", function() rowOffset = 0; Draw() end)
    w:Hide()
    return w
end

function ns.ToggleAlts()
    if not view then view = BuildView() end
    if view:IsShown() then view:Hide() else view:Show() end
end

-- ------------------------------------------------------------ start
ns.Module("alts", function()
    -- the bags of this character, a few seconds after login (the game has not read them all before that)
    C_Timer.After(5, function() ns.Safe("snapshot", ns.SaveBags) end)
    -- the names follow as the game learns them
    ns.On("GET_ITEM_INFO_RECEIVED", function() if view and view:IsShown() then Draw() end end)
end)
