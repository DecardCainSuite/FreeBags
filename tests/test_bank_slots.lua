-- Free Bags 0.6.2: the bank bag slots. The first purchase is free and is slot 1; slot k is bought when k <= the purchased
-- count; the next one is "buy"; the others are locked.
local ns = NS
local pass, fail = 0, 0
local function eq(n, g, w)
    if g == w then pass = pass + 1
    else fail = fail + 1; io.write("FAIL " .. n .. "\n   got:  " .. tostring(g) .. "\n   want: " .. tostring(w) .. "\n") end
end
Enum = Enum or {}
Enum.BankType = { Character = 0, Account = 1 }
Enum.BagIndex = Enum.BagIndex or {}
local purchased = 0
C_Bank = C_Bank or {}
C_Bank.FetchNumPurchasedBankTabs = function() return purchased end
C_Bank.CanPurchaseBankTab = function() return true end
C_Bank.FetchNextPurchasableBankTabData = function() return { tabCost = 0 } end
C_Container = C_Container or {}
C_Container.GetContainerNumSlots = function() return 0 end
C_Container.GetContainerItemInfo = function() return nil end
FIRE("ADDON_LOADED", "FreeBags"); FIRE("PLAYER_LOGIN")
local function states()
    local out = {}
    for k = 1, 4 do out[#out + 1] = ns.BankSlotState(k, false) end
    return table.concat(out, ",")
end
eq("nothing bought: the first slot is the free purchase", states(), "buy,locked,locked,locked")
eq("first slot is not owned before the purchase", ns.BankOwned(1), false)
purchased = 1
eq("after the free purchase: slot 1 owned and empty, slot 2 next", states(), "empty,buy,locked,locked")
eq("slot 1 owned", ns.BankOwned(1), true)
purchased = 3
eq("three bought: 1-3 owned, 4 next", states(), "empty,empty,empty,buy")
eq("a bag in an owned slot", ns.BankSlotState(2, true), "bag")
eq("no error", #(FreeBagsDB.errors or {}), 0)
io.write(string.format("bank slots: %d passed, %d failed\n", pass, fail))
