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
io.write(string.format("layout: %d passed, %d failed\n", pass, fail))
