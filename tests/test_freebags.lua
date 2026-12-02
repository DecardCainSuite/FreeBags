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
C_NewItems = { IsNewItem = function(b, s) return b == 0 and s == 1 end }
eq("new on", ns.IsNew({ newGlow = true }, {}, 0, 1), true)
eq("new other slot", ns.IsNew({ newGlow = true }, {}, 0, 2), false)
eq("new off", ns.IsNew({ newGlow = false }, {}, 0, 1), false)
eq("new empty", ns.IsNew({ newGlow = true }, nil, 0, 1), false)
C_NewItems = { IsNewItem = function() error("x") end }
eq("new error", ns.IsNew({ newGlow = true }, {}, 0, 1), false)
io.write(string.format("0.2: %d passed, %d failed\n", pass, fail))
