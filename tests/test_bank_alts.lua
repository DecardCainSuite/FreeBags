-- Free Bags 0.6.0: the bank's containers (keyring excluded), the bank bag hiding, the reagent classes, the Deposit label.
-- Run: py -3 tests/run.py . tests/test_bank_alts.lua   (the mock client is tests/wowmock.lua)
local ns = NS
local pass, fail = 0, 0
local function eq(n, g, w)
    if g == w then pass = pass + 1
    else fail = fail + 1; io.write("FAIL " .. n .. "\n   got:  " .. tostring(g) .. "\n   want: " .. tostring(w) .. "\n") end
end
local function join(t) local o = {} for i, v in ipairs(t) do o[i] = tostring(v) end return table.concat(o, ",") end

-- 1. the keyring is not a bank container, even when the client's numbering puts it among the bank tabs
Enum = Enum or {}
Enum.BagIndex = { Bank = -1, Keyring = 6, ReagentBag = 5 }   -- Keyring collides with CharacterBankTab_1's fallback (6)
Enum.ItemClass = { Reagent = 5, Tradegoods = 7 }
eq("tab IDs fall back to 6..14", join(ns.BankTabIDs()), "6,7,8,9,10,11,12,13,14")
eq("keyring not in bank list", join(ns.BankList()), "-1,7,8,9,10,11,12,13,14")

-- 2. the reagent bag is not a bank container either
Enum.BagIndex = { Bank = -1, Keyring = -2, ReagentBag = 7 }
eq("reagent bag not in bank list", join(ns.BankList()), "-1,6,8,9,10,11,12,13,14")

-- 3. the client's own tab IDs are used when it names them
Enum.BagIndex = { Bank = -1, Keyring = 100, CharacterBankTab_1 = 20, CharacterBankTab_2 = 21 }
eq("named tabs used, the rest fall back", join(ns.BankTabIDs()), "20,21,8,9,10,11,12,13,14")

-- 4. a bank bag hidden by a click leaves the bank window; shown again it comes back
Enum.BagIndex = { Bank = -1, Keyring = 100 }
ns.bankHidden = { [2] = true }
eq("hidden bank bag skipped", join(ns.BankList()), "-1,6,8,9,10,11,12,13,14")
ns.bankHidden = {}
eq("shown again", join(ns.BankList()), "-1,6,7,8,9,10,11,12,13,14")

-- 5. reagent classes: Reagent (5) and Trade goods (7) only
eq("reagent class yes", ns.IsReagentClass(5), true)
eq("trade goods yes", ns.IsReagentClass(7), true)
eq("weapon no", ns.IsReagentClass(2), false)
eq("consumable no", ns.IsReagentClass(0), false)
eq("unknown class no", ns.IsReagentClass(nil), false)

-- 6. the Deposit label with no search
eq("label without search", ns.DepositLabel(), "Deposit Reagents")

io.write(string.format("0.6.0 bank/alts: %d passed, %d failed\n", pass, fail))
