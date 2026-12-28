-- Knows the storage boxes around the bench and counts what is in them, without changing anything.
-- It reads one box per frame, so a base with many boxes doesn't make the game stutter.

local Tracker = require("tracker")
local UI = require("ui")
local Box = require("box")
local Contents = require("contents")
local Items = require("items")

local Nearby = { log = function(_) end }

local RANGE = 3000              -- centimetres from the bench
local AGAIN_SECONDS = 2         -- how long to wait before counting again

Tracker.add("boxes", "/Script/Icarus.Deployable", "Deployable", function(_, _, object) return Box.is(object) end)

local counted = nil             -- the last full count: { [ingredient key] = number }
local round = nil               -- a count under way: { boxes, at, totals }
local nextRound = 0
local described = nil

-- Forgets the counts, for another bench or recipe.
function Nearby.reset() counted, round, nextRound = nil, nil, 0 end

function Nearby.onWorld()
    Tracker.clear("boxes")
    Tracker.seed("boxes")
    Nearby.reset()
end

-- The storage boxes around the bench, nearest first, as paths of their inventories.
function Nearby.boxes(bench)
    local from, list = bench:K2_GetActorLocation(), {}
    Tracker.each("boxes", function(actor)
        local at = actor:K2_GetActorLocation()
        local d = (at.X - from.X) ^ 2 + (at.Y - from.Y) ^ 2 + (at.Z - from.Z) ^ 2
        local inventory = d <= RANGE * RANGE and Contents.of(actor)
        if inventory then list[#list + 1] = { path = UI.pathOf(inventory), d = d } end
    end)
    table.sort(list, function(a, b) return a.d < b.d end)
    return list
end

local function addBox(inventory, ingredients, totals)
    local held = {}
    for _, stack in ipairs(Contents.stacks(inventory)) do held[stack.item] = (held[stack.item] or 0) + stack.count end
    if next(held) then round.filled = round.filled + 1 end
    for _, g in ipairs(ingredients) do
        local n = held[g.item] or 0
        if g.kind then
            local query = Items.query(g.kind)
            n = query and next(held) and inventory:FindItemCountByQuery(query) or 0
        end
        totals[g.key] = totals[g.key] + n
    end
end

-- Does the next bit of counting. Call every frame while a recipe is shown.
-- Returns the counts by ingredient key, or nil until the first count is done.
function Nearby.count(bench, ingredients, now)
    if not round then
        if now < nextRound then return counted end
        round = { boxes = Nearby.boxes(bench), at = 0, filled = 0, totals = {} }
        for _, g in ipairs(ingredients) do round.totals[g.key] = 0 end
    end
    round.at = round.at + 1
    local box = round.boxes[round.at]
    if box then
        local inventory = UI.find(box.path)
        if inventory then addBox(inventory, ingredients, round.totals) end
    end
    if round.at >= #round.boxes then
        local summary = string.format("counted %d boxes in range, %d with something in them", #round.boxes, round.filled)
        if summary ~= described then described = summary; Nearby.log(summary) end
        counted, round, nextRound = round.totals, nil, now + AGAIN_SECONDS
    end
    return counted
end

return Nearby
