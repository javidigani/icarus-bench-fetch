-- The game's Craft button: whether it can be used, switching it on while the missing materials
-- are in nearby boxes, and pressing it once they have arrived.

local UI = require("ui")

local Craft = { log = function(_) end }

-- What the game runs when its Craft button is clicked.
local EVENT = "BndEvt__CraftButton2_K2Node_ComponentBoundEvent_6_Clicked__DelegateSignature"

-- The recipe the Craft button would craft. Handed on as the game's own struct, never as a copy.
local function recipeOf(screen) return screen:GetCraftingPreview().UMG_RecipeElement.ProcessorRecipe end

-- True when the game itself can craft the recipe with what the player and the bench hold.
function Craft.possible(screen)
    if screen.QueueFull then return false end
    local out = {}
    screen:CanQueueItem(recipeOf(screen), out)
    return out.Craftable == true
end

-- True when nothing but materials keeps the bench from crafting: there is room in the queue, and
-- water, fuel and the container to fill are there if the recipe needs them.
function Craft.onlyLacksMaterials(screen)
    if screen.QueueFull then return false end
    local out, grid = {}, screen.RequiredElements
    screen:IsContainerValid(recipeOf(screen), out)
    if not out.Valid then return false end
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
function Craft.press(screen) screen[EVENT](screen, screen.CraftButton2) end

-- Lies over the Craft button and takes its clicks, so the materials can be fetched first.
local function addCover(screen, panel)
    local tree = screen.WidgetTree
    local widget, cover = UI.cover(tree)
    local slot = screen.CraftButton2:GetParent():AddChildToOverlay(widget)
    slot:SetHorizontalAlignment(UI.STRETCH)
    slot:SetVerticalAlignment(UI.STRETCH)
    panel.cover = cover
end

-- on: the button can be used and its clicks are ours. Call every frame, because the game
-- switches the button off again whenever it looks at the recipe. possible: from Craft.possible.
function Craft.take(open, on, possible)
    local screen, panel = open.screen, open.panel
    if not on and not panel.taken then return end
    if on and not (panel.cover and UI.find(panel.cover.cb)) then addCover(screen, panel) end
    local cover = UI.find(panel.cover.cb)
    if not cover then panel.taken = false; return end
    if on ~= panel.taken then
        panel.taken = on
        cover:SetIsChecked(false)
        cover:SetVisibility(on and UI.VISIBLE or UI.COLLAPSED)
        if not on and not possible then screen.CraftButton2:SetDisabled(true) end
    end
    if on and not screen.CraftButton2.ImageButton:GetIsEnabled() then screen.CraftButton2:SetDisabled(false) end
end

-- True once for each click on the Craft button while it is ours. Call every frame.
function Craft.clicked(open)
    local panel = open.panel
    if not panel.taken then return false end
    UI.paintCover(panel.cover)
    return UI.clicked(panel.cover)
end

return Craft
