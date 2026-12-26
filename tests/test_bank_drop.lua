-- Free Bags 0.6.4: a bag goes in and out of a bank bag slot, by click and by drag, with the game's own call.
local ns = NS
local pass, fail = 0, 0
local function eq(n, g, w)
    if g == w then pass = pass + 1
    else fail = fail + 1; io.write("FAIL " .. n .. "\n   got:  " .. tostring(g) .. "\n   want: " .. tostring(w) .. "\n") end
end
Enum = Enum or {}
Enum.BankType = { Character = 0, Account = 1 }
Enum.BagIndex = Enum.BagIndex or {}
Enum.BagIndex.Characterbanktab = -2
C_Bank = C_Bank or {}
C_Bank.FetchNumPurchasedBankTabs = function() return 4 end
C_Container = C_Container or {}
C_Container.GetContainerNumSlots = function() return 0 end
C_Container.GetContainerItemInfo = function() return nil end
-- a small bank: slot -> bag name; the cursor swaps with the slot, as in the game
local bank, hand = { [1] = "base", [2] = "A", [3] = "B" }, nil
local calls = 0
C_Container.PickupContainerItem = function(c, k) calls = calls + 1; assert(c == -2); bank[k], hand = hand, bank[k] end
CursorHasItem = function() return hand ~= nil end
GetCursorInfo = function() if hand then return "item" end end
ItemLocation = { CreateFromBagAndSlot = function(_, c, k) return { c, k } end }
C_Item = C_Item or {}
C_Item.DoesItemExist = function(l) return bank[l[2]] ~= nil end
C_Item.GetItemIcon = function() return 1 end
FIRE("ADDON_LOADED", "FreeBags"); FIRE("PLAYER_LOGIN")
local s = {}
for k = 1, 6 do s[k] = ns.BankBagSlot(CreateFrame("Frame"), k) end
local function run(k, what) s[k]:GetScript(what)(s[k], "LeftButton") end

hand = "red"; run(4, "OnClick")
eq("click drops the bag in the bought empty slot", bank[4], "red"); eq("the hand is empty", hand, nil)
run(4, "OnDragStart"); eq("drag takes the bag out", hand, "red"); eq("slot 4 is free again", bank[4], nil)
run(4, "OnReceiveDrag"); eq("drag drops it back", bank[4], "red")
hand = "new"; run(2, "OnClick"); eq("click swaps a bag", bank[2], "new"); eq("the old bag is in hand", hand, "A")
calls = 0
run(5, "OnClick"); run(6, "OnReceiveDrag"); eq("nothing goes in a slot not bought", calls, 0)
run(1, "OnClick"); run(1, "OnReceiveDrag"); hand = nil; run(1, "OnDragStart"); eq("the base bank is never moved", calls, 0)
bank[4] = nil; run(4, "OnClick"); eq("a click on an empty slot hides nothing", ns.bankHidden[4], nil)
run(3, "OnClick"); eq("a click on a bag hides its items", ns.bankHidden[3], true)
hand = "C"; run(3, "OnClick"); eq("a bag dropped there shows its items", ns.bankHidden[3], nil)
eq("no error", #(FreeBagsDB.errors or {}), 0)
io.write(string.format("bank drop: %d passed, %d failed\n", pass, fail))
