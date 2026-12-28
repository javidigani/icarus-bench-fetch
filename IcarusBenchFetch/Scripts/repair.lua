-- The repair bench: reads what a repair still lacks from the game's own list, which it shows
-- after a click on one of the repair buttons, and takes over the list's OK button while the
-- missing materials are in nearby boxes. The game does the repairs.

local UI = require("ui")
local Contents = require("contents")

local Repair = { log = function(_) end }

Repair.LIST = "UMG_RepairBench_ConfirmRepair_C"     -- the list of repairs and materials
Repair.BENCH = "UMG_RepairBench_C"                  -- the window with the repair buttons

-- The repair buttons, and what the game runs when one is clicked: it makes the list again.
local EVENT = "BndEvt__UMG_RepairBench_%s_Clicked__DelegateSignature"
local BUTTONS = {
    RepairAll = EVENT:format("ButtonRepair_K2Node_ComponentBoundEvent_0"),
    RepairWorkshop = EVENT:format("RepairWorkshop_K2Node_ComponentBoundEvent_1"),
    RepairArmor = EVENT:format("RepairArmor_K2Node_ComponentBoundEvent_3"),
}

-- The window around the list, which the game uses for all its questions. The left button is OK.
local POPUP = "UMG_ConfirmationPopup_C"
local OK_EVENT = "BndEvt__OptionAButton_K2Node_ComponentBoundEvent_0_Clicked__DelegateSignature"
local GAP = 30                  -- free space on each side of its buttons

local pointed = nil             -- the repair button last pointed at, so the one that was clicked

function Repair.reset() pointed = nil end

-- True when the list can be made again, which is needed after a fetch.
function Repair.known() return pointed ~= nil end

-- Call every frame while the repair bench is open.
function Repair.watch(bench)
    for name in pairs(BUTTONS) do
        if bench[name]:IsHovered() then pointed = name end
    end
end

-- Shows the list again with the materials the player has now. Returns false when it can't.
function Repair.refresh(bench)
    if not pointed then return false end
    local ok, err = pcall(function() bench[BUTTONS[pointed]](bench, bench[pointed]) end)
    if not ok then Repair.log("could not show the repairs again: " .. tostring(err)) end
    return ok
end

local function addUp(grid, totals, order, tiles)
    for i = 0, grid:GetChildrenCount() - 1 do
        local w = grid:GetChildAt(i)
        if UI.valid(w) and not w.IsPower then
            local item = w.Item.RowName:ToString()
            if item ~= "None" then
                if order and not totals[item] then order[#order + 1], tiles[item] = item, {} end
                if tiles then table.insert(tiles[item], UI.pathOf(w)) end
                totals[item] = (totals[item] or 0) + w.Count
            end
        end
    end
end

-- The materials that are short, as in Window.ingredients. The game lists the full cost of the
-- repairs it can do and of those it can't, so what the player has is taken off both together.
-- It counts what the player carries and what is in the repair bench.
function Repair.materials(list, bench, player)
    local short, order, tiles, covered, have = {}, {}, {}, {}, {}
    addUp(list.GridPanel_MissingResources, short, order, tiles)
    addUp(list.GridPanel_RequiredResources, covered)
    for _, actor in ipairs({ player, bench }) do
        for _, inventory in ipairs(Contents.all(actor)) do
            for _, stack in ipairs(Contents.stacks(inventory)) do
                have[stack.item] = (have[stack.item] or 0) + stack.count
            end
        end
    end
    local result = {}
    for i, item in ipairs(order) do
        local cost = short[item] + (covered[item] or 0)
        result[i] = { key = "item " .. item, item = item, each = cost, tiles = tiles[item],
            missing = math.max(0, cost - (have[item] or 0)) }
    end
    return result
end

-- A cover for the OK button, see UI.cover. It is the last thing in the row of buttons, so it is
-- moved back over the first one, and takes no space of its own.
local cover, taken = nil, false

local function addCover(popup)
    local a, b = popup.OptionAButton, popup.OptionBButton
    local width, all = a.ButtonSize.X, a.ButtonSize.X + b.ButtonSize.X + 4 * GAP
    local widget, paths = UI.cover(popup.WidgetTree, width, a.ButtonSize.Y)
    local slot = a:GetParent():AddChildToHorizontalBox(widget)
    slot:SetPadding(UI.pad(GAP - all, 0, all - GAP - width, 0))
    slot:SetVerticalAlignment(UI.CENTER)
    cover = paths
end

-- Gives the OK button back. The game uses the same window for its other questions, so this has to
-- happen as soon as the list is gone.
function Repair.release()
    if not taken then return end
    taken = false
    local cb = cover and UI.find(cover.cb)
    if cb then cb:SetVisibility(UI.COLLAPSED) end
end

-- on: clicks on OK are ours. popup: the window around the list, or nil.
function Repair.take(popup, on)
    if not (on and popup) then return Repair.release() end
    if taken and UI.find(cover.cb) then return end
    if not (cover and UI.find(cover.cb)) then addCover(popup) end
    taken = true
    local cb = UI.find(cover.cb)
    cb:SetIsChecked(false)
    cb:SetVisibility(UI.VISIBLE)
end

-- True once for each click on OK while it is ours. Call every frame.
function Repair.clicked()
    if not taken then return false end
    UI.paintCover(cover)
    return UI.clicked(cover)
end

function Repair.isPopup(class) return class == POPUP end

-- Repairs what the list says, exactly as a click on OK does.
function Repair.press(popup) popup[OK_EVENT](popup) end

return Repair
