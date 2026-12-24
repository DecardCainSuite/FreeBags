-- The parts of the game's API every Free addon reads at login, with a made-up character.
PRINTED = {}
print = function(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring(select(i, ...)) end PRINTED[#PRINTED + 1] = table.concat(t, " ") end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) PRINTED[#PRINTED + 1] = m end }
date = function(f, t) return os.date("!" .. (f or "%c"), t or 1798135200) end      -- 24/12/2026 18:00
time = function() return 1798135200 + math.floor(NOW) end
debugstack = function() return "" end
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
NUM_BAG_SLOTS = 4
WOW_PROJECT_ID, WOW_PROJECT_MAINLINE, WOW_PROJECT_CLASSIC = 2, 1, 2
function GetLocale() return "enUS" end
function GetBuildInfo() return "1.60.1", "1", "", 16001 end
function InCombatLockdown() return COMBAT or false end
function IsShiftKeyDown() return false end
IsControlKeyDown, IsAltKeyDown = IsShiftKeyDown, IsShiftKeyDown
function UnitName(u) return u == "player" and "Decard" or nil end
UnitFullName = UnitName
function GetRealmName() return "Forever" end
GetNormalizedRealmName = GetRealmName
function UnitClass(u) return "Hunter", "HUNTER" end
function UnitGUID() return "Player-1-0001" end
function UnitLevel() return 24 end
function UnitExists() return false end
function UnitIsUnit(a, b) return a == b end
function IsInGroup() return GROUP or false end
function IsInRaid() return false end
function IsInGuild() return true end
function GetMoney() return 384215 end
function GetCVar() return "1" end
function GetCVarBool() return true end
function SetCVar() end
function PlaySound() end
SOUNDKIT = { RAID_WARNING = 1 }
C_AddOns = { GetAddOnMetadata = function(_, k) return k == "Version" and VERSION or nil end, IsAddOnLoaded = function() return false end, GetAddOnInfo = function() return nil end }
GetAddOnMetadata = C_AddOns.GetAddOnMetadata
RAID_CLASS_COLORS = {}
for k, v in pairs({ WARRIOR = "c69b6d", PALADIN = "f48cba", HUNTER = "aad372", ROGUE = "fff468", PRIEST = "ffffff", SHAMAN = "0070dd", MAGE = "3fc7eb", WARLOCK = "8788ee", DRUID = "ff7c0a" }) do
    RAID_CLASS_COLORS[k] = { r = tonumber(v:sub(1, 2), 16) / 255, g = tonumber(v:sub(3, 4), 16) / 255, b = tonumber(v:sub(5, 6), 16) / 255, colorStr = "ff" .. v }
end
ITEM_QUALITY_COLORS = { [0] = { r = 0.62, g = 0.62, b = 0.62 }, { r = 1, g = 1, b = 1 }, { r = 0.12, g = 1, b = 0 }, { r = 0, g = 0.44, b = 0.87 }, { r = 0.64, g = 0.21, b = 0.93 } }

-- widgets under a frame that a test accepts, in creation order
function FindAll(f, test, out)
    out = out or {}
    if test(f) then out[#out + 1] = f end
    for _, c in ipairs(f._children) do FindAll(c, test, out) end
    return out
end
-- presses the button that carries this text
function Press(root, label)
    local l = FindAll(root, function(f)
        if f._kind ~= "Button" or not f:IsVisible() then return false end
        for _, r in ipairs(f._regions) do if r._kind == "FontString" and r._text == label then return true end end
        return false
    end)
    if not l[1] then error("no button: " .. label) end
    l[1]:Click()
end
function Login(addon)
    Fire("ADDON_LOADED", addon); Fire("PLAYER_LOGIN"); Fire("PLAYER_ENTERING_WORLD"); Advance(6); Settle()
end

-- the raid icons' sheet, four by two
function SetRaidTargetIconTexture(tex, i)
    i = i - 1
    tex:SetTexCoord((i % 4) * 0.25, (i % 4) * 0.25 + 0.25, math.floor(i / 4) * 0.25, math.floor(i / 4) * 0.25 + 0.25)
end
function GetQuestDifficultyColor(level)
    local d = level - UnitLevel("player")
    if d >= 5 then return { r = 1, g = 0.1, b = 0.1 } elseif d >= 3 then return { r = 1, g = 0.5, b = 0.25 }
    elseif d >= -2 then return { r = 1, g = 1, b = 0 } elseif d >= -7 then return { r = 0.25, g = 0.75, b = 0.25 } end
    return { r = 0.5, g = 0.5, b = 0.5 }
end
-- the chat lines printed since `from`, in the game's chat font, on a plain dark box (the box is ours, the lines are the addon's)
function ChatBox(from, width)
    local f = CreateFrame("Frame", nil, UIParent); f:SetPoint("CENTER")
    local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0, 0, 0, 0.55)
    local y = -8
    for i = from, #PRINTED do
        local t = f:CreateFontString(nil, "OVERLAY"); t:SetFont("Fonts\\ARIALN.TTF", 14, ""); t:SetJustifyH("LEFT")
        t:SetPoint("TOPLEFT", 10, y); t:SetWidth(width - 20); t:SetText(PRINTED[i])
        y = y - t:GetStringHeight() - 4
    end
    f:SetSize(width, -y + 4)
    return f
end
