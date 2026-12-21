-- Free Bags 0.6.1: the Sort button is enabled out of combat, greyed in combat, and sorts when clicked.
local ns = NS
local pass, fail = 0, 0
local function eq(n, g, w)
    if g == w then pass = pass + 1
    else fail = fail + 1; io.write("FAIL " .. n .. "\n   got:  " .. tostring(g) .. "\n   want: " .. tostring(w) .. "\n") end
end
C_Container = C_Container or {}
C_Container.GetContainerNumSlots = function() return 0 end
C_Container.GetContainerItemInfo = function() return nil end
local sorted = 0
C_Container.SortBags = function() sorted = sorted + 1 end
FIRE("ADDON_LOADED", "FreeBags"); FIRE("PLAYER_LOGIN")
local b = FreeBagsFrame.sortB
local enabled
b.SetEnabled = function(self, v) enabled = v end
InCombatLockdown = function() return true end
ns.LayoutBags()
eq("greyed in combat (layout)", enabled, false)
InCombatLockdown = function() return false end
ns.LayoutBags()
eq("enabled out of combat (layout), with no combat event needed", enabled, true)
b:GetScript("OnClick")()
eq("click sorts out of combat", sorted, 1)
InCombatLockdown = function() return true end
b:GetScript("OnClick")()
eq("click in combat does not sort", sorted, 1)
-- 0.6.2: the diagnosis runs without error, and a sort click records the locked slots it saw
local printed = {}
ns.Print = function(m) printed[#printed + 1] = tostring(m) end
C_Container.GetContainerNumSlots = function(bag) return bag == 0 and 2 or 0 end
C_Container.GetContainerItemInfo = function(bag, slot) if bag == 0 and slot == 1 then return { isLocked = true } end return nil end
InCombatLockdown = function() return false end
local okDiag = pcall(ns.SortDiag)
eq("sortdiag runs without error", okDiag, true)
local joined = table.concat(printed, "\n")
eq("sortdiag reports the locked count", joined:find("bag slots locked: 1 / 2", 1, true) ~= nil, true)
b:GetScript("OnClick")()
eq("sort click records the locked slots", ns.lastSort and ns.lastSort.locked, 1)
eq("sort click records where", ns.lastSort and ns.lastSort.where, "bags")
-- 0.6.2: after a sort, the diagnosis says whether the slots' order changed 2 s later
local timers = {}
C_Timer = { After = function(sec, fn) timers[#timers + 1] = fn end }
local items = { [1] = 100, [2] = 200 }
C_Container.GetContainerItemInfo = function(bag, slot) if bag == 0 and items[slot] then return { itemID = items[slot], isLocked = false } end return nil end
C_Container.SortBags = function() items[1], items[2] = items[2], items[1] end
b:GetScript("OnClick")()
eq("order checked later, pending first", ns.lastSort.changed, "pending")
for _, fn in ipairs(timers) do fn() end
eq("order changed after the sort is reported", ns.lastSort.changed, "changed")
-- 0.6.2: the bank sort uses C_Container.SortBank(Character) when the client has it
local bankCalls = {}
C_Container.SortBank = function(t) bankCalls[#bankCalls + 1] = t end
C_Container.SortBankBags = function() bankCalls[#bankCalls + 1] = "legacy" end
Enum = Enum or {}
Enum.BankType = { Character = 0, Account = 1 }
local bankBtn = FreeBagsBankFrame.sortB
bankBtn:GetScript("OnClick")()
eq("bank click uses SortBank(Character)", bankCalls[1], 0)
eq("legacy SortBankBags not used when SortBank exists", bankCalls[2], nil)
io.write(string.format("sort: %d passed, %d failed\n", pass, fail))
