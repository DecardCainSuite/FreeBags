-- Minimal fake WoW client for FreeChat tests (Lua 5.1 via lupa). Only what the addon touches at load and in the
-- tested functions. Frames accept any method call (no-op) and remember scripts.

local noop = function() end
local frameMT
frameMT = {
    __index = function(t, k)
        local f = rawget(frameMT, "_methods")[k]
        if f then return f end
        if type(k) == "string" and k:match("^%u") then return function() return nil end end
        return nil
    end,
}
local scripts = setmetatable({}, { __mode = "k" })
frameMT._methods = {
    SetScript = function(self, name, fn) scripts[self] = scripts[self] or {}; scripts[self][name] = fn end,
    GetScript = function(self, name) return scripts[self] and scripts[self][name] end,
    HookScript = function(self, name, fn) scripts[self] = scripts[self] or {}; scripts[self]["hook:" .. name] = fn end,
    CreateTexture = function(self) return setmetatable({ _parent = self }, frameMT) end,
    CreateFontString = function(self) return setmetatable({ _text = "", _parent = self }, frameMT) end,
    GetThumbTexture = function(self) self._thumb = self._thumb or setmetatable({ _parent = self }, frameMT); return self._thumb end,
    GetNumPoints = function() return 0 end,
    SetText = function(self, t) self._text = t end,
    GetText = function(self) return self._text end,
    GetStringWidth = function() return 40 end,
    RegisterEvent = function(self, e)
        if e == "NOT_A_REAL_EVENT" then error("unknown event") end
        self._events = self._events or {}; self._events[e] = true
    end,
    IsShown = function(self) return self._shown end,
    Show = function(self) self._shown = true end,
    Hide = function(self) self._shown = false end,
    SetShown = function(self, v) self._shown = v and true or false end,
    GetWidth = function() return 400 end, GetHeight = function() return 180 end,
    GetLeft = function() return 20 end, GetBottom = function() return 40 end,
    GetID = function(self) return self._id end,
    GetName = function(self) return self._name end,
    GetFrameLevel = function() return 1 end,
    GetFrameStrata = function() return "MEDIUM" end,
    GetScale = function() return 1 end,
    SetParent = function(self, p) self._parent = p end,
    GetParent = function(self) return self._parent end,
}
ALLFRAMES = {}
function CreateFrame(kind, name, parent)
    local f = setmetatable({ _name = name, _parent = parent }, frameMT)
    table.insert(ALLFRAMES, f)
    if name then _G[name] = f end
    return f
end
UIParent = CreateFrame("Frame", "UIParent")
UISpecialFrames = {}
tinsert, wipe = table.insert, function(t) for k in pairs(t) do t[k] = nil end return t end
hooksecurefunc = function(a, b, c) HOOKED = HOOKED or {}; table.insert(HOOKED, { a, b, c }) end
NUM_CHAT_WINDOWS = 10
for i = 1, 10 do
    local cf = CreateFrame("Frame", "ChatFrame" .. i); cf._id = i
    cf.editBox = CreateFrame("EditBox", "ChatFrame" .. i .. "EditBox")
end
DEFAULT_CHAT_FRAME = ChatFrame1
PRINTED = {}
print = function(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end table.insert(PRINTED, table.concat(t, " ")) end

-- secrets: a value is secret when it is a table tagged SECRET
SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
issecretvalue = function(v) return v == SECRET end

GetTime = function() return NOW or 1000 end
time = function() return NOW_T or 1700000000 end
date = os.date
C_Timer = { After = function(_, fn) TIMERS = TIMERS or {}; table.insert(TIMERS, fn) end, NewTicker = function() return {} end }
C_ChatInfo = { InChatMessagingLockdown = function() return LOCKDOWN or false end }
UnitName = function() return "Decard" end
UnitClass = function() return "Mage", "MAGE" end
GetRealmName = function() return "CAMWOW EU4 Realm 2 PvP" end
UnitXP = function() return XP or 100 end
UnitXPMax = function() return XPMAX or 1000 end
GetMoney = function() return MONEY or 0 end
InCombatLockdown = function() return false end
IsInGroup = function() return INGROUP or false end
IsAltKeyDown = function() return ALT or false end
IsControlKeyDown = function() return CTRL or false end
IsShiftKeyDown = function() return false end
IsSecureCmd = function(c) return c == "/cast" or c == "/target" end
GetChatWindowInfo = function(i) return WINNAMES and WINNAMES[i] or ("Window" .. i) end
SetCVar = noop
RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92, colorStr = "ff3fc7eb" } }

-- message filters
FILTERS = {}
ChatFrameUtil = { AddMessageEventFilter = function(e, fn) FILTERS[e] = FILTERS[e] or {}; table.insert(FILTERS[e], fn) end }
EventRegistry = { RegisterCallback = function(self, name, fn, owner) CALLBACKS = CALLBACKS or {}; CALLBACKS[name] = fn end }

-- English game strings used by the addon
LOOT_ITEM_SELF = "You receive loot: %s."
LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
LOOT_ITEM_PUSHED_SELF = "You receive item: %s."
LOOT_ITEM_PUSHED_SELF_MULTIPLE = "You receive item: %sx%d."
LOOT_ITEM = "%s receives loot: %s."
LOOT_ITEM_MULTIPLE = "%s receives loot: %sx%d."
YOU_LOOT_MONEY = "You loot %s"
LOOT_MONEY_SPLIT = "Your share of the loot is %s."
CURRENCY_GAINED = "You receive currency: %s."
CURRENCY_GAINED_MULTIPLE = "You receive currency: %s x%d."
COMBATLOG_XPGAIN_FIRSTPERSON = "%s dies, you gain %d experience."
COMBATLOG_XPGAIN_EXHAUSTION1 = "%s dies, you gain %d experience. (%s exp %s bonus)"
COMBATLOG_XPGAIN_FIRSTPERSON_UNNAMED = "You gain %d experience."
COMBATLOG_XPGAIN_QUEST = "You gain %d experience. (%s exp %s bonus)"
FACTION_STANDING_INCREASED = "Your %s reputation has increased by %d."
FACTION_STANDING_DECREASED = "Your %s reputation has decreased by %d."
FACTION_STANDING_INCREASED_GENERIC = "Reputation with %s increased."
SKILL_RANK_UP = "Your skill in %s has increased to %d."
ERR_QUEST_REWARD_EXP_I = "Experience gained: %d."
ERR_QUEST_REWARD_MONEY_S = "Received %s."
RANDOM_ROLL_RESULT = "%s rolls %d (%d-%d)"
SOUNDKIT = { TELL_MESSAGE = 3081 }
PlaySound = function() SOUNDS = (SOUNDS or 0) + 1 end
C_AddOns = { GetAddOnMetadata = function() return "0.1.0" end }

-- fire an event on every frame that registered it
function FIRE(event, ...)
    local list = {}   -- a copy: a handler may add frames, and a table must not grow while pairs walks it
    for f, s in pairs(scripts) do list[#list + 1] = { f, s } end
    for _, e in ipairs(list) do
        local f, s = e[1], e[2]
        if f._events and f._events[event] and s.OnEvent then
            local ok, err = pcall(s.OnEvent, f, event, ...)
            if not ok then io.write("EVENT ERROR " .. event .. ": " .. tostring(err) .. "\n") end
        end
    end
end
-- run the message filters of an event like ChatFrame1 would; returns blocked, newMsg
function FILTER(event, msg, ...)
    local cur = msg
    local args = { ... }
    for _, fn in ipairs(FILTERS[event] or {}) do
        local r = { fn(ChatFrame1, event, cur, unpack(args)) }
        if r[1] then return true end
        if r[2] ~= nil then cur = r[2] end
    end
    return false, cur
end
strmatch, strfind, strsub, strlower, strupper, format, strsplit = string.match, string.find, string.sub, string.lower, string.upper, string.format, function(sep, s) local t = {} for p in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do t[#t + 1] = p end return unpack(t) end
tostringall = function(...) return ... end
geterrorhandler = function() return function(e) io.write("ERR " .. tostring(e) .. "\n") end end
securecallfunction = function(f, ...) return f(...) end
Minimap = CreateFrame("Frame", "Minimap")
GetCursorPosition = function() return 0, 0 end
SlashCmdList = {}
