-- Reads what is in a box, into plain tables. It never changes anything.

local UI = require("ui")

local Contents = { log = function(_) end }

local STACK = 7                 -- EDynamicItemProperties::ItemableStack
local valid = UI.valid

-- How many slots there are, empty ones included.
function Contents.slots(inventory)
    local n = 0
    inventory.Slots.Slots:ForEach(function() n = n + 1 end)
    return n
end

-- The inventories of a box or a player that have slots.
function Contents.all(actor)
    local list = {}
    local component = actor:GetComponentByClass(StaticFindObject("/Script/Icarus.InventoryComponent"))
    if not valid(component) then return list end
    component.OwnedBehaviours:ForEach(function(_, element)
        local inventory = element:get()
        if valid(inventory) and Contents.slots(inventory) > 0 then list[#list + 1] = inventory end
    end)
    return list
end

local logged = false

-- The inventory of a box, or nil when the game has none for it.
function Contents.of(box)
    local list = Contents.all(box)
    if list[1] and not logged then
        logged = true
        Contents.log("first box read: " .. Contents.slots(list[1]) .. " slots, " .. #list - 1 .. " other inventories")
    end
    return list[1]
end

-- A list with one entry for each filled slot: { slot, item, count }. Slots count from 0, as in
-- the game, and item is the game's own name for the kind of item.
function Contents.stacks(inventory)
    local stacks, slot = {}, -1
    inventory.Slots.Slots:ForEach(function(_, element)
        slot = slot + 1
        local data = element:get().ItemData
        local item = data.ItemStaticData.RowName:ToString()
        if item == "None" or item == "" then return end
        local count = 1
        data.ItemDynamicData:ForEach(function(_, p)
            local property = p:get()
            if property.PropertyType == STACK then count = property.Value end
        end)
        stacks[#stacks + 1] = { slot = slot, item = item, count = count }
    end)
    return stacks
end

return Contents
