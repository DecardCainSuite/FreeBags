-- Free Bags - options window (LibFreeUI): /fbags options, or inside Free Hub.
-- 0.3: tabs Window / Slots / Bank & vendor / Profiles. The live preview is your own bag window: it opens beside the
-- options (setting "Open the bags with these options") and every change is drawn on it at once.

local ADDON, ns = ...
local UI = LibStub("LibFreeUI-1.0")
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

local kit = UI:New({ name = "FreeBagsOptions", title = "Free Bags", sub = "Bags", addon = ADDON,
                     icon = MEDIA .. "icon", circle = MEDIA .. "circle", shadow = MEDIA .. "shadow", w = 900, h = 620 })
kit.o.tabs = { { "window", "Window" }, { "slots", "Slots" }, { "bank", "Bank & vendor" }, { "profiles", "Profiles" } }

local function P() return ns.P() end
local function Get(k) return function() return P()[k] end end
local function Set(k) return function(v) P()[k] = v; ns.Changed(); kit:Refresh() end end
local function SetInt(k) return function(v) P()[k] = math.floor(v + 0.5); ns.Changed() end end
local function SetNum(k) return function(v) P()[k] = v; ns.Changed() end end

local function Build()
    local pages = kit:Build()
    local LX, RX, COLW = kit.LX, kit.RX, kit.COLW
    local Y = function(i) return kit:Y(i) end

    -- live preview: your own bags, open beside the options
    kit.frame:HookScript("OnShow", function() if P().previewWithOptions then ns.ShowBags() end end)
    local open = kit:Button(kit.footer, "Open the bags", 140, true, function() ns.ShowBags() end)
    open:SetPoint("RIGHT", kit.footer, "RIGHT", -18, 0)

    -- ---------------------------------------------------------------- Window
    local p = pages.window
    kit:Caption(p, "Window", LX, 0)
    kit:SwitchRow(p, "Use Free Bags for the bag key", LX, Y(1), COLW, Get("enabled"), function(v) P().enabled = v; kit:Refresh(); ns.Print("takes effect after a /reload.") end)
    kit:SliderRow(p, "Columns", LX, Y(2), COLW, Get("columns"), SetInt("columns"), { lo = 6, hi = 24, step = 1, min = 4, max = 40 })
    kit:SliderRow(p, "Scale", LX, Y(3), COLW, Get("scale"), SetNum("scale"), { lo = 0.6, hi = 1.6, step = 0.05, min = 0.4, max = 2 })
    kit:SliderRow(p, "Background opacity", LX, Y(4), COLW, Get("bgAlpha"), SetNum("bgAlpha"), { lo = 0.3, hi = 1, step = 0.05, min = 0, max = 1 })
    kit:SliderRow(p, "Padding", LX, Y(5), COLW, Get("padding"), SetInt("padding"), { lo = 4, hi = 24, step = 1, min = 0, max = 40 })
    kit:SwitchRow(p, "Lock the position", LX, Y(6), COLW, Get("locked"), Set("locked"))
    kit:Dropdown(p, "Grows from", LX, Y(7), COLW, function()
        return { { key = "BOTTOMRIGHT", label = "Bottom right corner" }, { key = "BOTTOMLEFT", label = "Bottom left corner" },
                 { key = "TOPRIGHT", label = "Top right corner" }, { key = "TOPLEFT", label = "Top left corner" } }
    end, Get("anchor"), function(v) P().anchor = v; ns.ReAnchor(); ns.Changed(); kit:Refresh() end)
    kit:Hint(p, "That corner stays where it is when the window gets bigger (more items, more columns). Drag the window by its title.", LX, Y(8) + 4, COLW)
    kit:Caption(p, "Header and footer", RX, 0)
    kit:SwitchRow(p, "Title", RX, Y(1), COLW, Get("showTitle"), Set("showTitle"))
    kit:SwitchRow(p, "Sort button", RX, Y(2), COLW, Get("showSort"), Set("showSort"))
    kit:SwitchRow(p, "Free slots", RX, Y(3), COLW, Get("showFree"), Set("showFree"))
    kit:SwitchRow(p, "Money", RX, Y(4), COLW, Get("showMoney"), Set("showMoney"))
    kit:Caption(p, "Preview", RX, Y(5) - 6)
    kit:SwitchRow(p, "Open the bags with these options", RX, Y(6), COLW, Get("previewWithOptions"), Set("previewWithOptions"))
    kit:Hint(p, "Your own bag window is the preview: every change shows on it at once.", RX, Y(7) + 4, COLW)

    -- ---------------------------------------------------------------- Slots
    p = pages.slots
    kit:Caption(p, "Slots", LX, 0)
    kit:SliderRow(p, "Slot size", LX, Y(1), COLW, Get("slotSize"), SetInt("slotSize"), { lo = 24, hi = 48, step = 1, min = 16, max = 64 })
    kit:SliderRow(p, "Spacing", LX, Y(2), COLW, Get("spacing"), SetInt("spacing"), { lo = 0, hi = 10, step = 1, min = 0, max = 20 })
    kit:SwitchRow(p, "Each bag on new rows", LX, Y(3), COLW, Get("splitBags"), Set("splitBags"))
    kit:SwitchRow(p, "Last bag first", LX, Y(4), COLW, Get("reverse"), Set("reverse"))
    kit:SwitchRow(p, "Hide empty slots (keep one)", LX, Y(5), COLW, Get("hideEmpty"), Set("hideEmpty"))
    kit:SliderRow(p, "Empty slot shade", LX, Y(6), COLW, Get("emptyAlpha"), SetNum("emptyAlpha"), { lo = 0, hi = 0.3, step = 0.01, min = 0, max = 1 })
    kit:FontDropdown(p, "Font", LX, Y(7), COLW, Get("font"), Set("font"))
    kit:SliderRow(p, "Stack count size", LX, Y(8), COLW, Get("countSize"), SetInt("countSize"), { lo = 8, hi = 18, step = 1, min = 6, max = 30 })
    kit:Caption(p, "Items", RX, 0)
    kit:SwitchRow(p, "Quality borders", RX, Y(1), COLW, Get("qualityBorders"), Set("qualityBorders"))
    kit:Segmented(p, { { 1, "White+" }, { 2, "Green+" }, { 3, "Blue+" }, { 4, "Purple+" } }, RX, Y(2), COLW, Get("borderQuality"), Set("borderQuality"))
    kit:SwitchRow(p, "Item level on equipment", RX, Y(3), COLW, Get("itemLevel"), Set("itemLevel"))
    kit:Dropdown(p, "Item level place", RX, Y(4), COLW, function()
        return { { key = "TOPLEFT", label = "Top left" }, { key = "TOPRIGHT", label = "Top right" },
                 { key = "BOTTOMLEFT", label = "Bottom left" }, { key = "CENTER", label = "Centre" } }
    end, Get("levelPos"), Set("levelPos"))
    kit:SliderRow(p, "Item level size", RX, Y(5), COLW, Get("levelSize"), SetInt("levelSize"), { lo = 8, hi = 16, step = 1, min = 6, max = 30 })
    kit:SwitchRow(p, "Glow on new items", RX, Y(6), COLW, Get("newGlow"), Set("newGlow"))
    kit:SwitchRow(p, "Grey items dimmed", RX, Y(7), COLW, Get("junkDim"), Set("junkDim"))
    kit:SliderRow(p, "Grey items opacity", RX, Y(8), COLW, Get("junkAlpha"), SetNum("junkAlpha"), { lo = 0.2, hi = 1, step = 0.05, min = 0, max = 1 })
    kit:SliderRow(p, "Search: others' opacity", RX, Y(9), COLW, Get("searchAlpha"), SetNum("searchAlpha"), { lo = 0, hi = 0.8, step = 0.05, min = 0, max = 1 })

    -- ---------------------------------------------------------------- Bank & vendor
    p = pages.bank
    kit:Caption(p, "Bank", LX, 0)
    kit:SwitchRow(p, "Free Bags window for the bank", LX, Y(1), COLW, Get("bank"), Set("bank"))
    kit:SliderRow(p, "Bank columns", LX, Y(2), COLW, Get("bankColumns"), SetInt("bankColumns"), { lo = 8, hi = 28, step = 1, min = 4, max = 40 })
    kit:Hint(p, "At a banker, the bank opens in a Free Bags window (with search and sort) next to your bags; closing it closes the bank. Turn it off to keep the game's bank window.", LX, Y(3) + 4, COLW)
    kit:Caption(p, "Vendor", RX, 0)
    kit:SwitchRow(p, "Sell grey items at vendors", RX, Y(1), COLW, Get("sellJunk"), Set("sellJunk"))
    kit:Hint(p, "When a vendor opens, every grey item with a value is sold and the total is written in the chat. They can be bought back from the vendor's Buyback tab (the last 12).", RX, Y(2) + 4, COLW)

    -- ---------------------------------------------------------------- Profiles
    local pp = pages.profiles
    local PM = function() return ns.profiles end
    local function items(except)
        local out, m = {}, PM()
        if not m then return out end
        for _, name in ipairs(m:List()) do if not (except and name == m:Current()) then out[#out + 1] = { key = name, label = name } end end
        return out
    end
    kit:Caption(pp, "Profile", LX, 0)
    kit:Dropdown(pp, "This character", LX, Y(1), COLW, function() return items(false) end,
        function() return PM() and PM():Current() end, function(v) if PM() then PM():Set(v); ns.Changed(); kit:Refresh() end end)
    kit:Dropdown(pp, "Copy settings", LX, Y(2), COLW, function() return items(true) end,
        function() return "from another profile..." end, function(v) if PM() then PM():CopyFrom(v); ns.Changed(); kit:Refresh() end end)
end

local function DoBuild() if not kit.frame then Build() end end
kit:RegisterHub("FreeBags", DoBuild, function(show) if ns.ApplyMinimapVisibility then ns.ApplyMinimapVisibility(show) end end)
function ns.Toggle()
    if not ns.GetDB() then return end
    kit:Toggle("FreeBags", DoBuild)
    kit:Refresh()
end
