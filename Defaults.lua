-- Free Bags - settings shipped with the addon (Decard's choices). Used only for a new profile.

local ADDON, ns = ...

ns.DEFAULTS = {
    enabled = true,          -- take over the game's bag windows (off: the game's bags, Free Bags stays quiet)
    columns = 12,
    slotSize = 36,
    spacing = 4,
    scale = 1,
    qualityBorders = true,   -- border in the item's quality colour (green and better)
    itemLevel = true,        -- item level on equipment
    junkDim = true,          -- grey items dimmed
    newGlow = true,          -- glow on items you just got, until you hover them
    pos = nil,               -- { x, y } centre offset; nil = bottom right
}
