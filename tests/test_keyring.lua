-- Free Bags 0.6.2: the keyring always shows its first empty slot, and the next one appears when one fills.
local ns = NS
local pass, fail = 0, 0
local function eq(n, g, w)
    if g == w then pass = pass + 1
    else fail = fail + 1; io.write("FAIL " .. n .. "\n   got:  " .. tostring(g) .. "\n   want: " .. tostring(w) .. "\n") end
end
Enum = Enum or {}
Enum.BagIndex = Enum.BagIndex or {}
Enum.BagIndex.Keyring = -2
local KEYS = {}                       -- slot -> true when a key sits there
local CAP = 4                         -- the keyring's real capacity
C_Container = C_Container or {}
C_Container.GetContainerNumSlots = function(b) if b == 0 then return 2 elseif b == -2 then return CAP end return 0 end
C_Container.GetContainerNumFreeSlots = function() return 0 end
C_Container.GetContainerItemInfo = function(b, s)
    if b == -2 and KEYS[s] then return { itemID = 5, iconFileID = 1, stackCount = 1, hyperlink = "|cffffffff|Hitem:5|h[Key]|h|r", isLocked = false } end
    return nil
end
C_Item = C_Item or {}
C_Item.GetDetailedItemLevelInfo = function() return nil end
C_Item.GetItemInfoInstant = function() return nil end
C_Item.GetItemInfo = function() return nil end
-- record the item buttons the bags create (MakeSlot runs at load time, before the test body)
local made = {}
local realCreate = CreateFrame
CreateFrame = function(kind, ...)
    local f = realCreate(kind, ...)
    if kind == "ItemButton" then made[#made + 1] = f end
    return f
end
FIRE("ADDON_LOADED", "FreeBags"); FIRE("PLAYER_LOGIN")
ns.P().showKeyring = true
local function shownKeyring()
    local out = {}
    for _, btn in ipairs(made) do
        if btn.fbBag == -2 and btn._shown then out[#out + 1] = btn.fbSlot end
    end
    table.sort(out)
    return table.concat(out, ",")
end
ns.LayoutBags()
eq("empty keyring: first empty slot only", shownKeyring(), "1")
KEYS[2] = true; ns.LayoutBags()
eq("key in slot 2: the key and the first empty slot", shownKeyring(), "1,2")
KEYS[1] = true; ns.LayoutBags()
eq("slot 1 filled: the next empty one appears", shownKeyring(), "1,2,3")
KEYS[3] = true; KEYS[4] = true; ns.LayoutBags()
eq("full keyring: no empty slot beyond capacity", shownKeyring(), "1,2,3,4")
eq("no error", #(FreeBagsDB.errors or {}), 0)
io.write(string.format("keyring: %d passed, %d failed\n", pass, fail))
