-- Moves what a recipe lacks from the storage boxes around the bench, one stack at a time.
-- Each move is the game's own request for moving items, the one a drag with the mouse makes, so
-- the server decides. The next one is only sent when the answer to the last one has arrived, and
-- never more is asked for than was missing at the click.

local UI = require("ui")
local Contents = require("contents")
local Items = require("items")
local Nearby = require("nearby")

local Fetch = { log = function(_) end }

local ANSWER_SECONDS = 1.5      -- a move that shows no effect by then was refused
local MAX_REFUSED = 8           -- then something is wrong, so stop asking

-- needs: a list of { item or kind, count }. targets: from Window.targets.
function Fetch.start(bench, needs, targets)
    local job = { needs = needs, boxes = Nearby.boxes(bench), targets = {}, refused = {}, refusals = 0, moved = 0, full = false }
    for i, inventory in ipairs(targets) do job.targets[i] = UI.pathOf(inventory) end
    Fetch.log(string.format("fetching %d ingredients from %d boxes in range", #needs, #job.boxes))
    return job
end

-- The stack in a box that fits a need, or nil.
local function stackFor(inventory, need)
    local stacks = Contents.stacks(inventory)
    if need.item then
        for _, stack in ipairs(stacks) do if stack.item == need.item then return stack end end
        return nil
    end
    local query = Items.query(need.kind)
    if not query then return nil end
    local slot = inventory:FindItemByQuery(query, 1)
    for _, stack in ipairs(stacks) do if stack.slot == slot then return stack end end
    return nil
end

-- Where to put some of an item: a stack with room for all of it, or else an empty slot.
local function slotFor(target, item, count, isRefused)
    local used, most = {}, Items.maxStack(item)
    for _, stack in ipairs(Contents.stacks(target)) do
        used[stack.slot] = true
        if stack.item == item and stack.count + count <= most and not isRefused(stack.slot) then return stack.slot end
    end
    for slot = 0, Contents.slots(target) - 1 do
        if not used[slot] and not isRefused(slot) then return slot end
    end
    return nil
end

local function countOf(inventory, item)
    local n = 0
    for _, s in ipairs(Contents.stacks(inventory)) do if s.item == item then n = n + s.count end end
    return n
end

-- Looks at what the last request did. Returns false while there is no answer yet.
local function answered(job, now)
    local sent = job.sent
    if not sent then return true end
    local source = UI.find(sent.source)
    local gone = source and sent.before - countOf(source, sent.item) or 0
    if gone <= 0 and source and now - sent.at < ANSWER_SECONDS then return false end
    job.sent = nil
    if gone > 0 then
        sent.need.count, job.moved = sent.need.count - gone, job.moved + gone
        Fetch.log(string.format("moved %d %s after %.2f s", gone, sent.item, now - sent.at))
    else
        job.refused[sent.key], job.refusals = true, job.refusals + 1
        Fetch.log(string.format("no effect: %d %s to %s", sent.count, sent.item, sent.key))
    end
    return true
end

local function send(job, controller, need, source, stack, now)
    local count = math.min(stack.count, need.count)
    for _, path in ipairs(job.targets) do
        local target = UI.find(path)
        local function key(slot) return path .. " " .. stack.item .. " " .. slot end
        local slot = target and slotFor(target, stack.item, count, function(n) return job.refused[key(n)] end)
        if slot then
            job.sent = { need = need, item = stack.item, count = count, source = UI.pathOf(source),
                before = countOf(source, stack.item), key = key(slot), at = now }
            controller:OnServer_ShiftItem(source, stack.slot, target, slot, count)
            return true
        end
    end
    job.full = true
    return false
end

-- Does the next bit of work. Call every frame. Returns true when the job is done.
function Fetch.step(job, controller, now)
    if not answered(job, now) then return false end
    if job.refusals >= MAX_REFUSED then return true end
    for _, need in ipairs(job.needs) do
        if need.count > 0 then
            for _, box in ipairs(job.boxes) do
                local source = UI.find(box.path)
                local stack = source and stackFor(source, need)
                if stack and send(job, controller, need, source, stack, now) then return false end
            end
        end
    end
    return true
end

return Fetch
