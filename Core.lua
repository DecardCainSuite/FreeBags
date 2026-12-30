-- Free Bags - core: saved variables, profiles, safe calls, events, slash command.
-- Each helper lives in its own file and registers with ns.Module(name, init); a helper that is off does nothing.

local ADDON, ns = ...
local PREFIX = "|cffff8a3dFree Bags|r: "
function ns.Print(msg) print(PREFIX .. tostring(msg)) end

local db

-- ------------------------------------------------------------ secret values
local issecret = issecretvalue
function ns.IsSecret(v) return issecret ~= nil and issecret(v) and true or false end
-- a plain string we may read, or nil
function ns.Str(v)
    if issecret and issecret(v) then return nil end
    if type(v) ~= "string" then return nil end
    return v
end

-- ------------------------------------------------------------ safe calls and error log
local MAX_ERRORS = 50
function ns.LogError(where, err)
    if not db then return end
    db.errors = db.errors or {}
    local e = db.errors
    local msg = tostring(err)
    for _, x in ipairs(e) do
        if x.where == where and x.msg == msg then x.count = (x.count or 1) + 1; return end
    end
    e[#e + 1] = { where = where, msg = msg, count = 1, time = date and date("%Y-%m-%d %H:%M:%S") or "" }
    while #e > MAX_ERRORS do table.remove(e, 1) end
end
-- runs f(...) and returns its results; an error is logged once and nil is returned
function ns.Safe(where, f, ...)
    local r = { pcall(f, ...) }
    if r[1] then return select(2, unpack(r)) end
    ns.LogError(where, r[2])
end

-- ------------------------------------------------------------ settings
local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end
ns.Copy = Copy

local function Fill(p, defaults)
    for k, v in pairs(defaults) do
        if p[k] == nil then p[k] = Copy(v)
        elseif type(v) == "table" and type(p[k]) == "table" then Fill(p[k], v) end
    end
end
local function Prepare(p)
    Fill(p, ns.DEFAULTS)
    return p
end
ns.Prepare = Prepare

function ns.GetDB() return db end
function ns.P()
    if ns.profiles then return ns.profiles:Data() end
    ns.fallback = ns.fallback or Prepare({})
    return ns.fallback
end

-- ------------------------------------------------------------ events
local handlers = {}
local ev = CreateFrame("Frame")
ns.eventFrame = ev
-- ns.On("EVENT", fn): several handlers per event; unknown events are ignored (Forever lacks some)
function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        if not pcall(ev.RegisterEvent, ev, event) then handlers[event] = nil; return false end
    end
    table.insert(handlers[event], fn)
    return true
end
ev:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do ns.Safe(event, list[i], event, ...) end
end)

-- modules: ns.Module(name, init) - init runs at PLAYER_LOGIN, in file order
local modules = {}
function ns.Module(name, init) modules[#modules + 1] = { name = name, init = init } end

-- callbacks when a setting changes: ns.OnSetting(fn), ns.Changed()
local onSetting = {}
function ns.OnSetting(fn) onSetting[#onSetting + 1] = fn end
function ns.Changed()
    for _, fn in ipairs(onSetting) do ns.Safe("setting", fn) end
end

ns.On("ADDON_LOADED", function(_, name)
    if name ~= ADDON then return end
    FreeBagsDB = type(FreeBagsDB) == "table" and FreeBagsDB or {}
    db = FreeBagsDB
    db.minimap = db.minimap or { hide = false }
    db.account = db.account or {}          -- account-wide data: sent history, mentions, ledger totals
    -- 0.7.1: once, before the profiles know the character who logs in: the list of full names is then the list of the
    -- characters who wrote the old records (Alts.lua)
    if not db.fullNames then
        db.fullNames = true
        ns.Safe("names", ns.MoveOldNames, db.chars or {}, db.profileKeys)
    end
    local LFP = LibStub and LibStub("LibFreeProfiles-1.0", true)
    if LFP then
        ns.profiles = LFP:New("FreeBags", db, function() ns.Changed() end, Prepare, nil, { perCharacter = true })
    else
        db.profiles = db.profiles or {}
        db.profiles.Default = Prepare(db.profiles.Default or {})
        ns.fallback = db.profiles.Default
    end
end)

ns.On("PLAYER_LOGIN", function()
    if ns.profiles then ns.profiles:EnsureCharacter(); ns.profiles:Activate() end
    for _, m in ipairs(modules) do ns.Safe("init " .. m.name, m.init) end
end)

-- ------------------------------------------------------------ slash
SLASH_FREEBAGS1 = "/fbags"
SLASH_FREEBAGS2 = "/freebags"
SlashCmdList.FREEBAGS = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "errors" then
        local e = db and db.errors or {}
        if #e == 0 then ns.Print("no error recorded.") return end
        for _, x in ipairs(e) do ns.Print(string.format("%s x%d %s: %s", x.time or "", x.count or 1, x.where, x.msg)) end
    elseif msg == "options" then if ns.Toggle then ns.Toggle() end return
    elseif msg == "banks" then if ns.BankDiag then ns.BankDiag() end   -- 0.6.0: the bank containers and the keyring's ID
    elseif msg == "sortdiag" then if ns.SortDiag then ns.SortDiag() end   -- 0.6.2: the Sort buttons, locked slots, last sort click
    elseif msg == "help" or msg == "?" then
        ns.Print("/fbags = open the bags · /fbags options · /fbags errors · /fbags banks · /fbags sortdiag (diagnosis)")
    elseif ns.ToggleBags then ns.ToggleBags() end
end
function FreeBags_Toggle() if ns.Toggle then ns.Toggle() end end
