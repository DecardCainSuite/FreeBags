-- Free Bags 0.6.0: the Alts snapshot and grid run without error in the mock client (no visual check here).
local ns = NS
local pass, fail = 0, 0
local function eq(n, g, w)
    if g == w then pass = pass + 1
    else fail = fail + 1; io.write("FAIL " .. n .. "\n   got:  " .. tostring(g) .. "\n   want: " .. tostring(w) .. "\n") end
end
BAGS = { [0] = { [1] = { iconFileID = 1, stackCount = 3, quality = 1, hyperlink = "item:2589", itemID = 2589 },
                 [3] = { iconFileID = 2, stackCount = 1, quality = 0, hyperlink = "item:1", itemID = 1 } } }
C_Container = {
    GetContainerItemInfo = function(b, s) return BAGS[b] and BAGS[b][s] end,
    GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end,
}
C_Item = { GetItemInfo = function(l) if l == "item:2589" then return "Linen Cloth", l, 1, 1, 1, "Trade Goods", "", 1, "" end end,
           GetDetailedItemLevelInfo = function() return 10 end }
UnitName = function() return "Tester", "One" end
GetRealmName = function() return "Realm" end
UnitClass = function() return "Warrior", "WARRIOR" end
time = function() return 1000 end
FIRE("ADDON_LOADED", "FreeBags"); FIRE("PLAYER_LOGIN")
ns.SaveBags()
local rec = ns.GetDB().chars["Tester One"]
eq("record saved", rec ~= nil, true)
eq("format v2", rec and rec.v, 2)
eq("one bag container", rec and #rec.slots.bags, 1)
eq("16 slots in the container", rec and rec.slots.bags[1].n, 16)
eq("first item stored", rec and rec.slots.bags[1].items[1].id, 2589)
eq("count stored", rec and rec.slots.bags[1].items[1].n, 3)
eq("empty slot left empty", rec and rec.slots.bags[1].items[2], nil)
local ok, err = pcall(ns.ToggleAlts)
eq("view opens without error: " .. tostring(err), ok, true)
ok, err = pcall(ns.ToggleAlts)
eq("view closes without error: " .. tostring(err), ok, true)
io.write(string.format("alts smoke: %d passed, %d failed\n", pass, fail))
