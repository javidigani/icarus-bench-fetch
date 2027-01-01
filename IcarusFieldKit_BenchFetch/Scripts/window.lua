-- Finds the open bench window or the player's own crafting screen, reads what its recipe still
-- lacks, and adds the lines with the amounts nearby and the switch.
-- Widgets are kept by path only, because the game frees its windows when it likes.

local Tracker = require("tracker")
local UI = require("ui")
local Contents = require("contents")
local Items = require("items")
local Repair = require("repair")
local Queue = require("queue")
local Tiles = require("tiles")

local Window = { log = function(_) end }

-- Not the skinning bench: it takes one carcass, which no storage box holds.
local CLASSES = { UMG_Processor_C = true, UMG_Processor_ShowInput_C = true, [Repair.LIST] = true }
local SWITCH_SIZE, STATUS_SIZE = 13, 12
local MAX_DEPTH = 60            -- only a stop for the unexpected
-- The game lays its windows out for 3840 x 2160 and shrinks them to fit. wrap: where a line wraps.
-- The player's screen has a narrower column and less room under it.
local BENCH_LOOK = { scale = 1.7, wrap = 450 }
local PLAYER_LOOK = { scale = 1.45, wrap = 420 }

local valid, pad, find = UI.valid, UI.pad, UI.find

Tracker.add("bench", "/Script/UMG.UserWidget", "UMG_ProcessorBase_C", function(class)
    return CLASSES[class] == true or class == Repair.BENCH
end)

local panels = {}               -- by window path: the paths of what was added
local broken = {}               -- windows where adding failed
local opened = {}               -- windows that have been on screen

function Window.onWorld()
    panels, broken, opened = {}, {}, {}
    Tracker.clear("bench")
    Tracker.seed("bench")
    Tracker.seed("bench", Repair.BENCH)
end

local function className(o) return o:GetClass():GetFName():ToString() end

-- The widget around a widget, also when that is another user widget. nil at the top.
local function around(w)
    local parent = w:GetParent()
    if valid(parent) then return parent end
    local tree = w:GetOuter()
    local owner = valid(tree) and tree:GetOuter() or nil
    return valid(owner) and className(tree) == "WidgetTree" and owner or nil
end

local function inViewport(w)
    local ok, yes = pcall(function() return w:IsInViewport() end)   -- only user widgets have it
    return ok and yes
end

-- True while a widget is on screen: it and everything around it is visible.
local function shown(w)
    for _ = 1, MAX_DEPTH do
        if not w or not w:IsVisible() then return false end
        if inViewport(w) then return true end
        w = around(w)
    end
    return false
end

-- The box with the required materials and the craft button: the nearest vertical box around the
-- materials. What is added to it lands right under the craft button.
local function columnOf(screen, grid)
    if not grid then return screen.WidgetTree.RootWidget end    -- the repair list is one column
    local w = around(grid)
    for _ = 1, MAX_DEPTH do
        if not w then break end
        if className(w) == "VerticalBox" then return w end
        w = around(w)
    end
    error("the window has no column to add to")
end

local function add(screen, grid, look)
    local column, tree = columnOf(screen, grid), screen.WidgetTree
    local s = look.scale
    local function size(n) return math.floor(n * s + 0.5) end
    local widget, switch = UI.option(tree, "", size(SWITCH_SIZE), s)
    local status = UI.label(tree, "", "body", size(STATUS_SIZE), UI.MUTED)
    status.WrapTextAt = look.wrap
    local content = UI.construct("VerticalBox", tree)
    local lines = UI.construct("VerticalBox", tree)
    content:AddChildToVerticalBox(lines):SetPadding(pad(2 * s, 0, 0, 5 * s))
    content:AddChildToVerticalBox(widget)
    content:AddChildToVerticalBox(status):SetPadding(pad(2 * s, 4 * s, 0, 0))
    column:AddChildToVerticalBox(content):SetPadding(pad(0, 6 * s, 0, 0))
    Window.log("switch added")
    return { root = UI.pathOf(content), switch = switch, status = UI.pathOf(status),
        lines = UI.pathOf(lines), tree = UI.pathOf(tree), size = size(STATUS_SIZE), s = s, wrap = look.wrap, painted = {} }
end

-- The window that asks the player to confirm a list of repairs, or nil.
local function popupOf(list)
    local w = list
    for _ = 1, MAX_DEPTH do
        w = around(w)
        if not w or Repair.isPopup(className(w)) then return w end
    end
    return nil
end

-- Adds our part to a window if it isn't there yet. grid: its ingredient tiles, nil for a list of repairs.
local function panelOf(screen, grid, look)
    local path = UI.pathOf(screen)
    if broken[path] then return nil end
    if not (panels[path] and find(panels[path].root)) then
        local ok, result = pcall(add, screen, grid, look)
        if not ok then
            broken[path] = true
            Window.log("could not add to the window: " .. tostring(result))
            return nil
        end
        panels[path] = result
    end
    return panels[path]
end

-- The crafting page of the player's own menu while it is on screen, or nil.
local function playerScreen(controller)
    local ui = controller.UserInterface
    local menu = valid(ui) and ui.UMG_MainMenu or nil
    if not valid(menu) or not menu:IsVisible() then return nil end
    local screen, page = menu.UMG_Crafting, menu.MenuSwitcher:GetActiveWidget()
    if not (valid(screen) and valid(page)) or UI.pathOf(page) ~= UI.pathOf(screen) then return nil end
    return shown(screen) and screen or nil
end

local noScreen = nil            -- why the last look for it failed

local function openPlayerScreen(controller)
    local ok, screen = pcall(playerScreen, controller)      -- the title screen has no such menu
    if not ok and tostring(screen) ~= noScreen then
        noScreen = tostring(screen)
        Window.log("no crafting screen to add to: " .. noScreen)
    end
    if not ok or not screen then return nil end
    local processing, grid = screen.ProcessingComponent, screen.RequiredElementGrid
    local actor = valid(processing) and processing:GetOwner() or nil
    local panel = valid(actor) and panelOf(screen, grid, PLAYER_LOOK)
    if not panel then return nil end
    return { path = UI.pathOf(screen), screen = screen, actor = actor, panel = panel, grid = grid,
        processing = processing, onPlayer = true }
end

-- True while a widget is part of what the game draws, also when it is hidden.
local function attached(w)
    for _ = 1, MAX_DEPTH do
        if not w then return false end
        if inViewport(w) then return true end
        w = around(w)
    end
    return false
end

-- The game makes a new window each time a bench is opened, and deletes the closed one later. Looking
-- for a deleted one stops the game for a moment, so a closed window is forgotten right away.
local function forgetClosed(closed)
    for _, path in ipairs(closed) do
        panels[path], broken[path], opened[path] = nil, nil, nil
        Tracker.forget("bench", path)
    end
end

local function processingOf(actor)
    return actor:GetComponentByClass(StaticFindObject("/Script/Icarus.ProcessingComponent"))
end

-- The open window with our part in it, or nil: { path, screen, actor, panel, grid, processing,
-- onPlayer, repairBench, popup }. actor: the bench, or the player in their own crafting screen
-- (onPlayer). The last two are only there for a list of repairs: the window behind it and the one
-- around it. The objects are only good until the end of the frame.
function Window.open(controller)
    local open, bench, hidden, closed, closedBench = nil, nil, nil, {}, {}
    Tracker.each("bench", function(screen)
        local isBench, isShown = className(screen) == Repair.BENCH, shown(screen)
        local path = UI.pathOf(screen)
        if isShown then
            opened[path] = true
        elseif opened[path] and not attached(screen) then
            local list = isBench and closedBench or closed
            list[#list + 1] = path
        end
        if isBench and isShown then
            bench = screen
        elseif isBench then
            hidden = valid(screen.LinkedActor) and screen or hidden
        elseif isShown then
            open = open or screen
        end
    end)
    local repair = open and className(open) == Repair.LIST
    forgetClosed(closed)
    if not repair then forgetClosed(closedBench) end        -- its list may still need it
    if bench then Repair.watch(bench) elseif not repair then Repair.reset() end
    if not open then return openPlayerScreen(controller) end
    bench = bench or hidden         -- in case the game hides it behind the list
    if repair and not bench then return nil end
    local actor, grid = (repair and bench or open).LinkedActor, nil
    if not valid(actor) then return nil end
    if not repair then grid = open.RequiredElements end
    local panel = panelOf(open, grid, BENCH_LOOK)
    if not panel then return nil end
    return { path = UI.pathOf(open), screen = open, actor = actor, panel = panel, grid = grid,
        processing = not repair and processingOf(actor) or nil, repairBench = repair and bench or nil,
        popup = repair and popupOf(open) or nil }
end

-- The ingredients of the selected recipe, from the amounts the window itself shows, which already
-- count what the player carries, less what the queue still needs. Returns a list of { key, item or
-- kind, each, reserved, missing, tiles }, each being the amount for one craft, reserved what the queue
-- still needs and tiles the paths of the game's own tiles for it. Water, power and the like can't be fetched and are left out.
function Window.ingredients(open, player)
    if open.repairBench then return Repair.materials(open.screen, open.actor, player) end
    local list, grid = {}, open.grid
    -- Benches that craft on their own show another page here, without a recipe to choose.
    if not open.onPlayer and open.screen.CraftAutoSwitcher:GetActiveWidgetIndex() ~= 0 then return list end
    if not valid(grid) or not shown(grid) then return list end
    local reserved = Queue.reserved(open.processing)
    for i = 0, grid:GetChildrenCount() - 1 do
        local w = grid:GetChildAt(i)
        local key, what, name, input
        if valid(w) then key, what, name, input = Tiles.ingredient(w) end
        if key then
            local missing = input.Count * math.max(1, w.Multiplier) + (reserved[key] or 0) - w.CurrentAmount
            list[#list + 1] = { key = key, [what] = name, each = input.Count, reserved = reserved[key] or 0,
                missing = math.max(0, missing), tiles = { UI.pathOf(w) } }
        end
    end
    return list
end

-- Tells recipes apart, also those with the same ingredients.
function Window.recipe(open, ingredients)
    local parts = {}
    for i, g in ipairs(ingredients) do parts[i] = g.key .. " " .. g.each end
    pcall(function()
        local selected = open.onPlayer and open.screen.Recipe or open.screen.LastSelected
        parts[#parts + 1] = selected.RowName:ToString()
    end)
    return table.concat(parts, "|")
end

-- True when the game has made the tiles again since the ingredients were read. The player's screen
-- does that whenever something in the backpack changes.
function Window.remade(open, ingredients)
    if not open.onPlayer or not ingredients[1] then return false end
    for i = 0, open.grid:GetChildrenCount() - 1 do
        local w = open.grid:GetChildAt(i)
        if valid(w) and UI.pathOf(w) == ingredients[1].tiles[1] then return false end
    end
    return true
end

-- The places to bring materials to, best first: the bench, then the player's backpack.
-- Repair materials go to the backpack only, because the repair bench holds what is to be repaired.
-- Without a bench there is only the backpack.
function Window.targets(open, player)
    if open.repairBench or open.onPlayer then return { player.BackpackInventory } end
    local list, processing = {}, open.processing
    local bench = valid(processing) and processing.Inventory or nil
    if not valid(bench) then bench = Contents.of(open.actor) end
    if valid(bench) then list[1] = bench end
    if valid(open.screen.PlayerInventory) then list[#list + 1] = open.screen.PlayerInventory end
    return list
end

function Window.name(need) return Items.name(need.item or need.kind) end

local function lineText(g, nearby)
    local str = g.missing == 0 and "have enough, " or "need " .. g.missing .. ", "
    return Window.name(g) .. ": " .. str .. (nearby and nearby .. " nearby" or "counting...")
end

-- One line for each ingredient. Those the boxes hold too little of are highlighted.
local function updateLines(panel, ingredients, nearby)
    local keys = {}
    for i, g in ipairs(ingredients) do keys[i] = g.key end
    local shape = table.concat(keys, "|")
    if panel.shape ~= shape then
        local holder, tree = find(panel.lines), find(panel.tree)
        if not (holder and tree) then return end
        holder:ClearChildren()
        panel.shape, panel.items = shape, {}
        for i in ipairs(ingredients) do
            local widget, line = UI.line(tree, panel.size, panel.s)
            find(line.text).WrapTextAt = panel.wrap
            holder:AddChildToVerticalBox(widget)
            panel.items[i] = line
        end
    end
    for i, g in ipairs(ingredients) do
        local line, count = panel.items[i], nearby and nearby[g.key]
        UI.paintLine(line, count ~= nil and count < g.missing)
        local str = lineText(g, count)
        local text = line.str ~= str and find(line.text)
        if text then line.str = str; text:SetText(FText(str)) end
    end
end

-- Shows the ingredients, the switch, and a line of text under it. use: whether the switch is on.
-- making: whether the recipe is being crafted. moving: whether materials are being fetched. Returns true when the player clicked the switch.
function Window.update(open, ingredients, nearby, use, text, making, moving)
    local panel, usable = open.panel, #ingredients > 0
    local root, status = find(panel.root), find(panel.status)
    if not (root and status) then return false end
    if panel.usable ~= usable then
        panel.usable = usable
        root:SetVisibility(usable and UI.VISIBLE or UI.COLLAPSED)
    end
    if usable then updateLines(panel, ingredients, nearby) end
    Tiles.update(panel.painted, ingredients, nearby, use, open, making, moving)
    if panel.text ~= text then
        panel.text = text
        status:SetText(FText(text))
        status:SetVisibility(text ~= "" and UI.VISIBLE or UI.COLLAPSED)
    end
    local clicked = UI.clicked(panel.switch)
    local label = panel.switch.on ~= use and find(panel.switch.text)
    if label then
        label:SetText(FText((open.repairBench and "REPAIR" or "CRAFT") .. " FROM NEARBY BOXES: " .. (use and "ON" or "OFF")))
    end
    UI.paintOption(panel.switch, use)
    return usable and clicked
end

return Window
