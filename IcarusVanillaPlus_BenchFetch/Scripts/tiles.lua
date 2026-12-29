-- The game's own ingredient tiles: purple while the player lacks the ingredient but nearby boxes
-- hold enough of it. White numbers are easy to read on purple.

local UI = require("ui")

local Tiles = { log = function(_) end }

local PURPLE = { R = 0.19, G = 0.06, B = 0.42, A = 1.0 }            -- behind the number
local REPAIR_RED = { R = 0.984, G = 0.075, B = 0.035, A = 1.0 }     -- the repair list's own red

-- The purple frame is the one the game draws around exotic items in an inventory. It fills its
-- whole square, while the frames of the tiles have a free edge around them, so it is drawn smaller.
local FRAME = "M_ItemSlot_Exotic"
local FRAME_PATH = "/Game/Assets/2DArt/UI/Inventory/" .. FRAME .. "." .. FRAME
local FRAME_SCALE = 116 / 140

local function frame()
    if not UI.find(FRAME_PATH) then LoadAsset(FRAME_PATH) end
    return UI.find(FRAME_PATH) or error("the game has no such frame")
end

-- The game paints a recipe's tiles again whenever the materials change, so look each time.
local function isPurple(tile)
    local image = tile.BackgroundImage.Brush.ResourceObject
    return UI.valid(image) and image:GetFName():ToString() == FRAME
end

local function scale(tile, size) tile.BackgroundImage:SetRenderScale({ X = size, Y = size }) end

local function paint(tile, repair, purple, before)
    if repair then
        if purple ~= before then tile.Selectable:SetBrushColor(purple and PURPLE or REPAIR_RED) end
    elseif not purple then
        scale(tile, 1)
        if isPurple(tile) then tile:UpdateStateRecipe(false, 0) end     -- the game picks the look
    elseif not isPurple(tile) then
        tile.BackgroundImage:SetBrushFromMaterial(frame())
        scale(tile, FRAME_SCALE)
        tile.UMG_RecipeItemAmount.Border_132:SetBrushColor(PURPLE)
    end
end

local function covered(g, nearby, repair)
    -- The repair list shows a material as missing also when only another one is short.
    return (repair or g.missing > 0) and nearby[g.key] >= g.missing
end

local function update(painted, ingredients, nearby, on, repair)
    local wanted = {}
    for _, g in ipairs(ingredients) do
        local counting = not (nearby and nearby[g.key])
        for _, path in ipairs(g.tiles) do
            if on and counting then
                wanted[path] = painted[path]
            elseif on and covered(g, nearby, repair) then
                wanted[path] = true
            end
        end
    end
    for path in pairs(painted) do
        if not wanted[path] then
            local tile = UI.find(path)
            painted[path] = nil
            if tile then paint(tile, repair, false, true) end
        end
    end
    for path in pairs(wanted) do
        local tile = UI.find(path)
        if tile then
            paint(tile, repair, true, painted[path] == true)
            painted[path] = true
        end
    end
end

local broken = false

-- Call every frame. painted: the paths of the tiles that are purple now, kept by the caller.
-- on: whether nearby boxes are used. While they are being counted, tiles stay as they are.
-- The colours are only a help, so a problem with them must not stop the rest of the mod.
function Tiles.update(...)
    if broken then return end
    local ok, err = pcall(update, ...)
    if not ok then broken = true; Tiles.log("no purple tiles: error " .. tostring(err)) end
end

return Tiles
