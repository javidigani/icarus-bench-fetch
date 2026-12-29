-- What the crafts already in a bench's queue still need. Their materials stay in the bench until
-- they are used, so the game doesn't count them for the next craft, and neither do we.

local UI = require("ui")
local Items = require("items")

local Queue = { log = function(_) end }

local lastError = nil

-- processing: the bench's processing component. Returns { [ingredient key] = amount }.
function Queue.reserved(processing)
    local totals = {}
    if not UI.valid(processing) then return totals end
    local function add(entry)
        for key, count in pairs(Items.inputs(entry.Recipe.RowName:ToString())) do
            totals[key] = (totals[key] or 0) + count * entry.CraftCount
        end
    end
    local ok, err = pcall(function()
        add(processing.ProcessingItem)
        processing.ProcessingQueue:ForEach(function(_, element) add(element:get()) end)
    end)
    err = tostring(err)
    if not ok and err ~= lastError then lastError = err; Queue.log("cannot read the queue: " .. err) end
    return totals
end

-- True while the recipe is being crafted or waits in the queue.
function Queue.holds(processing, recipe)
    if not UI.valid(processing) then return false end
    local held = false
    pcall(function()
        held = processing.ProcessingItem.Recipe.RowName:ToString() == recipe
        processing.ProcessingQueue:ForEach(function(_, element)
            held = held or element:get().Recipe.RowName:ToString() == recipe
        end)
    end)
    return held
end

return Queue
