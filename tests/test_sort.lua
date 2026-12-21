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
io.write(string.format("sort: %d passed, %d failed\n", pass, fail))
