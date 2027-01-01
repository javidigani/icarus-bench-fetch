-- The game's list of recipes: full color, and listed under "Craftable", also for recipes whose
-- materials are in nearby boxes. The game already does both for what the player and the bench hold.
-- Each recipe in the list keeps whether it can be crafted, and that is all this changes.

local UI = require("ui")
local Contents = require("contents")
local Items = require("items")
local Nearby = require("nearby")
local Queue = require("queue")
local Tiles = require("tiles")

local Recipes = { log = function(_) end }

local PER_FRAME = 20            -- how many recipes to look at in one frame
local AGAIN_SECONDS = 2         -- how long to wait before looking at all of them again
local ENTRY = "UMG_RecipeElement_C"

-- The game's own mark of one recipe. It runs for all of them whenever materials change, and right
-- after that the game filters the list by it.
local MARK = "/Game/UI/Components/UMG_RecipeElement.UMG_RecipeElement_C:SetState"

local RESOURCE = "UMG_RecipeInputResource_C"
local RESOURCE_PATH = "/Game/UI/Components/UMG_RecipeInputResource." .. RESOURCE

-- What is known about each recipe in the list, by the address of its widget:
-- { name, own, covered, marked }. own: what the game says. covered: with nearby boxes
-- there is enough. marked: it shows as craftable because of us. The player's own list stays in the game while
-- it is closed, so what was marked there is remembered.
local player, bench, benchGrid = {}, {}, nil
local known, active = nil, false        -- the entries of the open list, and whether boxes are used
local sweep = nil               -- a look at all recipes under way: { at, held, used, enough, marks }
local nextSweep, lastTotals = 0, nil
local changed = false           -- the game has to filter the list again
local described = nil
local told = nil                -- what the tooltips were last painted with, as text
local costs = {}                -- by recipe: what the game itself asked for, see Recipes.learn
local setting, broken = false, false

local function mark(entry, widget, on)
    setting = true
    local ok, err = pcall(function() widget:SetState(on) end)
    setting = false
    if not ok then error(err, 0) end
    entry.marked = on or nil
end

local function stop(err)
    broken = true
    Recipes.log("the list of recipes stays as the game shows it: error " .. tostring(err))
end

local hooked, tries = false, 0

-- The mark goes back on right after the game took it off, before the game filters the list, so
-- nothing blinks or jumps.
local function keepMarks()
    if hooked or tries >= 3 then return end
    tries = tries + 1           -- looking for something that isn't there is slow
    if not UI.find(MARK) then Recipes.log("the game's mark of a recipe is not there"); return end
    hooked = true
    RegisterHook(MARK, function(context)
        if setting or broken then return end
        local ok, err = pcall(function()
            local widget = context:get()
            local address = widget:GetAddress()
            local entry = known and known[address]
            local open = entry ~= nil
            entry = entry or player[address]
            if not entry then return end
            entry.own, entry.marked = widget.Valid, nil
            if open and active and entry.covered and not entry.own then mark(entry, widget, true) end
        end)
        if not ok then stop(err) end
    end)
    Recipes.log("marking recipes that nearby boxes have the materials for")
end

-- Remembers what one craft takes, from the tiles of the recipe on screen. Talents make some things
-- cheaper than the game's table of recipes says.
function Recipes.learn(name, ingredients)
    if not name or not ingredients[1] then return end
    local list = {}
    for _, g in ipairs(ingredients) do list[g.key] = g.each end
    costs[name] = list
end

-- What the player and the bench hold: { [ingredient key] = amount }, less what the queue needs.
local function holdings(open, character, reserved)
    local seen, held = {}, {}
    local function add(inventory)
        if not UI.valid(inventory) or seen[UI.pathOf(inventory)] then return end
        seen[UI.pathOf(inventory)] = true
        Nearby.add(inventory, held)
    end
    add(character.BackpackInventory)
    add(character.QuickbarInventory)
    if UI.valid(open.processing) then add(open.processing.Inventory) end
    for key, count in pairs(reserved) do held[key] = (held[key] or 0) - count end
    return held
end

-- Something to ask the game with whether there is enough water, biofuel and the like: one of its own
-- tiles, never shown.
local function probe(open, controller)
    local class = UI.find(RESOURCE_PATH)
    local library = class and UI.find("/Script/UMG.Default__WidgetBlueprintLibrary")
    local tile = library and library:Create(controller, class, controller)
    if not UI.valid(tile) then error("the game has no tile for it", 0) end
    tile.LinkedActor, tile.Multiplier = open.actor, 1
    return tile
end

local noProbe, checked = false, {}

local function hasResource(open, controller, resource)
    local key, enough = resource.type .. " " .. resource.units, sweep.enough
    if enough[key] == nil then
        local tile, check = probe(open, controller), {}
        tile.ResourceInput.Value = FName(resource.type)
        tile.RequiredResourceAmount = resource.units
        tile:CheckElement(check)
        enough[key] = check.bCanSatisfy == true
        if not checked[key] then checked[key] = true; Recipes.log("first check of " .. key .. ": " .. tostring(check.bCanSatisfy)) end
    end
    return enough[key]
end

-- True when nothing but materials would keep this recipe from being crafted.
local function onlyLacksMaterials(open, controller, widget, name)
    local other = Items.otherNeeds(name)
    if other.container then
        if open.onPlayer then return false end
        local out = {}
        open.screen:IsContainerValid(widget.ProcessorRecipe, out)
        if not out.Valid then return false end
    end
    if not other.resources[1] then return true end
    if noProbe then return false end
    local ok, enough = pcall(function()
        for _, resource in ipairs(other.resources) do
            if not hasResource(open, controller, resource) then return false end
        end
        return true
    end)
    if not ok then noProbe = true; Recipes.log("recipes with water or fuel stay as they are: " .. tostring(enough)) end
    return ok and enough
end

local function isCovered(open, controller, widget, name, own, held, nearby)
    local inputs = costs[name] or Items.inputs(name)
    if not next(inputs) then return false end
    for key, count in pairs(inputs) do
        if (held[key] or 0) + (nearby[key] or 0) < count then return false end
    end
    return own or onlyLacksMaterials(open, controller, widget, name)
end

local function lookAt(open, controller, widget, nearby)
    local address, name = widget:GetAddress(), widget.ProcessorRecipe.RowName:ToString()
    local entry = known[address]
    if not entry or entry.name ~= name then entry = { name = name }; known[address] = entry end
    sweep.used[address] = true
    for key in pairs(Items.inputs(name)) do Nearby.want(key) end
    local valid = widget.Valid
    if not valid then
        entry.own, entry.marked = false, nil
    elseif not entry.marked then
        entry.own = true
    end
    if not nearby then return end
    entry.covered = isCovered(open, controller, widget, name, entry.own, sweep.held, nearby)
    local want = active and entry.covered
    if not entry.own and want ~= valid then
        mark(entry, widget, want)
        changed = true
    end
    if want and not entry.own then sweep.marks = sweep.marks + 1 end
end

-- Hands the tooltips of the recipes what nearby boxes hold. The game paints a tooltip only when it is
-- told that materials have changed, so it has to hear about changes in the boxes too.
local function updateTooltips(list, nearby, reserved)
    Tiles.supply(nearby, reserved)
    local parts = {}
    for key, count in pairs(nearby or {}) do parts[#parts + 1] = key .. "=" .. count end
    for key, count in pairs(nearby and reserved or {}) do parts[#parts + 1] = key .. "-" .. count end
    table.sort(parts)
    local text = table.concat(parts, "|")
    if text ~= told then told = text; list:UpdateTrigger() end
end

local function update(open, controller, on, now)
    local list = open.screen.UMG_RecipeList
    local grid = UI.valid(list) and list.Grid or nil
    if not UI.valid(grid) then known = nil; return end
    local path = UI.pathOf(grid)
    if open.onPlayer then
        known = player
    else
        if path ~= benchGrid then benchGrid, bench = path, {} end
        known = bench
    end
    local nearby = Nearby.all()
    if on ~= active or nearby ~= lastTotals then
        active, lastTotals, nextSweep = on, nearby, 0
        sweep = nil
    end
    keepMarks()
    if not hooked then return end
    if not sweep then
        if now < nextSweep then return end
        local reserved = Queue.reserved(open.processing)
        sweep = { at = 0, used = {}, enough = {}, marks = 0, held = nearby and holdings(open, controller.Pawn, reserved) }
        updateTooltips(list, on and nearby or nil, reserved)
    end
    local count = grid:GetChildrenCount()
    for _ = 1, PER_FRAME do
        if sweep.at >= count then break end
        local widget = grid:GetChildAt(sweep.at)
        sweep.at = sweep.at + 1
        if UI.valid(widget) and widget:GetClass():GetFName():ToString() == ENTRY then
            lookAt(open, controller, widget, nearby)
        end
    end
    if sweep.at < count then return end
    for address in pairs(known) do if not sweep.used[address] then known[address] = nil end end
    if changed and list.ValidOnlyValue then list:Filter() end
    changed = false
    local summary = string.format("%d of %d recipes can be crafted only with nearby boxes", sweep.marks, count)
    if nearby and summary ~= described then described = summary; Recipes.log(summary) end
    sweep, nextSweep = nil, now + AGAIN_SECONDS
end

-- Call every frame while a bench or the player's crafting screen is open. on: whether nearby
-- boxes are used. The marks are only a help, so a problem with them must not stop the rest of the mod.
function Recipes.update(...)
    if broken then return end
    local ok, err = pcall(update, ...)
    if not ok then stop(err) end
end

-- Call when the window has closed. world: the game has loaded another one.
function Recipes.forget(world)
    known, sweep, nextSweep, lastTotals, changed, told = nil, nil, 0, nil, false, nil
    bench, benchGrid = {}, nil
    if world then player = {} end
end

return Recipes
