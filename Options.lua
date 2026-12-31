-- Free Bags - options window (LibFreeUI): /fbags options, or inside Free Hub.
-- 0.3: tabs Window / Slots / Bank & vendor / Profiles. The live preview is your own bag window: it opens beside the
-- options (setting "Open the bags with these options") and every change is drawn on it at once.

local ADDON, ns = ...
local UI = LibStub("LibFreeUI-1.0")
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

local kit = UI:New({ name = "FreeBagsOptions", title = "Free Bags", sub = "Bags", addon = ADDON,
                     icon = MEDIA .. "icon", circle = MEDIA .. "circle", shadow = MEDIA .. "shadow", w = 780, h = 620,
                     nav = {
                         { "Window", { { "window", "Window" }, { "header", "Header and preview" } } },
                         { "Slots", { { "slots", "Slots" }, { "items", "Items" }, { "search", "Grey items and search" } } },
                         { "Places", { { "bank", "Bank" }, { "vendor", "Vendor" } } },
                         { false, { { "profiles", "Profiles" } } },
                     } })
-- kit.o.tabs = { { "window", "Window" }, { "slots", "Slots" }, { "bank", "Bank & vendor" }, { "profiles", "Profiles" } }   -- 0.3: tabs; 0.4: side list

local function P() return ns.P() end
local function Get(k) return function() return P()[k] end end
local function Set(k) return function(v) P()[k] = v; ns.Changed(); kit:Refresh() end end
local function SetInt(k) return function(v) P()[k] = math.floor(v + 0.5); ns.Changed() end end
local function SetNum(k) return function(v) P()[k] = v; ns.Changed() end end

local function Build()
    local pages = kit:Build()

    -- live preview: your own bags, open beside the options
    kit.frame:HookScript("OnShow", function() if P().previewWithOptions then ns.ShowBags() end end)
    local open = kit:Button(kit.footer, "Open the bags", 140, true, function()
        ns.ShowBags()
        if FreeHub and FreeHub.BringToFront then FreeHub:BringToFront(FreeBagsFrame) end      -- not behind the options
    end)
    open:SetPoint("RIGHT", kit.footer, "RIGHT", -18, 0)

    -- ---------------------------------------------------------------- Window
    local c = kit:Column(pages.window)
    c:Section("Window")
    c:Switch("Use Free Bags for the bag key", Get("enabled"), function(v) P().enabled = v; kit:Refresh(); ns.Print("takes effect after a /reload.") end)
    c:Slider("Columns", Get("columns"), SetInt("columns"), { lo = 6, hi = 24, step = 1, min = 4, max = 40 })
    c:Slider("Scale", Get("scale"), SetNum("scale"), { lo = 0.6, hi = 1.6, step = 0.05, min = 0.4, max = 2 })
    c:Slider("Background opacity", Get("bgAlpha"), SetNum("bgAlpha"), { lo = 0.3, hi = 1, step = 0.05, min = 0, max = 1 })
    c:Slider("Padding", Get("padding"), SetInt("padding"), { lo = 4, hi = 24, step = 1, min = 0, max = 40 })
    c:Section("Place")
    c:Switch("Lock the position", Get("locked"), Set("locked"))
    c:Dropdown("Grows from", function()
        return { { key = "BOTTOMRIGHT", label = "Bottom right corner" }, { key = "BOTTOMLEFT", label = "Bottom left corner" },
                 { key = "TOPRIGHT", label = "Top right corner" }, { key = "TOPLEFT", label = "Top left corner" } }
    end, Get("anchor"), function(v) P().anchor = v; ns.ReAnchor(); ns.Changed(); kit:Refresh() end)
    c:Hint("That corner stays where it is when the window gets bigger (more items, more columns). Drag the window by its title.")

    c = kit:Column(pages.header)
    c:Section("Header and footer")
    c:Switch("Title", Get("showTitle"), Set("showTitle"))
    c:Switch("Sort button", Get("showSort"), Set("showSort"))
    c:Switch("Sell grey items button", Get("showJunk"), Set("showJunk"))
    c:Switch("Free slots", Get("showFree"), Set("showFree"))
    c:Switch("Money", Get("showMoney"), Set("showMoney"))
    c:Section("Preview")
    c:Switch("Open the bags with these options", Get("previewWithOptions"), Set("previewWithOptions"))
    c:Hint("Your own bag window is the preview: every change shows on it at once.", true)

    -- ---------------------------------------------------------------- Slots
    c = kit:Column(pages.slots)
    c:Section("Slots")
    c:Slider("Slot size", Get("slotSize"), SetInt("slotSize"), { lo = 24, hi = 48, step = 1, min = 16, max = 64 })
    c:Slider("Spacing", Get("spacing"), SetInt("spacing"), { lo = 0, hi = 10, step = 1, min = 0, max = 20 })
    c:Switch("Each bag on new rows", Get("splitBags"), Set("splitBags"))
    c:Switch("Last bag first", Get("reverse"), Set("reverse"))
    c:Section("Groups")
    c:Switch("Bag slots under the title", Get("showBagBar"), Set("showBagBar"))
    c:Switch("Reagent bag apart", Get("splitReagent"), Set("splitReagent"))
    c:Switch("Keyring", Get("showKeyring"), Set("showKeyring"))
    c:Switch("Categories", Get("categories"), Set("categories"))
    c:Switch("New items in their own group", Get("newFirst"), Set("newFirst"))
    c:Hint("The same three switches are the bag, flask and key buttons at the top of the bags.", true)
    c:Section("Empty slots")
    c:Switch("Hide empty slots (keep one)", Get("hideEmpty"), Set("hideEmpty"))
    c:Slider("Empty slot shade", Get("emptyAlpha"), SetNum("emptyAlpha"), { lo = 0, hi = 0.3, step = 0.01, min = 0, max = 1 })
    c:Section("Stack count")
    c:Font("Font", Get("font"), Set("font"))
    c:Slider("Stack count size", Get("countSize"), SetInt("countSize"), { lo = 8, hi = 18, step = 1, min = 6, max = 30 })

    c = kit:Column(pages.items)
    c:Section("Quality")
    c:Switch("Quality borders", Get("qualityBorders"), Set("qualityBorders"))
    c:Choice("From", { { 1, "White+" }, { 2, "Green+" }, { 3, "Blue+" }, { 4, "Purple+" } }, Get("borderQuality"), Set("borderQuality"))
    c:Switch("Glow on new items", Get("newGlow"), Set("newGlow"))
    c:Section("Item level")
    c:Switch("Item level on weapons and armour", Get("itemLevel"), Set("itemLevel"))
    c:Dropdown("Place", function()
        return { { key = "TOPLEFT", label = "Top left" }, { key = "TOPRIGHT", label = "Top right" },
                 { key = "BOTTOMLEFT", label = "Bottom left" }, { key = "CENTER", label = "Centre" } }
    end, Get("levelPos"), Set("levelPos"))
    c:Slider("Size", Get("levelSize"), SetInt("levelSize"), { lo = 8, hi = 16, step = 1, min = 6, max = 30 })

    c = kit:Column(pages.search)
    c:Section("Grey items")
    c:Switch("Grey items dimmed", Get("junkDim"), Set("junkDim"))
    c:Slider("Grey items opacity", Get("junkAlpha"), SetNum("junkAlpha"), { lo = 0.2, hi = 1, step = 0.05, min = 0, max = 1 })
    c:Section("Search")
    c:Slider("Other items' opacity", Get("searchAlpha"), SetNum("searchAlpha"), { lo = 0, hi = 0.8, step = 0.05, min = 0, max = 1 })
    c:Hint("Type a name or a type, and/or an item level: ilvl>=600, ilvl<500, ilvl=580, ilvl:580-600. At the bank, Deposit and Take move what the search finds.", true)

    -- ---------------------------------------------------------------- Bank & vendor
    c = kit:Column(pages.bank)
    c:Section("Bank")
    c:Switch("Free Bags window for the bank", Get("bank"), Set("bank"))
    c:Slider("Bank columns", Get("bankColumns"), SetInt("bankColumns"), { lo = 8, hi = 28, step = 1, min = 4, max = 40 })
    c:Switch("Categories in the bank", Get("bankCategories"), Set("bankCategories"))
    c:Switch("Keep this character's items for the Alts window", Get("altsSnapshot"), Set("altsSnapshot"))
    c:Hint("At a banker, the bank opens in a Free Bags window (with search and sort) next to your bags; closing it closes the bank. Turn it off to keep the game's bank window.", true)

    c = kit:Column(pages.vendor)
    c:Section("Vendor")
    c:Switch("Sell grey items at vendors", Get("sellJunk"), Set("sellJunk"))
    c:Hint("When a vendor opens, every grey item with a value is sold and the total is written in the chat. The coin button at the top of the bags does the same by hand. They can be bought back from the vendor's Buyback tab (the last 12).", true)

    kit:ProfilesPage(pages.profiles, { mgr = function() return ns.profiles end, title = "Free Bags", switched = function() ns.Changed() end })
end

local function DoBuild() if not kit.frame then Build() end end
kit:RegisterHub("FreeBags", DoBuild, function(show) if ns.ApplyMinimapVisibility then ns.ApplyMinimapVisibility(show) end end)
function ns.Toggle()
    if not ns.GetDB() then return end
    kit:Toggle("FreeBags", DoBuild)
    kit:Refresh()
end
