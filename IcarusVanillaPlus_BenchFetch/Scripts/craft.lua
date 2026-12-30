-- The game's Craft button, at a bench or in the player's own crafting screen: whether it can be used,
-- switching it on while the missing materials are in nearby boxes, and pressing it once they have
-- arrived.

local UI = require("ui")

local Craft = { log = function(_) end }

-- For each screen: its Craft button, what the game runs when that is clicked, and the recipe it
-- would craft. The recipe is handed on as the game's own struct, never as a copy.
local BENCH = {
    button = function(screen) return screen.CraftButton2 end,
    event = "BndEvt__CraftButton2_K2Node_ComponentBoundEvent_6_Clicked__DelegateSignature",
    recipe = function(screen) return screen:GetCraftingPreview().UMG_RecipeElement.ProcessorRecipe end,
}
local PLAYER = {
    button = function(screen) return screen.CraftButton end,
    event = "BndEvt__UMG_BasicButton_K2Node_ComponentBoundEvent_0_Clicked__DelegateSignature",
    recipe = function(screen) return screen.Recipe end,
}
local function partsOf(open) return open.onPlayer and PLAYER or BENCH end

-- The name of the recipe on the screen, or nil.
function Craft.recipeName(open)
    local ok, name = pcall(function() return partsOf(open).recipe(open.screen).RowName:ToString() end)
    return ok and name ~= "None" and name or nil
end

-- True when the game itself can craft the recipe with what the player and the bench hold.
function Craft.possible(open)
    local screen, out = open.screen, {}
    if screen.QueueFull then return false end
    screen:CanQueueItem(partsOf(open).recipe(screen), out)
    return out.Craftable == true
end

-- True when nothing but materials keeps the bench from crafting: there is room in the queue, and
-- water, fuel and the container to fill are there if the recipe needs them.
function Craft.onlyLacksMaterials(open)
    local screen, grid = open.screen, open.grid
    if screen.QueueFull then return false end
    if not open.onPlayer then       -- only benches fill containers
        local out = {}
        screen:IsContainerValid(BENCH.recipe(screen), out)
        if not out.Valid then return false end
    end
    for i = 0, grid:GetChildrenCount() - 1 do
        local w = grid:GetChildAt(i)
        if UI.valid(w) and w:GetClass():GetFName():ToString() == "UMG_RecipeInputResource_C" and not w.Output then
            local check = {}
            w:CheckElement(check)
            if not check.bCanSatisfy then return false end
        end
    end
    return true
end

-- Crafts, exactly as a click on the button does.
function Craft.press(open)
    local parts, screen = partsOf(open), open.screen
    screen[parts.event](screen, parts.button(screen))
end

-- Lies over the Craft button and takes its clicks, so the materials can be fetched first.
local function addCover(open)
    local button = partsOf(open).button(open.screen)
    -- At a bench the button lies in an overlay. In the player's screen it doesn't, but it has one inside.
    local tree = open.onPlayer and button.WidgetTree or open.screen.WidgetTree
    local overlay = open.onPlayer and button.HighlightFlagOverlay or button:GetParent()
    local widget, cover = UI.cover(tree)
    local slot = overlay:AddChildToOverlay(widget)
    slot:SetHorizontalAlignment(UI.STRETCH)
    slot:SetVerticalAlignment(UI.STRETCH)
    open.panel.cover = cover
end

-- The game's own switch of a button.
local SWITCH = "/Game/UI/Components/UMG_ButtonBase.UMG_ButtonBase_C:SetDisabled"

local hooked, tries = false, 0
local ours = nil                -- path of the Craft button while it has to stay on
local switching = false         -- the switch under way is ours

local function setDisabled(button, off)
    switching = true
    local ok, err = pcall(function() button:SetDisabled(off) end)
    switching = false
    if not ok then error(err, 0) end
end

-- The game looks at the recipe about once a second and switches the button off, because materials
-- are missing. It goes back on right after that, in the same frame, so it doesn't blink.
local function keepOn()
    if hooked or tries >= 3 then return end
    tries = tries + 1           -- looking for something that isn't there is slow
    if not UI.find(SWITCH) then Craft.log("the game's switch of a button is not there"); return end
    hooked = true
    RegisterHook(SWITCH, function(context)
        if switching or not ours then return end
        local ok, err = pcall(function()
            local button = context:get()
            if UI.pathOf(button) == ours and not button.ImageButton:GetIsEnabled() then setDisabled(button, false) end
        end)
        if not ok then ours = nil; Craft.log("cannot keep the button on: " .. tostring(err)) end
    end)
    Craft.log("keeping the Craft button from blinking")
end

-- Call when the window has closed.
function Craft.forget() ours = nil end

-- on: the button can be used and its clicks are ours. Call every frame. possible: from Craft.possible.
function Craft.take(open, on, possible)
    local button, panel = partsOf(open).button(open.screen), open.panel
    if not on and not panel.taken then ours = nil; return end
    if on and not (panel.cover and UI.find(panel.cover.cb)) then addCover(open) end
    local cover = UI.find(panel.cover.cb)
    if not cover then panel.taken, ours = false, nil; return end
    ours = on and UI.pathOf(button) or nil
    if on then keepOn() end
    if on ~= panel.taken then
        panel.taken = on
        cover:SetIsChecked(false)
        cover:SetVisibility(on and UI.VISIBLE or UI.COLLAPSED)
        if not on and not possible then setDisabled(button, true) end
    end
    if on and not button.ImageButton:GetIsEnabled() then setDisabled(button, false) end
end

-- True once for each click on the Craft button while it is ours. Call every frame.
function Craft.clicked(open)
    local panel = open.panel
    if not panel.taken then return false end
    UI.paintCover(panel.cover)
    return UI.clicked(panel.cover)
end

return Craft
