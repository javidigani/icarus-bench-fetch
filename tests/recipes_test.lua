-- Tests the marks in the list of recipes against a small stand-in for the game.
-- Run from the repository's folder: lua5.4 tests/recipes_test.lua

package.path = "IcarusFieldKit_BenchFetch/Scripts/?.lua;" .. package.path

local MARK = "/Game/UI/Components/UMG_RecipeElement.UMG_RecipeElement_C:SetState"
local objects, hook = {}, nil
function FName(s) return s end
function StaticFindObject(path) return objects[path] end
function FindAllOf() return {} end
function NotifyOnNewObject() end
function RegisterHook(path, fn) assert(path == MARK and not hook); hook = fn end

local function name(s) return { ToString = function() return s end } end
local function object(path, class)
    local o = {}
    function o:IsValid() return true end
    function o:GetFullName() return class .. " " .. path end
    function o:GetClass() return { GetFName = function() return name(class) end } end
    objects[path] = o
    return o
end
object(MARK, "Function")

-- Stand-ins for the parts of the mod that read the game.
local recipes = { Plank = { ["item Wood"] = 10 }, Axe = { ["item Wood"] = 5, ["kind Any_Fiber"] = 20 }, Gem = { ["item Exotic"] = 1 } }
local boxes, carried, wanted = { ["item Wood"] = 50, ["kind Any_Fiber"] = 30 }, {}, {}
package.loaded.items = {
    inputs = function(recipe) return recipes[recipe] or {} end,
    otherNeeds = function() return { resources = {}, container = false } end,
}
package.loaded.queue = { reserved = function() return {} end }
package.loaded.nearby = {
    all = function() return boxes end,
    want = function(key) wanted[key] = true end,
    add = function(_, totals) for key, n in pairs(carried) do totals[key] = (totals[key] or 0) + n end end,
}
local supplied
package.loaded.tiles = { supply = function(nearby) supplied = nearby end }
local Recipes = require("recipes")

local list, grid = object("List", "UMG_RecipeList_C"), object("Grid", "UniformGridPanel")
local entries = {}
list.Grid, list.ValidOnlyValue = grid, true
function list:UpdateTrigger() end
function list:Filter() for _, e in pairs(entries) do e.listed = e.Valid end end
function grid:GetChildrenCount() return #entries end
function grid:GetChildAt(i) return entries[i + 1] end
for i, recipe in ipairs({ "Plank", "Axe", "Gem" }) do
    local e = object("Entry" .. i, "UMG_RecipeElement_C")
    e.Valid, e.ProcessorRecipe = false, { RowName = name(recipe) }
    function e:GetAddress() return i end
    function e:SetState(on)
        e.Valid = on
        if hook then hook({ get = function() return e end }) end
    end
    entries[i] = e
end

-- What the game does when materials change.
local function gameLooks()
    for _, e in ipairs(entries) do
        local enough = true
        for key, n in pairs(recipes[e.ProcessorRecipe.RowName:ToString()]) do enough = enough and (carried[key] or 0) >= n end
        e:SetState(enough)
    end
    list:Filter()
end

local bag = object("Bag", "Inventory")
local controller = { Pawn = { BackpackInventory = bag } }
local open = { screen = { UMG_RecipeList = list }, onPlayer = true }
local now = 0
local function run(on) for _ = 1, 200 do now = now + 0.016; Recipes.update(open, controller, on, now) end end
local function shows()
    local t = {}
    for i, e in ipairs(entries) do t[i] = (e.Valid and "on" or "off") .. (e.Valid == e.listed and "" or " (list is behind)") end
    return table.concat(t, " ")
end

local failed = false
local function check(what, expected)
    local got = shows()
    print((got == expected and "ok      " or "FAILED  ") .. what .. (got == expected and "" or ": " .. got))
    failed = failed or got ~= expected
end

gameLooks()
run(true)
check("shows what nearby boxes make possible", "on on off")
assert(wanted["kind Any_Fiber"])
for _ = 1, 5 do gameLooks(); run(true) end
check("stays when the game looks again", "on on off")
carried = { ["item Exotic"] = 1 }; gameLooks(); run(true)
check("leaves the game's own marks", "on on on")
boxes = { ["item Wood"] = 7 }; carried = { ["item Wood"] = 4 }; gameLooks(); run(true)
check("adds up what is carried and nearby", "on off off")
assert(supplied == boxes)
run(false)
assert(supplied == nil)
check("switched off: as in the normal game", "off off off")
run(true); Recipes.forget(); boxes = {}; run(true)
check("opened again after the boxes were emptied", "off off off")
boxes = { ["item Wood"] = 50 }; run(true); Recipes.forget(); gameLooks()
check("closed: the game's own marks", "off off off")
os.exit(not failed)
