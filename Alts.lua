-- Free Bags 0.5.1 - the other characters' items (read only).
-- Each character keeps a snapshot of its bags (taken when the bags window closes, and a few seconds after login) and
-- of its bank (taken when the bank closes), as item IDs and counts only, in the account's FreeBagsDB.chars.
-- The Alts window lists them, with a text filter (name or type) and a total per character. It never moves an item,
-- and nothing is deleted on its own.

local ADDON, ns = ...
local UI = LibStub("LibFreeUI-1.0")
local C = UI.C

local LINE, VISIBLE = 14, 28
local view, offset = nil, 0

-- ------------------------------------------------------------ snapshots
-- the item IDs and counts of some bags: items (itemID -> count), and the number of slots read
local function ReadSet(bags)
    local out, nslots = {}, 0
    for _, bag in ipairs(bags) do
        local n = C_Container.GetContainerNumSlots(bag) or 0
        nslots = nslots + n
        for slot = 1, n do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.itemID
            if id and not ns.IsSecret(id) and type(id) == "number" then
                local c = info.stackCount
                if ns.IsSecret(c) or type(c) ~= "number" then c = 1 end
                out[id] = (out[id] or 0) + c
            end
        end
    end
    return out, nslots
end

-- where = "bags" or "bank": only the part that was read is replaced (an unloaded bank keeps its last snapshot)
local function Save(where)
    local db, P = ns.GetDB(), ns.P()
    if not db or not P or P.altsSnapshot == false then return end
    local name, realm = ns.Str(UnitName("player")), ns.Str(GetRealmName())
    if not name or not realm or name == "" then return end
    local key = name .. "-" .. realm
    local list = where == "bank" and ns.BankList() or ns.BagList()
    local items, nslots = ReadSet(list)
    db.chars = db.chars or {}
    local rec = db.chars[key] or { name = name, realm = realm }
    local cls
    if UnitClass then _, cls = UnitClass("player") end
    rec.class = ns.Str(cls) or rec.class
    if nslots > 0 then
        rec[where] = items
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

-- the rows to show: one header per character, then its items (filtered by the name or type text)
local function Compose(window)
    local q = ns.ParseQuery(window.search:GetText() or "").text
    local db = ns.GetDB()
    local rows, keys = {}, {}
    for k in pairs((db and db.chars) or {}) do keys[#keys + 1] = k end
    table.sort(keys)
    if #keys == 0 then return { "No character recorded yet: close your bags once on each character." } end
    for _, k in ipairs(keys) do
        local rec = db.chars[k]
        local bagN, bankN, shown = 0, 0, {}
        for _, where in ipairs({ "bags", "bank" }) do
            for id, n in pairs(rec[where] or {}) do
                if where == "bags" then bagN = bagN + n else bankN = bankN + n end
                local name, kind = ItemName(id)
                if ns.Matches(q, name, kind) then
                    shown[#shown + 1] = { text = name or ("item " .. id), n = n, where = where }
                end
            end
        end
        if q == "" or #shown > 0 then
            table.sort(shown, function(a, b) return a.text < b.text end)
            local head = k
            local cc = rec.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[rec.class]
            if cc and cc.colorStr then head = "|c" .. cc.colorStr .. k .. "|r" end
            local seen = (rec.t and date) and ("  seen " .. date("%d/%m %H:%M", rec.t)) or ""
            rows[#rows + 1] = head .. "   bags " .. bagN .. " | bank " .. bankN .. " | total " .. (bagN + bankN) ..
                (q ~= "" and ("  | " .. #shown .. " matching") or "") .. seen
            for _, it in ipairs(shown) do
                rows[#rows + 1] = "    " .. it.n .. " x " .. it.text .. "  (" .. (it.where == "bank" and "bank" or "bags") .. ")"
            end
            rows[#rows + 1] = ""
        end
    end
    if #rows == 0 then rows[1] = "No item matches \"" .. q .. "\" on your characters." end
    return rows
end

local function Draw()
    if not view then return end
    local rows = Compose(view)
    offset = math.max(0, math.min(offset, #rows - VISIBLE))
    local part = {}
    for i = offset + 1, math.min(#rows, offset + VISIBLE) do part[#part + 1] = rows[i] end
    view.body:SetText(table.concat(part, "\n"))
    view.foot:SetText(#rows > VISIBLE and ("lines " .. (offset + 1) .. "-" .. math.min(#rows, offset + VISIBLE) ..
        " of " .. #rows .. " | mouse wheel to scroll") or "Read only. Items as of each character's last close.")
end

local function BuildView()
    local w = CreateFrame("Frame", "FreeBagsAltsFrame", UIParent)
    w:SetSize(640, 520); w:SetPoint("CENTER"); w:SetFrameStrata("DIALOG"); w:SetToplevel(true)
    w:SetMovable(true); w:EnableMouse(true); w:EnableMouseWheel(true); w:SetClampedToScreen(true)
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart", function(self) self:StartMoving() end)
    w:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    w:SetScript("OnMouseWheel", function(_, delta) offset = math.max(0, offset - delta * 3); Draw() end)
    tinsert(UISpecialFrames, "FreeBagsAltsFrame")
    local bg = w:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(unpack(C.bg))
    local top = w:CreateTexture(nil, "BORDER"); top:SetHeight(2); top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT")
    top:SetColorTexture(unpack(C.accent))
    local title = w:CreateFontString(nil, "OVERLAY"); UI.SetFont(title, 14); title:SetPoint("TOPLEFT", 10, -10)
    title:SetText("Characters"); title:SetTextColor(unpack(C.text))
    local close = CreateFrame("Button", nil, w); close:SetSize(22, 22); close:SetPoint("TOPRIGHT", -6, -6)
    local x = close:CreateFontString(nil, "OVERLAY"); UI.SetFont(x, 16); x:SetPoint("CENTER"); x:SetText("×"); x:SetTextColor(unpack(C.dim))
    close:SetScript("OnClick", function() w:Hide() end)
    local search = CreateFrame("EditBox", nil, w); search:SetSize(260, 22); search:SetPoint("TOPLEFT", 10, -40)
    search:SetAutoFocus(false); search:SetTextInsets(6, 6, 0, 0); UI.SetFont(search, 12); search:SetTextColor(unpack(C.text))
    local sbg = search:CreateTexture(nil, "BACKGROUND"); sbg:SetAllPoints(); sbg:SetColorTexture(unpack(C.control))
    local ph = search:CreateFontString(nil, "OVERLAY"); UI.SetFont(ph, 12); ph:SetPoint("LEFT", 6, 0); ph:SetTextColor(unpack(C.muted))
    ph:SetText("Filter by name or type")
    search:SetScript("OnTextChanged", function(self, user)
        ph:SetShown(self:GetText() == "")
        if user then offset = 0; Draw() end
    end)
    search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    w.search = search
    w.body = w:CreateFontString(nil, "OVERLAY"); UI.SetFont(w.body, 12)
    w.body:SetPoint("TOPLEFT", 12, -72); w.body:SetWidth(616); w.body:SetJustifyH("LEFT"); w.body:SetJustifyV("TOP")
    w.body:SetHeight(VISIBLE * LINE); w.body:SetSpacing(0)
    w.body:SetTextColor(unpack(C.text))
    w.foot = w:CreateFontString(nil, "OVERLAY"); UI.SetFont(w.foot, 11); w.foot:SetPoint("BOTTOMLEFT", 12, 12)
    w.foot:SetTextColor(unpack(C.muted))
    w:SetScript("OnShow", function() offset = 0; Draw() end)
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
    -- the list follows the item names as the game learns them
    ns.On("GET_ITEM_INFO_RECEIVED", function() if view and view:IsShown() then Draw() end end)
end)
