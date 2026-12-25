-- 0.6.2: the "New" group keeps its items while the bags are open, hovered or not
local ns = NS
local pass, fail = 0, 0
local function eq(n, g, w) if g == w then pass = pass + 1 else fail = fail + 1; io.write("FAIL " .. n .. "\n   got:  " .. tostring(g) .. "\n   want: " .. tostring(w) .. "\n") end end
-- the fake client keeps one hook per script; this file needs them all, and Show / Hide that fire their scripts
local M = getmetatable(UIParent)._methods
local hooks = {}
M.HookScript = function(self, name, fn)
    hooks[self] = hooks[self] or {}; hooks[self][name] = hooks[self][name] or {}; table.insert(hooks[self][name], fn)
end
local function Run(f, name)
    local s = f:GetScript(name); if s then s(f) end
    for _, fn in ipairs(hooks[f] and hooks[f][name] or {}) do fn(f) end
end
M.Show = function(self) local was = self._shown; self._shown = true; if not was then Run(self, "OnShow") end end
M.Hide = function(self) local was = self._shown; self._shown = false; if was then Run(self, "OnHide") end end
M.SetShown = function(self, v) if v then self:Show() else self:Hide() end end
local function Timers() local t = TIMERS or {}; TIMERS = {}; for _, fn in ipairs(t) do fn() end end

local function item(id, n, q) return { iconFileID = id, itemID = id, stackCount = n or 1, quality = q or 1, hyperlink = "item:" .. id } end
local POTION, SWORD, CLOTH, RING = 1, 2, 3, 4
local CLASS = { [POTION] = 0, [SWORD] = 2, [CLOTH] = 7, [RING] = 4 }
BAGS = { [0] = { [1] = item(POTION, 5) } }
C_Container = {
    GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end,
    GetContainerItemInfo = function(b, s) return BAGS[b] and BAGS[b][s] end,
}
C_Item = { GetItemInfo = function(l) return "Item " .. l, l end,
           GetItemInfoInstant = function(l) local id = tonumber((tostring(l):gsub("item:", ""))); return id, "", "", "", 1, CLASS[id] end,
           GetDetailedItemLevelInfo = function() return 10 end }
Enum = { BagIndex = { Keyring = -2 } }
FIRE("ADDON_LOADED", "FreeBags"); FIRE("PLAYER_LOGIN"); Timers()
local p = ns.P(); p.categories = true

local function Button(slot) for _, b in ipairs(ALLFRAMES) do if b.fbBag == 0 and b.fbSlot == slot then return b end end end
local function Hover(slot) Run(Button(slot), "OnEnter") end
local function Glow(slot) return Button(slot).fbNew._shown and true or false end
local function Update() FIRE("BAG_UPDATE_DELAYED"); Timers() end
local key = 100
local function Toggle() key = key + 1; NOW = key; ns.ToggleBags(); Timers() end
-- the label of the group of a slot, from the layout itself: ns.Category receives the "new" flag
local group = {}
local Category = ns.Category
local order
ns.Category = function(q, c, quest, new) local k = Category(q, c, quest, new); order[#order + 1] = k; return k end
local function Group(slot)
    order = {}; ns.LayoutBags()
    local n = 0
    for s = 1, 16 do if BAGS[0][s] then n = n + 1; if s == slot then return order[n] end end end
end

order = {}
Toggle(); eq("open", FreeBagsFrame._shown, true)
eq("known item in its category", Group(1), "consum")
BAGS[0][2] = item(SWORD); BAGS[0][3] = item(CLOTH, 4); Update()
eq("arrives while open", Group(2), "new"); eq("glows", Glow(2), true)
Hover(2)
eq("hover: glow off", Glow(2), false); eq("hover: the other still glows", Glow(3), true)
Update()
eq("hovered: stays in New", Group(2), "new"); eq("no glow after an update", Glow(2), false)
-- moved by a sort, then split in two stacks
BAGS[0][5], BAGS[0][2] = BAGS[0][2], nil; Update()
eq("moved: stays in New", Group(5), "new")
Hover(3); BAGS[0][3] = item(CLOTH, 2); BAGS[0][6] = item(CLOTH, 2); Update()
eq("split: stack 1", Group(3), "new"); eq("split: stack 2", Group(6), "new")
-- a new potion next to the old stack, then one is drunk: back to the known count
BAGS[0][1] = item(POTION, 6); Update(); eq("one more potion", Group(1), "new")
BAGS[0][1] = item(POTION, 5); Update(); eq("one used: stays", Group(1), "new")
-- never hovered
BAGS[0][7] = item(RING); Update(); eq("ring new", Group(7), "new")
-- the whole interface is hidden (Alt+Z, cinematic): OnHide fires but the window still counts as shown
Run(FreeBagsFrame, "OnHide"); Timers()
eq("interface hidden: stays in New", Group(5), "new")
-- closed and reopened within one frame
FreeBagsFrame:Hide(); FreeBagsFrame:Show(); Timers()
eq("same frame reopen: stays in New", Group(5), "new")
-- really closed
Toggle(); eq("closed", FreeBagsFrame._shown, false)
Toggle(); eq("reopened", FreeBagsFrame._shown, true)
eq("sword filed", Group(5), "equip"); eq("cloth filed", Group(3), "trade"); eq("potion filed", Group(1), "consum")
eq("never hovered: filed too", Group(7), "equip"); eq("no glow left", Glow(7), false)
-- an item that came just before the close (no layout yet), and one looted with the bags closed, are new next time
BAGS[0][8] = item(CLOTH, 1)
Toggle(); BAGS[0][9] = item(SWORD); Toggle()
eq("looted while closed", Group(9), "new"); eq("came just before the close, never shown", Group(8), "new")
Toggle(); Toggle()
-- without categories, the glow still waits for a hover
p.categories = false
BAGS[0][10] = item(RING); Update(); eq("bag order: glows", Glow(10), true)
Toggle(); Toggle(); eq("bag order: glow kept after a close", Glow(10), true)
Hover(10); Update(); eq("bag order: hover ends it", Glow(10), false)
eq("no error", #(FreeBagsDB.errors or {}), 0)
for _, e in ipairs(FreeBagsDB.errors or {}) do io.write("  error: " .. e.where .. ": " .. e.msg .. "\n") end
io.write(string.format("new group: %d passed, %d failed\n", pass, fail))
