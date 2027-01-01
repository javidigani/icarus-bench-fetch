-- The game's own facts about items, from its data tables. Read only.
-- An item's row in the table of all items points to a row in the table of things that fit in
-- an inventory, and that one has the name.

local UI = require("ui")

local Items = { log = function(_) end }

local TABLES = { static = "ItemsStaticTable", itemable = "ItemableTable", tags = "CraftingTagsTable",
    recipes = "ProcessorRecipesTable" }

local paths = nil               -- the tables' paths, found the first time they are needed
local reported = {}

local function report(text)
    if not reported[text] then reported[text] = true; Items.log(text) end
end

local function rowOf(which, name)
    if not paths then
        paths = {}
        for key, class in pairs(TABLES) do
            for _, t in ipairs(FindAllOf(class) or {}) do
                if UI.valid(t) and #t > 0 and not paths[key] then paths[key] = UI.pathOf(t) end
            end
            report("item table: " .. (paths[key] or "no " .. class))
        end
    end
    local t = UI.find(paths[which])
    return t and t:FindRow(name) or nil
end

local function itemable(item)
    local ok, row = pcall(function()
        local static = rowOf("static", item)
        return static and rowOf("itemable", static.Itemable.RowName:ToString())
    end)
    if not ok then report("cannot read an item's data: " .. tostring(row)) end
    return ok and row or nil
end

-- "Item_Cooked_Meat" -> "Cooked Meat", for when the game's name can't be read.
local function madeUpName(item)
    return (item:gsub("^Itemable_", ""):gsub("^Item_", ""):gsub("_", " "):gsub("(%l)(%u)", "%1 %2"))
end

function Items.name(item)
    local row = itemable(item)
    local ok, name = pcall(function() return row.DisplayName:ToString() end)
    return ok and name ~= "" and name or madeUpName(item)
end

-- How many fit in one slot, before any bonuses. 1 when it can't be read.
function Items.maxStack(item)
    local row = itemable(item)
    local ok, most = pcall(function() return row.MaxStack end)
    return ok and type(most) == "number" and most > 0 and most or 1
end

-- The game's search for "any item of this kind", as some recipes ask for (any wood, any meat).
-- kind: row name in the table of crafting tags. Returns what Inventory:FindItemByQuery takes, or nil.
-- It is the game's own struct, so use it right away and don't keep it.
function Items.query(kind)
    local ok, query = pcall(function() return rowOf("tags", kind).Query end)
    if not ok then report("cannot read the kind " .. kind .. ": " .. tostring(query)) end
    return ok and query or nil
end

local inputs = {}               -- by recipe, from the last time they were read

-- What one craft of a recipe takes: { [ingredient key] = amount }, with keys as in
-- Window.ingredients. Empty when there is no such recipe.
function Items.inputs(recipe)
    if inputs[recipe] then return inputs[recipe] end
    local row, list = recipe ~= "None" and rowOf("recipes", recipe) or nil, {}
    if not row then return list end
    row.Inputs:ForEach(function(_, element)
        local input = element:get()
        list["item " .. input.Element.RowName:ToString()] = input.Count
    end)
    row.QueryInputs:ForEach(function(_, element)
        local input = element:get()
        list["kind " .. input.Query.RowName:ToString()] = input.Count
    end)
    inputs[recipe] = list
    return list
end

local others = {}               -- by recipe, from the last time they were read

-- What a recipe takes besides items: { resources, container }. resources: a list of { type, units },
-- such as water. container: whether it fills one, so there has to be one.
function Items.otherNeeds(recipe)
    if others[recipe] then return others[recipe] end
    local needs = { resources = {}, container = false }
    local row = rowOf("recipes", recipe)
    if not row then return needs end
    row.ResourceInputs:ForEach(function(_, element)
        local input = element:get()
        needs.resources[#needs.resources + 1] = { type = input.Type.Value:ToString(), units = input.RequiredUnits }
    end)
    needs.container = row.Container.Value:ToString() ~= "None"
    others[recipe] = needs
    return needs
end

return Items
