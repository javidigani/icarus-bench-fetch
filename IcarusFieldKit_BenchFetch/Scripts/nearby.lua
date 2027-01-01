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

local stale = false             -- something was fetched since the last full count
local round = nil               -- a count under way: { boxes, at, totals }
local nextRound = 0
local described = nil
local all = nil                 -- the last full count of everything: { [ingredient key] = number }
local kinds, newKind = {}, false        -- the kinds of items that recipes ask for

-- Starts counting again. Until that is done, the last counts stay in use.
function Nearby.again() round, nextRound = nil, 0 end

-- The same for when something was fetched, which makes the last counts wrong.
function Nearby.reset()
    Nearby.again()
    stale = true
end

-- Forgets everything, for when the window has closed.
function Nearby.forget()
    all, stale, round, nextRound = nil, false, nil, 0
end

-- Has an ingredient counted from now on. Only needed for kinds of items, such as any wood.
function Nearby.want(key)
    local kind = key:match("^kind (.+)")
    if kind and not kinds[kind] then kinds[kind], newKind = true, true end
end

-- Everything in the boxes, by ingredient key, or nil until the first count is done. The table is a
-- new one after each count. It stays while another recipe is chosen.
function Nearby.all() return all end

function Nearby.onWorld()
    Tracker.clear("boxes")
    Tracker.seed("boxes")
    Nearby.forget()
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

-- Adds what an inventory holds to totals, by ingredient key. Returns whether it holds anything.
function Nearby.add(inventory, totals)
    local stacks = Contents.stacks(inventory)
    if not stacks[1] then return false end
    for _, stack in ipairs(stacks) do
        local key = "item " .. stack.item
        totals[key] = (totals[key] or 0) + stack.count
    end
    for kind in pairs(kinds) do
        local key, query = "kind " .. kind, Items.query(kind)
        totals[key] = (totals[key] or 0) + (query and inventory:FindItemCountByQuery(query) or 0)
    end
    return true
end

local function countsOf(ingredients)
    if not all or stale then return nil end
    local counts = {}
    for _, g in ipairs(ingredients) do
        counts[g.key] = all[g.key] or (g.key:find("^item ") and 0 or nil)
    end
    return counts
end

-- Does the next bit of counting. Call every frame while a window is open.
-- Returns the counts of these ingredients by key, or nil until the first count is done. A kind of item
-- that hasn't been counted yet is left out.
function Nearby.count(bench, ingredients, now)
    for _, g in ipairs(ingredients) do Nearby.want(g.key) end
    if not round then
        if now < nextRound and not newKind then return countsOf(ingredients) end
        round, newKind = { boxes = Nearby.boxes(bench), at = 0, filled = 0, totals = {} }, false
    end
    round.at = round.at + 1
    local box = round.boxes[round.at]
    if box then
        local inventory = UI.find(box.path)
        if inventory and Nearby.add(inventory, round.totals) then round.filled = round.filled + 1 end
    end
    if round.at >= #round.boxes then
        local summary = string.format("counted %d boxes in range, %d with something in them", #round.boxes, round.filled)
        if summary ~= described then described = summary; Nearby.log(summary) end
        all, stale, round, nextRound = round.totals, false, nil, now + AGAIN_SECONDS
    end
    return countsOf(ingredients)
end

return Nearby
