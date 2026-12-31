-- Free Bags - settings shipped with the addon (Decard's choices). Used only for a new profile.

local ADDON, ns = ...

ns.DEFAULTS = {
    enabled = true,          -- take over the game's bag windows (off: the game's bags, Free Bags stays quiet)
    columns = 12,
    slotSize = 36,
    spacing = 4,
    scale = 1,
    qualityBorders = true,   -- border in the item's quality colour (from borderQuality and better)
    itemLevel = true,        -- item level on weapons and armour (0.3.1: not on other items)
    junkDim = true,          -- grey items dimmed
    newGlow = true,          -- glow on items you just got, until you hover them
    pos = nil,               -- { corner, x, y } offset of the window's corner from the screen's same corner; nil = bottom right

    -- 0.3: window
    anchor = "BOTTOMRIGHT",  -- the corner that stays put when the window grows (more items, more columns)
    locked = false,          -- no dragging
    bgAlpha = 0.97,
    padding = 10,
    showTitle = true,
    showSort = true,
    showJunk = true,
    showBagBar = true,       -- 0.3.1: your bag slots in a band under the title (hover a bag: its slots stand out)
    splitReagent = true,     -- 0.3.1: the reagent bag's slots in a group of their own
    showKeyring = false,     -- 0.3.1: the keyring's slots under the bags
    categories = false,      -- 0.4.0: items in groups (new, quest, equipment, consumables, trade goods, other, junk)
    newFirst = true,         -- 0.4.0: with categories, the items you just got in a "New" group first, until the bags close
    showFree = true,
    showMoney = true,
    -- 0.3: slots
    reverse = false,         -- last bag first
    splitBags = false,       -- each bag starts a new row
    hideEmpty = false,       -- empty slots hidden (one kept, to drop items on)
    emptyAlpha = 0.05,       -- empty slot background
    borderQuality = 2,       -- 1 = white and better, 2 = green, 3 = blue, 4 = purple
    levelQuality = 1,        -- item level from this quality
    levelPos = "TOPLEFT",    -- TOPLEFT | TOPRIGHT | BOTTOMLEFT | CENTER
    levelSize = 11,
    countSize = 12,
    font = "ARIALN",
    junkAlpha = 0.55,
    searchAlpha = 0.2,
    -- 0.3: bank and vendor
    bank = true,             -- our own bank window (the game's one is kept out of sight while the bank is open)
    bankColumns = 14,
    bankCategories = false,  -- 0.8.0: the bank's items in groups, apart from the bags' own switch
    bankPos = nil,
    sellJunk = false,        -- sell grey items when a vendor opens
    altsSnapshot = true,     -- 0.5.1: this character's bags and bank are kept (item IDs and counts) for the Alts window
    previewWithOptions = true, -- the bags open beside the options: a live preview with your own items
}
