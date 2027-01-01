-- The game's own ingredient tiles: purple while the player lacks the ingredient but nearby boxes
-- hold enough of it, green while the recipe is being crafted. White numbers are easy to read on
-- purple. The first number of an ingredient counts what is in nearby boxes too. The tooltips of the
-- list of recipes show both in the same way.

local UI = require("ui")

local Tiles = { log = function(_) end }

local PURPLE = { R = 0.19, G = 0.06, B = 0.42, A = 1.0 }            -- behind the number
local REPAIR_RED = { R = 0.984, G = 0.075, B = 0.035, A = 1.0 }     -- the repair list's own red

-- The purple frame is the one the game draws around exotic items in an inventory. It fills its
-- whole square, while the frames of the tiles have a free edge around them, so it is drawn smaller.
local FRAME = "M_ItemSlot_Exotic"
local FRAME_PATH = "/Game/Assets/2DArt/UI/Inventory/" .. FRAME .. "." .. FRAME
local FRAME_SCALE = 116 / 140

local loaded = false            -- the game may drop the frame again after a window has closed

local function frame()
    if not loaded then loaded = true; LoadAsset(FRAME_PATH) end
    local found = UI.find(FRAME_PATH)
    if not found then LoadAsset(FRAME_PATH); found = UI.find(FRAME_PATH) end
    return found or error("the game has no such frame")
end

local GREEN_STATE, GREEN_IMAGE = 2, "Slot_Valid"     -- the game's own look for "enough"

-- The game's own paint of one tile. It runs whenever the materials change.
local PAINT = "/Game/UI/Components/UMG_RecipeElementBase.UMG_RecipeElementBase_C:UpdateStateRecipe"

local function imageOf(tile)
    local image = tile.BackgroundImage.Brush.ResourceObject
    return UI.valid(image) and image:GetFName():ToString() or ""
end

local function scale(tile, size) tile.BackgroundImage:SetRenderScale({ X = size, Y = size }) end

-- look: "purple", "green", or nil for the game's own.
local function paint(tile, look)
    if look == "purple" then
        if imageOf(tile) == FRAME then return end
        tile.BackgroundImage:SetBrushFromMaterial(frame())
        scale(tile, FRAME_SCALE)
        tile.UMG_RecipeItemAmount.Border_132:SetBrushColor(PURPLE)
    elseif look == "green" then
        if imageOf(tile) == GREEN_IMAGE then return end
        scale(tile, 1)
        tile:UpdateStateRecipe(true, GREEN_STATE)
    else
        scale(tile, 1)
        tile:UpdateStateRecipe(false, 0)        -- the game picks the look
    end
end

local function paintRepair(tile, look, before)
    if look ~= before then tile.Selectable:SetBrushColor(look and PURPLE or REPAIR_RED) end
end

-- The same in a recipe's tooltip.
local TOOLTIP_ITEM, TOOLTIP_KIND = "UMG_RecipeToolTipElementItem_C", "UMG_RecipeToolTipElementQuery_C"

-- What a tile of a recipe asks for: its key, "item" or "kind", the row's name, and the game's own
-- input with the amount. Nil for anything else, such as water or what the recipe makes.
function Tiles.ingredient(tile)
    local class = tile:GetClass():GetFName():ToString()
    local input, what, name
    if class == "UMG_RecipeInputItem_C" or class == TOOLTIP_ITEM then
        input, what = tile.ItemInput, "item"
        name = input.Element.RowName:ToString()
    elseif class == "UMG_RecipeInputQuery_C" or class == TOOLTIP_KIND then
        input, what = tile.QueryInput, "kind"
        name = input.Query.RowName:ToString()
    end
    if not input or tile.Output or name == "None" then return nil end
    return what .. " " .. name, what, name, input
end

-- The first number of a tile, such as the 30 of 30/2: what the player can use. reserved: what the
-- queue still needs, which the game's own amount includes. Never less than the game's own amount, so
-- that the number fits the colour.
local function usable(tile, nearby, reserved)
    local has = tile.CurrentAmount
    return math.max(has, has + nearby - reserved)
end

-- This only changes the text. The amounts to fetch are worked out from the tile's CurrentAmount, which
-- stays the game's.
local function write(tile, input, number)
    local need = input.Count * math.max(1, tile.Multiplier)
    tile.UMG_RecipeItemAmount.Count:SetText(FText(number .. "/" .. need))
end

-- The open recipe: { grid, looks, painted, numbers, written }. looks and numbers by ingredient key,
-- written: the number on each tile that isn't the game's own, by path.
local shown = nil
local painting = false          -- the paint under way is ours
local supply = nil              -- for the tooltips: { nearby, reserved }, see Tiles.supply

local function lookFor(g, nearby, repair, making)
    if making then return "green" end
    -- The repair list shows a material as missing also when only another one is short.
    return (repair or g.missing > 0) and nearby[g.key] >= g.missing and "purple" or nil
end

-- The numbers. They stay as they are while materials are on their way, because those would count twice.
local function updateNumbers(ingredients, nearby, on, open, making, moving, numbers, written)
    if open.repairBench then return end
    for _, g in ipairs(ingredients) do
        for _, path in ipairs(g.tiles) do
            local old = written[path]
            local tile = (on or old) and UI.find(path)
            local input = tile and select(4, Tiles.ingredient(tile))
            if input then
                local number = nil
                if on and nearby and nearby[g.key] and not moving then
                    number = usable(tile, nearby[g.key], making and 0 or g.reserved)
                elseif on then
                    number = numbers[g.key]
                end
                if number ~= old then write(tile, input, number or tile.CurrentAmount) end
                shown.numbers[g.key], shown.written[path] = number, number
            end
        end
    end
end

local function update(painted, ingredients, nearby, on, open, making, moving)
    local repair = open.repairBench ~= nil
    local grid = open.grid and UI.pathOf(open.grid) or nil
    local before, looks, wanted, there = shown and shown.grid == grid and shown.looks or {}, {}, {}, {}
    for _, g in ipairs(ingredients) do
        local look
        if on and (making or nearby and nearby[g.key]) then
            look = lookFor(g, nearby, repair, making)
        elseif on then
            look = before[g.key]                -- still counting
        end
        looks[g.key] = look
        for _, path in ipairs(g.tiles) do wanted[path], there[path] = look, true end
    end
    local same = shown and shown.grid == grid
    local numbers, written = same and shown.numbers or {}, same and shown.written or {}
    shown = { grid = grid, looks = looks, painted = painted, numbers = {}, written = {} }
    for path, look in pairs(painted) do
        if not wanted[path] and ingredients[1] then
            local tile = there[path] and UI.find(path)      -- the game may have deleted the others
            painted[path], written[path] = nil, nil         -- the game writes its own number, too
            if tile and repair then paintRepair(tile, nil, look) elseif tile then paint(tile, nil) end
        end
    end
    for path, look in pairs(wanted) do
        local tile = UI.find(path)
        if tile then
            if repair then paintRepair(tile, look, painted[path]) else paint(tile, look) end
            painted[path] = look
        end
    end
    updateNumbers(ingredients, nearby, on, open, making, moving, numbers, written)
end

local broken = false

-- An ingredient in a tooltip, right after the game painted it: purple when nearby boxes hold the rest.
local function paintTooltip(tile)
    local key, _, _, input = Tiles.ingredient(tile)
    if not key then return end
    local nearby, reserved = supply.nearby[key] or 0, supply.reserved[key] or 0
    write(tile, input, usable(tile, nearby, reserved))
    local missing = input.Count * math.max(1, tile.Multiplier) + reserved - tile.CurrentAmount
    if missing > 0 and nearby >= missing then
        tile.UMG_RecipeItemAmount.Border_132:SetBrushColor(PURPLE)
    end
end

local hooked, tries = false, 0

-- The game paints a tile again on every change of the materials, once for each item that is
-- crafted. Ours goes back on right after that, in the same frame, so the tiles don't flicker.
local function keepLooks()
    if hooked or tries >= 3 or not (supply or shown and shown.grid and (next(shown.looks) or next(shown.numbers))) then return end
    tries = tries + 1           -- looking for something that isn't there is slow
    if not UI.find(PAINT) then Tiles.log("the game's paint of a tile is not there"); return end
    hooked = true
    RegisterHook(PAINT, function(context)
        if painting or broken or not (supply or shown and shown.grid) then return end
        painting = true
        local ok, err = pcall(function()
            local tile = context:get()
            local class = tile:GetClass():GetFName():ToString()
            if class == TOOLTIP_ITEM or class == TOOLTIP_KIND then
                if supply then paintTooltip(tile) end
                return
            end
            if not (shown and shown.grid) then return end
            local grid = tile:GetParent()
            if not UI.valid(grid) or UI.pathOf(grid) ~= shown.grid then return end
            local key, _, _, input = Tiles.ingredient(tile)
            if not key then return end
            if shown.numbers[key] then
                write(tile, input, shown.numbers[key])
                shown.written[UI.pathOf(tile)] = shown.numbers[key]
            end
            local look = shown.looks[key]
            if look then
                paint(tile, look)
                shown.painted[UI.pathOf(tile)] = look
            end
        end)
        painting = false
        if not ok then broken = true; Tiles.log("no purple tiles: error " .. tostring(err)) end
    end)
    Tiles.log("keeping the tiles from flickering")
end

-- Call every frame while a window is open. painted: how each tile that isn't the game's own look
-- was painted, by path, kept by the caller. on: whether nearby boxes are used. making: the recipe
-- is being crafted, so its tiles stay green. moving: materials are being fetched. While boxes are
-- being counted, tiles stay as they are.
-- The colours are only a help, so a problem with them must not stop the rest of the mod.
function Tiles.update(...)
    if broken then return end
    painting = true
    local ok, err = pcall(update, ...)
    painting = false
    if ok then ok, err = pcall(keepLooks) end
    if not ok then broken = true; Tiles.log("no purple tiles: error " .. tostring(err)) end
end

-- For the tooltips of the list of recipes. nearby: what is in the boxes, by ingredient key, or nil
-- while boxes aren't used. reserved: what the queue still needs, from Queue.reserved.
function Tiles.supply(nearby, reserved) supply = nearby and { nearby = nearby, reserved = reserved } or nil end

-- Call when the window has closed.
function Tiles.forget() shown, loaded, supply = nil, false, nil end

return Tiles
