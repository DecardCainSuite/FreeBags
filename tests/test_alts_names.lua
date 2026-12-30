-- Free Bags 0.7.1: full names, old records, sections with their own date, snapshots after each change.
local ns = NS
local pass, fail = 0, 0
local function eq(n, g, w)
    if g == w then pass = pass + 1
    else fail = fail + 1; io.write("FAIL " .. n .. "\n   got:  " .. tostring(g) .. "\n   want: " .. tostring(w) .. "\n") end
end
-- old records
local function R(name, realm, t) return { name = name, realm = realm, v = 2, t = t, slots = { bags = {} } } end
local chars = { ["Cold-"] = R("Cold", "", 5), ["Decard-"] = R("Decard", "", 6), ["Tip-"] = R("Tip", "", 7), ["Lat-"] = R("Lat", "", 1), ["Lat Exe"] = { name = "Lat Exe", v = 2 } }
local moved, kept = ns.MoveOldNames(chars, { ["Cold Exe - "] = 1, ["Cold - "] = 1, ["Decard Exe - "] = 1, ["Decard Cainn - PvP"] = 1, ["Lat Exe - "] = 1 })
eq("moved", table.concat(moved, ","), "Cold-")
eq("kept when unsure", table.concat(kept, ","), "Decard-,Lat-,Tip-")
eq("under the full name", chars["Cold Exe"].name .. chars["Cold Exe"].t, "Cold Exe5")
eq("old key gone", chars["Cold-"], nil)

-- snapshots
local function I(id) return { iconFileID = 1, stackCount = 2, quality = 1, hyperlink = "item:" .. id, itemID = id } end
BAGS = { [0] = { [1] = I(10) }, [-2] = { [3] = I(77) }, [6] = { [1] = I(20) }, [7] = { [2] = I(21) } }
Enum = { BagIndex = { Bank = -1, Keyring = -2, ReagentBag = 5 } }
C_Container = { GetContainerItemInfo = function(b, s) return BAGS[b] and BAGS[b][s] end,
                GetContainerNumSlots = function(b) return b == 0 and 16 or b == -2 and 12 or (b == 6 or b == 7) and 14 or 0 end }
C_Item = { GetItemInfo = function(l) return "Thing", l, 1, 1, 1, "Trade Goods", "", 1, "" end, GetDetailedItemLevelInfo = function() return 10 end }
local first, last, guid = "Decard", "Exe", "Player-1-AAAAAA"
UnitName = function() return first, last end
UnitGUID = function() return guid end
GetRealmName = function() return "" end
local now = 1800000000
time = function() return now end
TIMERS = {}
local function Run() local t = TIMERS; TIMERS = {}; for _, f in ipairs(t) do f() end end
FIRE("ADDON_LOADED", "FreeBags"); FIRE("PLAYER_LOGIN")
local db = ns.GetDB()
FIRE("BAG_UPDATE_DELAYED")
eq("nothing before the bags are known", next(db.chars), nil)
Run()
local rec = db.chars["Decard Exe"]
eq("full name", rec and rec.name, "Decard Exe")
eq("bags", rec.slots.bags[1].items[1].id, 10)
eq("keyring apart", rec.slots.keys[1].items[3].id, 77)
eq("bank not read", rec.slots.bank, nil)
now = now + 100
BAGS[0][2] = I(11)
FIRE("BAG_UPDATE_DELAYED"); FIRE("BAG_UPDATE_DELAYED"); Run()
eq("after a change", rec.slots.bags[1].items[2].id, 11)
eq("its time", rec.at.bags, now)
ns.bankHidden = { [2] = true }
ns.SaveBank()
eq("a hidden bank bag is kept", #rec.slots.bank, 2)
eq("still hidden", ns.bankHidden[2], true)
local bankAt = now
now = now + 50
BAGS[0][3] = I(12); FIRE("BAG_UPDATE_DELAYED"); FIRE("PLAYER_LOGOUT")
eq("at logout", rec.slots.bags[1].items[3].id, 12)
eq("bank keeps its own time", rec.at.bank, bankAt)
BAGS[0] = {}; ns.SaveBags()
eq("empty answer ignored", rec.slots.bags[1].items[1].id, 10)
-- the other character with this first name
last, guid = "Cainn", "Player-1-BBBBBB"
BAGS[0] = { [1] = I(99) }; ns.SaveBags()
eq("not mixed", db.chars["Decard Cainn"].slots.bags[1].items[1].id .. "," .. rec.slots.bags[1].items[1].id, "99,10")

-- sections
local lines = ns.AltsLines(rec, "")
local out = {}
for _, l in ipairs(lines) do out[#out + 1] = l.head and (l.head .. " " .. l.used .. "/" .. l.total) or l.note or #l.cells end
eq("lines", table.concat(out, " | "), "Bags 3/16 | 12 | 4 | Bank 2/28 | 12 | 12 | 4 | Keyring 1/12 | 1")
out = {}
for _, l in ipairs(ns.AltsLines(db.chars["Decard Cainn"], "")) do if l.note then out[#out + 1] = l.note end end
eq("bank never read", out[1], "Not read yet: open the bank with this character.")
eq("today", ns.AltsStamp(rec, "bags", now):match("^updated today %d%d:%d%d$") ~= nil, true)
eq("old record", ns.AltsStamp({ t = now - 86400 }, "bank", now):match("^updated by yesterday") ~= nil, true)
local ok, err = pcall(ns.ToggleAlts); eq("window: " .. tostring(err), ok, true)
eq("no error", db.errors and db.errors[1] and db.errors[1].msg, nil)
io.write(string.format("alts names: %d passed, %d failed\n", pass, fail))
