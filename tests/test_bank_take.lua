-- 0.8.0: Take Reagents (bank -> bags) and the bank's own Categories switch
local ns = NS
local pass, fail = 0, 0
local function eq(n, g, w) if g == w then pass = pass + 1 else fail = fail + 1; io.write("FAIL " .. n .. "\n   got:  " .. tostring(g) .. "\n   want: " .. tostring(w) .. "\n") end end
local function Timers() local t = TIMERS or {}; TIMERS = {}; for _, fn in ipairs(t) do fn() end end

-- 1. the plan: merge first, then special bags, then normal ones
local function plan(stacks, rooms, spare)
    local ok, left = ns.PlanTake(stacks, rooms, spare or {})
    return #ok .. "/" .. #left
end
local function st(id, n, t) t = t or {}; t.id, t.count, t.max = id, n, 20; return t end
eq("one free slot, two stacks", plan({ st(1, 20), st(2, 20) }, { { free = 1, family = 0 } }), "1/1")
eq("full bags, room in a stack", plan({ st(1, 5) }, { { free = 0, family = 0 } }, { [1] = 5 }), "1/0")
eq("full bags, not enough room in a stack", plan({ st(1, 6) }, { { free = 0, family = 0 } }, { [1] = 5 }), "0/1")
eq("two halves share one slot", plan({ st(1, 10), st(1, 10) }, { { free = 1, family = 0 } }), "2/0")
eq("the reagent bag takes reagents only", plan({ st(1, 20, { reagent = true }), st(2, 20) }, { { free = 2, family = 0, reagent = true } }), "1/1")
eq("herb bag takes herbs", plan({ st(1, 20, { family = 32 }) }, { { free = 1, family = 32 } }), "1/0")
eq("quiver refuses cloth", plan({ st(1, 20, { family = 0 }) }, { { free = 6, family = 1 } }), "0/1")

-- 2. the button, on a fake bank
local CLOTH, SWORD, FEATHER, POTION = 1, 2, 3, 4
local CLASS = { [CLOTH] = 7, [SWORD] = 2, [FEATHER] = 15, [POTION] = 0 }
local NAME = { "Wool Cloth", "Sword", "Light Feather", "Potion" }
local function item(id, n) return { iconFileID = id, itemID = id, stackCount = n or 1, quality = 1, hyperlink = "item:" .. id } end
local SIZE = { [0] = 4, [-1] = 0, [6] = 8, [7] = 4 }
local function Fresh()
    BAGS = { [0] = { [1] = item(POTION) }, [6] = { [1] = item(CLOTH, 20), [2] = item(SWORD), [3] = item(FEATHER, 5), [4] = item(POTION, 5) }, [7] = { [1] = item(CLOTH, 20) } }
    USED = {}
end
Fresh()
local function id(l) return tonumber((tostring(l):gsub("item:", ""))) end
C_Container = {
    GetContainerNumSlots = function(b) return SIZE[b] or 0 end,
    GetContainerItemInfo = function(b, s) return BAGS[b] and BAGS[b][s] end,
    UseContainerItem = function(b, s, ...) USED[#USED + 1] = b .. ":" .. s; if select("#", ...) > 0 then error("extra arguments") end end,
}
C_Item = { GetItemInfo = function(l) local i = id(l); return NAME[i], l, 1, 1, 1, "t", "", 20, "", i, 1, CLASS[i], 0, 0, 0, nil, i == FEATHER end,
           GetItemInfoInstant = function(l) local i = id(l); return i, "", "", "", 1, CLASS[i] end,
           GetDetailedItemLevelInfo = function() return 10 end }
Enum = { BagIndex = { Keyring = -2, Bank = -1 } }
FIRE("ADDON_LOADED", "FreeBags"); FIRE("PLAYER_LOGIN"); Timers()
local bank = FreeBagsBankFrame
local click = bank.takeB:GetScript("OnClick")
local function Used() return table.concat(USED, " ") end
click(bank.takeB); eq("bank closed: nothing is used", Used(), "")
FIRE("BANKFRAME_OPENED"); Timers()
eq("bank window shown", bank._shown, true)
eq("label", bank.takeB.text._text, "Take Reagents")
click(bank.takeB); eq("reagents only, the game's own flag included", Used(), "6:1 6:3 7:1")
Fresh(); BAGS[0][2] = item(SWORD); BAGS[0][3] = item(SWORD)
click(bank.takeB); eq("one free slot: one stack", Used(), "6:1")
eq("the chat says what is left", PRINTED[#PRINTED]:find("2 reagent stacks left in the bank", 1, true) ~= nil, true)
Fresh(); for s = 2, 4 do BAGS[0][s] = item(SWORD) end
click(bank.takeB); eq("full bags: nothing", Used(), "")
Fresh(); ns.bankHidden = { [2] = true }
click(bank.takeB); eq("a hidden bank bag is left alone", Used(), "6:1 6:3")
ns.bankHidden = {}
Fresh(); BAGS[6][1].isLocked = true
click(bank.takeB); eq("locked stack skipped", Used(), "6:3 7:1")
Fresh(); local fight = InCombatLockdown; InCombatLockdown = function() return true end
click(bank.takeB); eq("in combat: nothing", Used(), ""); InCombatLockdown = fight
-- with a search
local box = FreeBagsFrame.search
box:SetText("sword"); box:GetScript("OnTextChanged")(box, true)
eq("label with a search", bank.takeB.text._text, "Take sword")
click(bank.takeB); eq("takes what the search finds", Used(), "6:2")
box:SetText(""); box:GetScript("OnTextChanged")(box, true)

-- 3. Categories: the bank's switch is its own
Fresh()
local cats
local Category = ns.Category
ns.Category = function(q, c, quest, new) cats[#cats + 1] = tostring(new); return Category(q, c, quest, new) end
local p = ns.P()
p.categories, p.bankCategories = false, false
cats = {}; ns.LayoutBags(); eq("both off", #cats, 0)
eq("one toggle in the bank", #bank.toggles, 1)
bank.toggles[1]:GetScript("OnClick")(bank.toggles[1])
eq("the bank's button sets the bank's switch", tostring(p.bankCategories) .. "/" .. tostring(p.categories), "true/false")
cats = {}; ns.LayoutBags(); eq("the bank's 5 items are sorted, never as new", table.concat(cats, " "), "false false false false false")
local labels = {}
for _, sp in ipairs(bank.seps) do if sp.label._shown then labels[#labels + 1] = sp.label._text end end
eq("groups", table.concat(labels, " | "), "Equipment  (1) | Consumables  (1) | Trade goods and reagents  (2) | Other  (1) | Empty")
eq("free slots", bank.free._text, "7 / 12 free")
p.hideEmpty = true; ns.LayoutBags(); eq("free slots with empty ones hidden", bank.free._text, "7 / 12 free")
eq("no error", #(FreeBagsDB.errors or {}), 0)
for _, e in ipairs(FreeBagsDB.errors or {}) do io.write("  error: " .. e.where .. ": " .. e.msg .. "\n") end
io.write(string.format("bank take: %d passed, %d failed\n", pass, fail))
