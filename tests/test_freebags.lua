local ns = NS
local pass, fail = 0, 0
local function eq(n, g, w) if g == w then pass = pass + 1 else fail = fail + 1; io.write("FAIL " .. n .. "\n   got:  " .. tostring(g) .. "\n   want: " .. tostring(w) .. "\n") end end
BAGS = { [0] = { { iconFileID = 1, stackCount = 3, quality = 1, hyperlink = "item:2589" }, nil, { iconFileID = 2, stackCount = 1, quality = 0, hyperlink = "item:1" } } }
C_Container = {
    GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end,
    GetContainerItemInfo = function(b, s) return BAGS[b] and BAGS[b][s] end,
}
C_Item = { GetItemInfo = function(l) if l == "item:2589" then return "Linen Cloth", l, 1, 1, 1, "Trade Goods", "", 1, "" end if l == "item:1" then return "Broken Fang", l, 0, 1, 1, "Junk", "", 1, "" end end,
           GetDetailedItemLevelInfo = function() return 10 end }
Enum = { BagIndex = { Keyring = -2 } }
FIRE("ADDON_LOADED", "FreeBags"); FIRE("PLAYER_LOGIN")
eq("no init error", #(FreeBagsDB.errors or {}), 0)
for _, e in ipairs(FreeBagsDB.errors or {}) do io.write("  init error: " .. e.where .. ": " .. e.msg .. "\n") end
eq("match name", ns.Matches("cloth", "Linen Cloth", "Trade Goods"), true)
eq("match type", ns.Matches("trade", "Linen Cloth", "Trade Goods"), true)
eq("no match", ns.Matches("potion", "Linen Cloth", "Trade Goods"), false)
eq("empty matches", ns.Matches("", nil, nil), true)
-- 0.5.1: item level operators
eq("ilvl >= in", ns.Matches("ilvl>=600", "Helm", "Armor", 600), true)
eq("ilvl >= out", ns.Matches("ilvl>=600", "Helm", "Armor", 599), false)
eq("ilvl < out", ns.Matches("ilvl<500", "Helm", "Armor", 500), false)
eq("ilvl < in", ns.Matches("ilvl<500", "Helm", "Armor", 499), true)
eq("ilvl range in", ns.Matches("ilvl:580-600", "Helm", "Armor", 580), true)
eq("ilvl range out", ns.Matches("ilvl:580-600", "Helm", "Armor", 601), false)
eq("ilvl range reversed", ns.Matches("ilvl:600-580", "Helm", "Armor", 590), true)
eq("ilvl exact", ns.Matches("ilvl=580", "Helm", "Armor", 580), true)
eq("ilvl unknown never matches", ns.Matches("ilvl>=1", "Helm", "Armor", nil), false)
eq("ilvl with name", ns.Matches("cloth ilvl>=5", "Linen Cloth", "Trade Goods", 10), true)
eq("ilvl with name no", ns.Matches("potion ilvl>=5", "Linen Cloth", "Trade Goods", 10), false)
eq("ilvl text left", ns.ParseQuery("cloth ilvl>=600").text, "cloth")
eq("ilvl two bounds", ns.ParseQuery("ilvl>=500 ilvl<=600").lo, 500)
eq("ilvl two bounds hi", ns.ParseQuery("ilvl>=500 ilvl<=600").hi, 600)
eq("no ilvl operator", ns.ParseQuery("cloth").ilvl, false)
-- 0.5.1: a snapshot of this character is kept in the account data
ns.SaveBags()
eq("snapshot kept", ns.GetDB().chars["Decard-CAMWOW EU4 Realm 2 PvP"].class, "MAGE")
local x, y = ns.SlotXY(14, 12, 36, 4)
eq("slot xy", x .. "," .. y, "40,-40")
eq("hooks installed", #HOOKED >= 5, true)
NOW = 5000
ns.ToggleBags()
eq("window opens", FreeBagsFrame._shown, true)
ns.ToggleBags()
eq("second toggle same frame ignored", FreeBagsFrame._shown, true)
NOW = 5001
ns.ToggleBags()
eq("toggle closes", FreeBagsFrame._shown, false)
ns.LayoutBags()
eq("free text", FreeBagsFrame.free._text, "14 / 16 free")
eq("no runtime error", #(FreeBagsDB.errors or {}), 0)
for _, e in ipairs(FreeBagsDB.errors or {}) do io.write("  error: " .. e.where .. ": " .. e.msg .. "\n") end
io.write(string.format("%d passed, %d failed\n", pass, fail))
pass, fail = 0, 0
-- 0.3.1: "new" comes from our own counts (see the 0.3.1 block)
eq("new off", ns.IsNew({ newGlow = false }, { itemID = 1 }), false)
eq("new empty", ns.IsNew({ newGlow = true }, nil), false)
eq("not new before baseline", ns.IsNew({ newGlow = true }, { itemID = 99 }), false)
io.write(string.format("0.2: %d passed, %d failed\n", pass, fail))

-- 0.3
pass, fail = 0, 0
eq("next row", ns.NextRowStart(14, 12), 24)
eq("next row exact", ns.NextRowStart(24, 12), 24)
local x1, y1 = ns.CornerOffset("BOTTOMRIGHT", 1000, 100, 1500, 600, 1920, 1080)
eq("corner br", x1 .. "," .. y1, "-420,100")
local x2, y2 = ns.CornerOffset("TOPLEFT", 50, 100, 500, 900, 1920, 1080)
eq("corner tl", x2 .. "," .. y2, "50,-180")
local v, n = ns.JunkValue({ { quality = 0, price = 25, count = 4 }, { quality = 1, price = 100 }, { quality = 0, price = 0 } })
eq("junk value", v .. "/" .. n, "100/1")
eq("bank list has -1", ns.BankList()[1], -1)
local p = ns.P()
eq("new defaults", p.anchor .. tostring(p.bank) .. tostring(p.sellJunk), "BOTTOMRIGHTtruefalse")
p.hideEmpty = true; p.splitBags = true; p.reverse = true
NOW = 6000; ns.ToggleBags(); ns.LayoutBags()
eq("free still counted", FreeBagsFrame.free._text, "14 / 16 free")
p.hideEmpty = false; p.splitBags = false; p.reverse = false
ns.Toggle()
eq("options built", FreeBagsOptions ~= nil, true)
FIRE("BANKFRAME_OPENED"); FIRE("BANKFRAME_CLOSED")
FIRE("MERCHANT_SHOW")
eq("no error 0.3", #(FreeBagsDB.errors or {}), 0)
for _, e in ipairs(FreeBagsDB.errors or {}) do io.write("  error: " .. e.where .. ": " .. e.msg .. "\n") end
io.write(string.format("0.3: %d passed, %d failed\n", pass, fail))

-- 0.3.1
pass, fail = 0, 0
local base = { [1] = 5, [2] = 1 }
local new = ns.NewCounts({ [1] = 5, [2] = 3, [3] = 1 }, base)
eq("more = new", new[2], true); eq("brand new", new[3], true); eq("same = old", new[1], nil)
new = ns.NewCounts({ [1] = 2 }, base)
eq("fewer lowers base", base[1], 2); eq("gone -> 0", base[2], 0)
eq("bank pos reset", ns.P().bankPosV, 2)
io.write(string.format("0.3.1: %d passed, %d failed\n", pass, fail))

-- 0.3.1 Free UI layout
pass, fail = 0, 0
local LFL = LibStub("LibFreeLayout-1.0")
local done = LFL:ApplyLayout({ ["BG:bags"] = { point = "BOTTOMRIGHT", x = -4, y = 239, w = 520, h = 330 },
                               ["BG:bank"] = { point = "BOTTOMLEFT", x = 4, y = 239, w = 520, h = 330 } })
eq("applier", done[1], "FreeBags")
eq("bags", ns.P().pos.corner .. ns.P().pos.y, "BOTTOMRIGHT239")
eq("bank", ns.P().bankPos.corner .. ns.P().bankPos.x, "BOTTOMLEFT4")
-- 0.7.0: a new profile starts with categories and keyring; a second run keeps the choice made since
eq("new profile", tostring(ns.P().categories) .. tostring(ns.P().showKeyring), "truetrue")
ns.P().categories, ns.P().showKeyring = false, false
LFL:ApplyLayout({ ["BG:bags"] = { point = "BOTTOMRIGHT", x = -4, y = 239, w = 520, h = 330 } })
eq("choice kept", tostring(ns.P().categories) .. tostring(ns.P().showKeyring), "falsefalse")
io.write(string.format("layout: %d passed, %d failed\n", pass, fail))

-- 0.3.1b: toggle inside ToggleAllBags, item level, junk button, API
do
    pass, fail = 0, 0
    local H = {}
    for _, h in ipairs(HOOKED) do if type(h[1]) == "string" then H[h[1]] = h[2] end end
    FreeBagsFrame:Hide()
    -- the game thinks its bags are open: ToggleAllBags -> CloseAllBags (inner) then our ToggleAllBags hook
    NOW = 7000; H.CloseAllBags(); H.ToggleAllBags()
    eq("toggle with inner close opens", FreeBagsFrame._shown, true)
    -- the game thinks they are closed: OpenAllBags (inner) then ToggleAllBags
    NOW = 7001; H.OpenAllBags(); H.ToggleAllBags()
    eq("toggle with inner open closes (was open)", FreeBagsFrame._shown, false)
    NOW = 7002; H.OpenAllBags(); H.ToggleAllBags()
    eq("toggle with inner open opens (was closed)", FreeBagsFrame._shown, true)
    NOW = 7003; H.ToggleBackpack(); H.ToggleAllBags()
    eq("two toggles one key", FreeBagsFrame._shown, false)
    eq("api toggle", FreeBagsAPI.Toggle(), true)
    eq("api opened", FreeBagsFrame._shown, true)
    -- item level only on weapons and armour
    eq("ilvl armour", ns.ShowsItemLevel("INVTYPE_CHEST", 4), true)
    eq("ilvl weapon", ns.ShowsItemLevel("INVTYPE_WEAPON", 2), true)
    eq("no ilvl hearthstone", ns.ShowsItemLevel("INVTYPE_NON_EQUIP_IGNORE", 15), false)
    eq("no ilvl reagent", ns.ShowsItemLevel("", 7), false)
    eq("no ilvl ammo", ns.ShowsItemLevel("INVTYPE_AMMO", 6), false)
    eq("no ilvl bag", ns.ShowsItemLevel("INVTYPE_BAG", 1), false)
    eq("no ilvl shirt", ns.ShowsItemLevel("INVTYPE_BODY", 4), false)
    ns.LayoutBags()
    local shown = 0
    for _, fr in ipairs(ALLFRAMES) do if fr.fbLevel and fr.fbLevel._text and fr.fbLevel._text ~= "" then shown = shown + 1 end end
    eq("no level on cloth", shown, 0)
    -- junk button
    eq("junk button", FreeBagsFrame.junkB ~= nil, true)
    local gii = C_Item.GetItemInfo
    C_Item.GetItemInfo = function(l) if l == "item:1" then return "Broken Fang", l, 0, 1, 1, "Junk", "", 1, "INVTYPE_NON_EQUIP_IGNORE", 0, 7, 15 end return gii(l) end
    eq("junk list", #ns.JunkList(), 1)
    C_Item.GetItemInfo = gii
    FIRE("MERCHANT_CLOSED")
    eq("not at merchant", ns.AtMerchant(), false)
    eq("no error", #(FreeBagsDB.errors or {}), 0)
    for _, e in ipairs(FreeBagsDB.errors or {}) do io.write("  error: " .. e.where .. ": " .. e.msg .. "\n") end
    io.write(string.format("0.3.1b: %d passed, %d failed\n", pass, fail))
end

-- 0.3.1c: groups (reagent bag apart, keyring), bag slots band, toggles
do
    pass, fail = 0, 0
    local s = ns.Sections({ 0, 1, 2, 3, 4, 5 }, 5, true, -2)
    eq("sections count", #s, 3)
    eq("main without reagent", #s[1].bags, 5)
    eq("reagent group", s[2].key .. s[2].bags[1], "reagent5")
    eq("keyring group", s[3].key, "keyring")
    s = ns.Sections({ 0, 1, 2, 3, 4, 5 }, 5, false, nil)
    eq("no split", #s .. "/" .. #s[1].bags, "1/6")
    s = ns.Sections({ 0, 1, 2, 3, 4 }, nil, true, nil)
    eq("no reagent bag on this client", #s, 1)
    -- a client with a reagent bag and a keyring
    Enum.BagIndex.ReagentBag = 5
    local slotsOf = { [0] = 16, [5] = 4, [-2] = 6 }
    C_Container.GetContainerNumSlots = function(b) return slotsOf[b] or 0 end
    C_Container.GetContainerNumFreeSlots = function(b) return slotsOf[b] or 0 end
    C_Container.ContainerIDToInventoryID = function(b) return 19 + b end
    GetInventoryItemTexture = function() return nil end
    BAGS[5] = {}; BAGS[-2] = {}
    local p = ns.P()
    eq("defaults", tostring(p.showBagBar) .. tostring(p.splitReagent) .. tostring(p.showKeyring), "truetruefalse")
    p.showKeyring = true
    ns.LayoutBags()
    eq("bag band shown", FreeBagsFrame.bagBar._shown, true)
    eq("toggles", #FreeBagsFrame.toggles, 4)
    eq("separators", FreeBagsFrame.seps and #FreeBagsFrame.seps, 2)
    eq("free counts no keyring", FreeBagsFrame.free._text, "18 / 20 free")
    FreeBagsFrame.toggles[3]:GetScript("OnClick")(FreeBagsFrame.toggles[3])   -- bag slots off
    eq("bag band hidden", FreeBagsFrame.bagBar._shown, false)
    eq("setting off", p.showBagBar, false)
    eq("no error", #(FreeBagsDB.errors or {}), 0)
    for _, e in ipairs(FreeBagsDB.errors or {}) do io.write("  error: " .. e.where .. ": " .. e.msg .. "\n") end
    io.write(string.format("0.3.1c: %d passed, %d failed\n", pass, fail))
end
-- 0.4.0: categories
do
    pass, fail = 0, 0
    eq("cat junk", ns.Category(0, 4, false, false), "junk")
    eq("cat new first", ns.Category(0, 4, false, true), "new")
    eq("cat quest", ns.Category(1, 15, true, false), "quest")
    eq("cat grey quest", ns.Category(0, 12, true, false), "quest")
    eq("family quiver", ns.FamilyText(1), "arrows"); eq("family soul", ns.FamilyText(4), "soul shards"); eq("family none", ns.FamilyText(0), nil)
    do local nb, sp = ns.SplitSpecial({ 0, 1, 2, 3 }, function(b) return b == 2 and 1 or 0 end); eq("split normal", #nb, 3); eq("split special", sp[1].bag, 2) end
    eq("cat equip", ns.Category(2, 2, false, false), "equip")
    eq("cat consumable", ns.Category(1, 0, false, false), "consum")
    eq("cat trade", ns.Category(1, 7, false, false), "trade")
    eq("cat other", ns.Category(1, 15, false, false), "other")
    eq("order quality", ns.CategoryLess({ q = 3, order = 2 }, { q = 1, order = 1 }), true)
    local p = ns.P()
    p.categories = true
    ns.LayoutBags()
    eq("categories laid out", #(FreeBagsDB.errors or {}), 0)
    for _, e in ipairs(FreeBagsDB.errors or {}) do io.write("  error: " .. e.where .. ": " .. e.msg .. "\n") end
    -- 0.6.1: the items of the groups stay on screen (their buttons were hidden at the end of the layout)
    local shown, want = 0, 0
    for _, b in ipairs(ALLFRAMES) do if b.fbSlot and b.fbBag >= 0 and b.fbBag <= 4 and b._shown then shown = shown + 1 end end
    for bag = 0, 4 do want = want + (C_Container.GetContainerNumSlots(bag) or 0) end
    eq("categories: every slot shown", shown, want)
    eq("free still counted", FreeBagsFrame.free._text ~= nil, true)
    p.categories = false
    ns.LayoutBags()
    io.write(string.format("0.4.0: %d passed, %d failed\n", pass, fail))
end
