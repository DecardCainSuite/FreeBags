-- Free Bags: the game's containers with made-up contents, then the scenes of the CurseForge gallery.

BackpackTokenFrame, UISpecialFrames, SlashCmdList = nil, UISpecialFrames or {}, SlashCmdList or {}
Enum = { BagIndex = { Bank = -1, Keyring = -2, Characterbanktab = -4, ReagentBag = 5 }, BankType = { Character = 0, Account = 2 },
         ItemClass = { Reagent = 5, Tradegoods = 7 } }
for k = 1, 9 do Enum.BagIndex["CharacterBankTab_" .. k] = 5 + k end

-- name, icon, quality, class (0 consumable, 2 weapon, 4 armour, 6 ammunition, 7 trade goods, 9 recipe, 12 quest, 13 key, 15 other), type, item level, slot
local ITEMS = {
    hearth = { "Hearthstone", "INV_Misc_Rune_01", 1, 15, "Miscellaneous" },
    heal = { "Healing Potion", "INV_Potion_51", 1, 0, "Consumable" }, lheal = { "Lesser Healing Potion", "INV_Potion_50", 1, 0, "Consumable" },
    mana = { "Mana Potion", "INV_Potion_72", 1, 0, "Consumable" }, agi = { "Elixir of Lesser Agility", "INV_Potion_92", 1, 0, "Consumable" },
    bandage = { "Heavy Wool Bandage", "INV_Misc_Bandage_17", 1, 0, "Consumable" }, meat = { "Haunch of Meat", "INV_Misc_Food_14", 1, 0, "Consumable" },
    bread = { "Mulgore Spice Bread", "INV_Misc_Food_16", 1, 0, "Consumable" }, cheese = { "Dwarven Mild", "INV_Misc_Food_15", 1, 0, "Consumable" },
    scroll = { "Scroll of Agility II", "INV_Scroll_02", 1, 0, "Consumable" },
    wool = { "Wool Cloth", "INV_Fabric_Wool_01", 1, 7, "Trade Goods" }, silk = { "Silk Cloth", "INV_Fabric_Silk_01", 1, 7, "Trade Goods" },
    linen = { "Linen Cloth", "INV_Fabric_Linen_01", 1, 7, "Trade Goods" }, leather = { "Medium Leather", "INV_Misc_LeatherScrap_05", 1, 7, "Trade Goods" },
    lleather = { "Light Leather", "INV_Misc_LeatherScrap_03", 1, 7, "Trade Goods" }, copper = { "Copper Ore", "INV_Ore_Copper_01", 1, 7, "Trade Goods" },
    tin = { "Tin Ore", "INV_Ore_Tin_01", 1, 7, "Trade Goods" }, bronze = { "Bronze Bar", "INV_Ingot_Bronze", 1, 7, "Trade Goods" },
    briar = { "Briarthorn", "INV_Misc_Root_01", 1, 7, "Trade Goods" }, silver = { "Silverleaf", "INV_Misc_Herb_10", 1, 7, "Trade Goods" },
    mage = { "Mageroyal", "INV_Jewelry_Talisman_03", 1, 7, "Trade Goods" }, feather = { "Light Feather", "INV_Feather_04", 1, 7, "Trade Goods" },
    moss = { "Moss Agate", "INV_Misc_Gem_Emerald_02", 2, 7, "Trade Goods" }, shadow = { "Shadowgem", "INV_Misc_Gem_Amethyst_01", 2, 7, "Trade Goods" },
    dust = { "Strange Dust", "INV_Enchant_DustStrange", 1, 7, "Trade Goods" }, recipe = { "Pattern: Hillman's Cloak", "INV_Scroll_03", 2, 9, "Recipe" },
    arrow = { "Razor Arrow", "INV_Ammo_Arrow_02", 1, 6, "Projectile" },
    bow = { "Heavy Recurve Bow", "INV_Weapon_Bow_07", 2, 2, "Weapon", 28, "INVTYPE_RANGED" }, sword = { "Cutlass of the Tiger", "INV_Sword_27", 2, 2, "Weapon", 26, "INVTYPE_WEAPON" },
    dagger = { "Prison Shank", "INV_Weapon_ShortBlade_05", 3, 2, "Weapon", 29, "INVTYPE_WEAPON" }, axe = { "Merciless Axe", "INV_Axe_03", 2, 2, "Weapon", 27, "INVTYPE_WEAPON" },
    boots = { "Scouting Boots", "INV_Boots_05", 2, 4, "Armor", 25, "INVTYPE_FEET" }, gloves = { "Hillman's Leather Gloves", "INV_Gauntlets_05", 2, 4, "Armor", 23, "INVTYPE_HAND" },
    chest = { "Tunic of Westfall", "INV_Chest_Leather_08", 3, 4, "Armor", 29, "INVTYPE_CHEST" }, belt = { "Deviate Scale Belt", "INV_Belt_15", 3, 4, "Armor", 23, "INVTYPE_WAIST" },
    cloak = { "Glowing Lizardscale Cloak", "INV_Misc_Cape_05", 2, 4, "Armor", 22, "INVTYPE_CLOAK" }, ring = { "Blood Ring", "INV_Jewelry_Ring_03", 2, 4, "Armor", 27, "INVTYPE_FINGER" },
    head = { "Holy Shroud", "INV_Helmet_30", 3, 4, "Armor", 31, "INVTYPE_HEAD" }, legs = { "Leggings of the Fang", "INV_Pants_02", 3, 4, "Armor", 23, "INVTYPE_LEGS" },
    shirt = { "White Linen Shirt", "INV_Shirt_White_01", 1, 4, "Armor", 1, "INVTYPE_BODY" },
    claw = { "Chipped Claw", "INV_Misc_MonsterClaw_03", 0, 15, "Junk" }, fang = { "Broken Fang", "INV_Misc_MonsterFang_01", 0, 15, "Junk" },
    bone = { "Splintered Bone", "INV_Misc_Bone_08", 0, 15, "Junk" }, scale = { "Cracked Scale", "INV_Misc_MonsterScales_03", 0, 15, "Junk" },
    letter = { "Sealed Report", "INV_Letter_05", 1, 12, "Quest" }, head2 = { "Marsh Beast Head", "INV_Misc_Head_Dragon_01", 1, 12, "Quest" }, vial = { "Filled Waterskin", "INV_Drink_06", 1, 12, "Quest" },
    rod = { "Strong Fishing Pole", "INV_Fishingpole_01", 1, 2, "Weapon", 10, "INVTYPE_2HWEAPON" }, horn = { "Horn of the Black Wolf", "INV_Misc_Horn_02", 1, 15, "Miscellaneous" },
    fish = { "Raw Bristle Whisker Catfish", "INV_Misc_Fish_02", 1, 7, "Trade Goods" }, spice = { "Hot Spices", "INV_Misc_Dust_02", 1, 7, "Trade Goods" },
    key1 = { "Workshop Key", "INV_Misc_Key_06", 2, 13, "Key" }, key2 = { "Scarlet Key", "INV_Misc_Key_01", 2, 13, "Key" }, key3 = { "Silver Skeleton Key", "INV_Misc_Key_03", 1, 13, "Key" },
}
ICON_FILES = {}          -- the game names icons by file number
local byID, idOf, n = {}, {}, 0
local names = {}
for k in pairs(ITEMS) do names[#names + 1] = k end
table.sort(names)
for _, k in ipairs(names) do
    n = n + 1
    byID[n], idOf[k] = ITEMS[k], n
    ICON_FILES[n] = "Interface\\Icons\\" .. ITEMS[k][2]
end
local function Icon(path) n = n + 1; ICON_FILES[n] = path; return n end

-- a bag from text: "key key:count - -" ("-" = an empty slot); padded with empty slots up to its size
local function Bag(size, text)
    local b = { n = size, items = {} }
    local s = 0
    for w in text:gmatch("%S+") do
        s = s + 1
        local k, c = w:match("^(%w+):?(%d*)$")
        if k then assert(idOf[k], k); b.items[s] = { idOf[k], tonumber(c) or 1 } end
    end
    return b
end
BAGS = {
    [0] = Bag(16, "hearth heal:5 lheal:3 mana:4 bandage:12 meat:20 bread:14 agi:2 scroll:2 letter vial head2 dagger boots - -"),
    [1] = Bag(12, "wool:20 wool:7 silk:20 silk:11 leather:20 leather:16 lleather:9 copper:20 tin:12 moss:2 shadow - "),
    [2] = Bag(12, "chest gloves ring sword cloak recipe horn claw:3 fang:4 bone:5 scale:2 -"),
    [3] = Bag(10, "belt axe rod feather:8 - - - - - -"),
    [4] = Bag(14, "arrow:200 arrow:200 arrow:200 arrow:200 arrow:200 arrow:200 arrow:200 arrow:146 - - - - - -"),
    [5] = Bag(12, "briar:20 briar:6 silver:20 mage:11 bronze:8 dust:5 spice:3 fish:4 - - - -"),
    [-2] = Bag(12, "key1 key2 key3"),
}
local BANK = {
    [6] = Bag(24, "bow head legs axe sword belt wool:20 wool:20 wool:20 linen:20 linen:20 linen:20 silk:20 silk:20 heal:5 heal:5 mana:5 mana:5 agi:5 agi:3 recipe rod horn -"),
    [7] = Bag(12, "copper:20 copper:20 copper:20 tin:20 tin:20 bronze:20 bronze:14 moss:5 shadow:4 dust:10 dust:6 -"),
    [8] = Bag(12, "leather:20 leather:20 leather:20 lleather:20 lleather:20 feather:20 briar:20 mage:20 silver:20 - - -"),
}
local BAG_NAMES = { [0] = "Backpack", "Green Silk Pack", "Green Silk Pack", "Wool Bag", "Medium Quiver", "Herb Pouch" }
local BAG_ICONS = { Icon("Interface\\Icons\\INV_Misc_Bag_10_Green"), Icon("Interface\\Icons\\INV_Misc_Bag_10_Green"), Icon("Interface\\Icons\\INV_Misc_Bag_10"),
                    Icon("Interface\\Icons\\INV_Misc_Quiver_08"), Icon("Interface\\Icons\\INV_Misc_Bag_12") }
local BANK_ICON = Icon("Interface\\Icons\\INV_Misc_Bag_10_Blue")

local function Link(id) return "item:" .. id end
local function ID(x) return tonumber(x) or tonumber(tostring(x):match("item:(%d+)")) end
C_Container = {
    GetContainerNumSlots = function(b) return BAGS[b] and BAGS[b].n or 0 end,
    GetContainerItemInfo = function(b, s)
        local e = BAGS[b] and BAGS[b].items[s]
        if not e then return nil end
        return { itemID = e[1], stackCount = e[2], quality = byID[e[1]][3], iconFileID = e[1], hyperlink = Link(e[1]), isLocked = false, hasNoValue = false }
    end,
    GetContainerNumFreeSlots = function(b)
        local f = 0
        for s = 1, (BAGS[b] and BAGS[b].n or 0) do if not BAGS[b].items[s] then f = f + 1 end end
        return f, b == 4 and 1 or 0
    end,
    GetContainerItemQuestInfo = function(b, s) local e = BAGS[b].items[s]; return { isQuestItem = e and byID[e[1]][4] == 12 or false } end,
    GetBagName = function(b) return BAG_NAMES[b] end,
    ContainerIDToInventoryID = function(b) return b + 30 end,
    SortBags = function() end, SortBank = function() end,
}
C_Item = {
    GetItemInfo = function(x)
        local i = byID[ID(x)]
        return i[1], Link(ID(x)), i[3], i[6], 1, i[5], i[5], 20, i[7] or "INVTYPE_NON_EQUIP_IGNORE", ID(x), 85, i[4]
    end,
    GetItemInfoInstant = function(x) local i = byID[ID(x)]; return ID(x), i[5], i[5], i[7] or "INVTYPE_NON_EQUIP_IGNORE", ID(x), i[4] end,
    GetDetailedItemLevelInfo = function(x) return byID[ID(x)][6] end,
    DoesItemExist = function(loc) return loc[2] == 2 or loc[2] == 3 end,
    GetItemIcon = function() return BANK_ICON end,
}
ItemLocation = { CreateFromBagAndSlot = function(_, b, s) return { b, s } end }
C_Bank = {
    FetchNumPurchasedBankTabs = function() return 3 end, CanPurchaseBankTab = function() return true end,
    FetchNextPurchasableBankTabData = function() return { tabCost = 100000 } end,
}
C_MerchantFrame = {}
function GetInventoryItemTexture(_, inv) return BAG_ICONS[inv - 30] end
function GetInventoryItemID() return nil end
for _, k in ipairs({ "ToggleAllBags", "ToggleBackpack", "ToggleBag", "OpenAllBags", "CloseAllBags" }) do _G[k] = function() end end

-- the other characters: the same snapshot format as the addon writes when their windows close
local function Snapshot(name, class, t, bags, bank, keys)
    local function pack(list)
        local out = {}
        for i, b in ipairs(list) do
            local c = { id = i, n = b.n, items = {} }
            for s, e in pairs(b.items) do c.items[s] = { b = i, s = s, id = e[1], n = e[2], q = byID[e[1]][3], t = e[1], l = Link(e[1]) } end
            out[i] = c
        end
        return out
    end
    return { name = name, class = class, v = 2, at = { bags = t, bank = t - 90000, keys = t },
             slots = { bags = pack(bags), bank = bank and pack(bank), keys = keys and pack(keys) } }
end
FreeBagsDB = { chars = {
    ["Brannok Stonehand"] = Snapshot("Brannok Stonehand", "WARRIOR", 1798048920,
        { Bag(16, "hearth heal:4 bandage:20 cheese:20 bread:9 sword head chest ring linen:20 linen:13 copper:20 copper:20 tin:9 key3 -"), Bag(12, "wool:20 silk:5 bronze:20 bronze:3 claw:2 bone:4 moss - - - - -"), Bag(10, "axe boots gloves - - - - - - -") },
        { Bag(24, "copper:20 copper:20 copper:20 tin:20 tin:20 bronze:20 linen:20 linen:20 wool:20 wool:20 shadow:6 moss:3 dust:9 recipe legs belt cloak rod heal:5 heal:5 - - - -"), Bag(12, "leather:20 leather:8 lleather:20 feather:14 fish:6 spice:7 briar:12 silver:20 mage:5 - - -") }, { Bag(12, "key1 key3") }),
    ["Elowen Dawnwhisper"] = Snapshot("Elowen Dawnwhisper", "PRIEST", 1797962400, { Bag(16, "hearth mana:5 mana:5 cheese:20 linen:20 dust:12 dagger") }),
    ["Sylwen Moonbrook"] = Snapshot("Sylwen Moonbrook", "DRUID", 1797876000, { Bag(16, "hearth briar:20 mage:20 silver:20") }),
} }

local function Set(k, v) ns.P()[k] = v; ns.Changed(); Advance(0.2) end
local function NewItems()          -- three items looted since login: they glow
    BAGS[0].items[15] = { idOf.legs, 1 }
    BAGS[3].items[5] = { idOf.linen, 6 }
    BAGS[3].items[6] = { idOf.cheese, 5 }
end

SCENES = {
    { "bags", function() NewItems(); ns.P().columns = 12; ns.ToggleBags(true); return FreeBagsFrame end },
    { "search", function()
        local s = FreeBagsFrame.search
        s:SetText("cloth"); RunScript(s, "OnTextChanged", true)
        return FreeBagsFrame
    end },
    { "special", function()
        local s = FreeBagsFrame.search
        s:SetText(""); RunScript(s, "OnTextChanged", true)
        Set("showKeyring", true)
        local empty = FindAll(FreeBagsFrame, function(f) return f.fbBag == 4 and f.fbSlot == 10 end)[1]
        RunScript(empty, "OnEnter")
        return FreeBagsFrame, GameTooltip
    end },
    { "bank", function()
        GameTooltip:Hide(); Set("showKeyring", false); Set("bankCategories", true)
        for k, b in pairs(BANK) do BAGS[k] = b end
        local w = FreeBagsFrame
        ns.P().bankPos = { corner = "TOPLEFT", x = math.floor(w:GetLeft() - 588), y = math.floor(w:GetTop() - SCREEN_H) }   -- dragged beside the bags
        FreeBagsBankFrame:SetSize(576, 300)
        Fire("BANKFRAME_OPENED"); Advance(0.2)
        return FreeBagsFrame, FreeBagsBankFrame
    end },
    { "alts", function()
        Fire("BANKFRAME_CLOSED"); FreeBagsFrame:Hide()
        ns.ToggleAlts()
        return FreeBagsAltsFrame
    end },
    { "options", function() FreeBagsAltsFrame:Hide(); ns.Toggle(); Advance(0.2); return FreeBagsOptions end },
    { "groups", function()
        FreeBagsOptions:Hide(); Set("columns", 18); Set("categories", true); ns.ShowBags(); Advance(0.2)
        return FreeBagsFrame
    end },
}
