-- Free Bags - options window (LibFreeUI): /fbags options, or inside Free Hub.

local ADDON, ns = ...
local UI = LibStub("LibFreeUI-1.0")
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

local kit = UI:New({ name = "FreeBagsOptions", title = "Free Bags", sub = "Bags", addon = ADDON,
                     icon = MEDIA .. "icon", circle = MEDIA .. "circle", shadow = MEDIA .. "shadow", w = 860, h = 520 })
kit.o.tabs = { { "main", "Bags" }, { "profiles", "Profiles" } }

local function P() return ns.P() end
local function Get(k) return function() return P()[k] end end
local function Set(k) return function(v) P()[k] = v; ns.Changed(); kit:Refresh() end end

local function Build()
    local pages = kit:Build()
    local LX, RX, COLW = kit.LX, kit.RX, kit.COLW
    local p = pages.main
    kit:Caption(p, "Window", LX, 0)
    kit:SwitchRow(p, "Use Free Bags for the bag key", LX, kit:Y(1), COLW, Get("enabled"), function(v) P().enabled = v; kit:Refresh(); ns.Print("takes effect after a /reload.") end)
    kit:SliderRow(p, "Columns", LX, kit:Y(2), COLW, Get("columns"), function(v) P().columns = math.floor(v); ns.Changed() end, { lo = 6, hi = 24, step = 1, min = 4, max = 40 })
    kit:SliderRow(p, "Slot size", LX, kit:Y(3), COLW, Get("slotSize"), function(v) P().slotSize = math.floor(v); ns.Changed() end, { lo = 24, hi = 48, step = 1, min = 16, max = 64 })
    kit:SliderRow(p, "Spacing", LX, kit:Y(4), COLW, Get("spacing"), function(v) P().spacing = math.floor(v); ns.Changed() end, { lo = 0, hi = 10, step = 1, min = 0, max = 20 })
    kit:SliderRow(p, "Scale", LX, kit:Y(5), COLW, Get("scale"), function(v) P().scale = v; ns.Changed() end, { lo = 0.6, hi = 1.6, step = 0.05, min = 0.4, max = 2 })
    kit:Caption(p, "Items", RX, 0)
    kit:SwitchRow(p, "Quality borders (green and better)", RX, kit:Y(1), COLW, Get("qualityBorders"), Set("qualityBorders"))
    kit:SwitchRow(p, "Item level on equipment", RX, kit:Y(2), COLW, Get("itemLevel"), Set("itemLevel"))
    kit:SwitchRow(p, "Grey items dimmed", RX, kit:Y(3), COLW, Get("junkDim"), Set("junkDim"))
    kit:SwitchRow(p, "Glow on new items", RX, kit:Y(4), COLW, Get("newGlow"), Set("newGlow"))
    kit:Hint(p, "Drag the window by its title. The search box matches item names and types (\"cloth\", \"potion\"). New items glow until you hover them. Forever's keyring keeps the game's own window.", RX, kit:Y(5) + 4, COLW)

    local pp = pages.profiles
    local PM = function() return ns.profiles end
    local function items(except)
        local out, m = {}, PM()
        if not m then return out end
        for _, name in ipairs(m:List()) do if not (except and name == m:Current()) then out[#out + 1] = { key = name, label = name } end end
        return out
    end
    kit:Caption(pp, "Profile", LX, 0)
    kit:Dropdown(pp, "This character", LX, kit:Y(1), COLW, function() return items(false) end,
        function() return PM() and PM():Current() end, function(v) if PM() then PM():Set(v); ns.Changed(); kit:Refresh() end end)
    kit:Dropdown(pp, "Copy settings", LX, kit:Y(2), COLW, function() return items(true) end,
        function() return "from another profile..." end, function(v) if PM() then PM():CopyFrom(v); ns.Changed(); kit:Refresh() end end)
end

local function DoBuild() if not kit.frame then Build() end end
kit:RegisterHub("FreeBags", DoBuild, function(show) if ns.ApplyMinimapVisibility then ns.ApplyMinimapVisibility(show) end end)
function ns.Toggle()
    if not ns.GetDB() then return end
    kit:Toggle("FreeBags", DoBuild)
    kit:Refresh()
end
