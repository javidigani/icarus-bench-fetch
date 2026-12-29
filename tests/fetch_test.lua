-- Tests counting and fetching against a small stand-in for the game.
-- Run from the repository's folder: lua5.4 tests/fetch_test.lua

package.path = "IcarusVanillaPlus_BenchFetch/Scripts/?.lua;" .. package.path

local FRAME = 0.016

-- The stand-in: just enough of the game's objects for the mod's own code to run on.
local objects, instances = {}, {}
function FName(s) return s end
function FText(s) return s end
function StaticFindObject(path) return objects[path] end
function FindAllOf(class) return instances[class] or {} end
function NotifyOnNewObject() end

local function name(s) return { ToString = function() return s end } end

local function array(list)
    return { ForEach = function(_, fn)
        for i, v in ipairs(list) do fn(i, { get = function() return v end }) end
    end }
end

local function object(path, class)
    local o = {}
    function o:IsValid() return true end
    function o:GetFullName() return class .. " " .. path end
    function o:GetClass()
        return { IsValid = o.IsValid, GetFName = function() return name(class) end }
    end
    objects[path] = o
    return o
end

-- stacks: a list of { item, count }, filling the slots from the first one on.
local function inventory(path, size, stacks)
    local o = object(path, "Inventory")
    o.held = {}         -- by slot, counted from 0
    for i, s in ipairs(stacks) do o.held[i - 1] = { item = s[1], count = s[2] } end
    o.Slots = setmetatable({}, { __index = function()
        local slots = {}
        for slot = 0, size - 1 do
            local s = o.held[slot]
            slots[#slots + 1] = { ItemData = {
                ItemStaticData = { RowName = name(s and s.item or "None") },
                ItemDynamicData = array(s and { { PropertyType = 7, Value = s.count } } or {}),
            } }
        end
        return array(slots)
    end })
    function o:FindItemByQuery(kind)
        for slot = 0, size - 1 do
            if o.held[slot] and o.held[slot].item:find(kind) then return slot end
        end
        return -1
    end
    function o:total(item)
        local n = 0
        for _, s in pairs(o.held) do if s.item == item then n = n + s.count end end
        return n
    end
    return o
end

local function actor(path, class, x, held)
    local o = object(path, class)
    function o:K2_GetActorLocation() return { X = x, Y = 0, Z = 0 } end
    function o:GetComponentByClass()
        return { IsValid = o.IsValid, OwnedBehaviours = array({ held }) }
    end
    return o
end

object("/Script/Icarus.InventoryComponent", "Class")
package.loaded.items = {
    maxStack = function(item) return item == "Wood" and 100 or 50 end,
    query = function(kind) return kind end,
}

local Nearby = require("nearby")
local Fetch = require("fetch")
local bench = actor("bench", "BP_Bench_C", 0, nil)

-- Fetches until the job is done. delay: seconds until a move takes effect. refuses(slot): true
-- for moves the game should ignore. Returns the job and the number of moves asked for.
local function fetch(boxes, needs, targets, delay, refuses)
    instances.Deployable = boxes
    Nearby.onWorld()
    local now, asked, pending = 0, 0, {}
    local controller = {}
    function controller:OnServer_ShiftItem(from, a, to, b, count)
        asked = asked + 1
        if refuses and refuses(b) then return end
        pending[#pending + 1] = { at = now + delay, move = function()
            local source, target = from.held[a], to.held[b]
            assert(source and source.count >= count, "moved more than there was")
            assert(not target or target.item == source.item, "moved onto another item")
            to.held[b] = { item = source.item, count = (target and target.count or 0) + count }
            source.count = source.count - count
            if source.count == 0 then from.held[a] = nil end
        end }
    end
    local job = Fetch.start(bench, needs, targets)
    for _ = 1, 3000 do
        now = now + FRAME
        for i = #pending, 1, -1 do
            if pending[i].at <= now then table.remove(pending, i).move() end
        end
        if Fetch.step(job, controller, now) then return job, asked end
    end
    error("the fetch never ended")
end

local function equal(got, want, what)
    if got ~= want then error(what .. ": got " .. tostring(got) .. ", want " .. tostring(want), 2) end
end

local tests = {}

function tests.takes_only_what_is_missing_from_the_nearest_boxes()
    for _, delay in ipairs({ 0, 0.1, 0.4 }) do
        local near = inventory("near", 4, { { "Wood", 60 }, { "Iron", 10 } })
        local second = inventory("second", 4, { { "Wood", 70 } })
        local tooFar = inventory("tooFar", 4, { { "Iron", 50 } })
        local food = inventory("food", 4, { { "Iron", 50 } })
        local into, backpack = inventory("into", 3, { { "Wood", 30 } }), inventory("backpack", 4, {})
        local job = fetch({
            actor("Second", "BP_Wood_Crate_C", 200, second),
            actor("Near", "BP_Wood_Crate_C", 100, near),
            actor("TooFar", "BP_Wood_Crate_C", 3001, tooFar),
            actor("Food", "BP_IceBox_C", 10, food),
        }, { { item = "Wood", count = 90 }, { item = "Iron", count = 20 } }, { into, backpack }, delay)
        equal(into:total("Wood") + backpack:total("Wood"), 120, "wood at the bench")
        equal(near:total("Wood"), 0, "wood in the nearest box")
        equal(second:total("Wood"), 40, "wood in the next box")
        equal(job.needs[1].count, 0, "wood still missing")
        equal(job.needs[2].count, 10, "iron still missing")
        equal(tooFar:total("Iron"), 50, "iron out of range")
        equal(food:total("Iron"), 50, "iron in food storage")
    end
end

function tests.any_item_of_a_kind()
    local box = inventory("box", 3, { { "Clay", 5 }, { "Iron_Ore", 8 }, { "Gold_Ore", 9 } })
    local into = inventory("into", 4, {})
    local job = fetch({ actor("Box", "BP_Wood_Crate_C", 1, box) }, { { kind = "Ore", count = 12 } }, { into }, 0.1)
    equal(job.needs[1].count, 0, "ore still missing")
    equal(into:total("Iron_Ore") + into:total("Gold_Ore"), 12, "ore at the bench")
    equal(box:total("Clay"), 5, "clay in the box")
end

function tests.gives_up_when_every_move_is_refused()
    local box, into = inventory("box", 3, { { "Wood", 50 } }), inventory("into", 20, {})
    local job, asked = fetch({ actor("Box", "BP_Wood_Crate_C", 1, box) }, { { item = "Wood", count = 5 } }, { into }, 0,
        function() return true end)
    equal(job.moved, 0, "moved")
    equal(asked, 8, "moves asked for")
    equal(box:total("Wood"), 50, "wood in the box")
end

function tests.uses_the_backpack_when_the_bench_refuses()
    local box, into = inventory("box", 3, { { "Wood", 50 } }), inventory("into", 1, {})
    local backpack = inventory("backpack", 2, { { "Iron", 1 } })
    local job = fetch({ actor("Box", "BP_Wood_Crate_C", 1, box) }, { { item = "Wood", count = 5 } }, { into, backpack }, 0,
        function(slot) return slot == 0 end)
    equal(job.needs[1].count, 0, "wood still missing")
    equal(backpack:total("Wood"), 5, "wood in the backpack")
end

function tests.says_so_when_there_is_no_room()
    local box, into = inventory("box", 3, { { "Wood", 50 } }), inventory("into", 1, { { "Iron", 3 } })
    local job = fetch({ actor("Box", "BP_Wood_Crate_C", 1, box) }, { { item = "Wood", count = 5 } }, { into }, 0)
    equal(job.full, true, "full")
    equal(job.moved, 0, "moved")
end

local names, failed = {}, 0
for test in pairs(tests) do names[#names + 1] = test end
table.sort(names)
for _, test in ipairs(names) do
    local ok, err = pcall(tests[test])
    if not ok then failed = failed + 1 end
    print((ok and "ok      " or "FAILED  ") .. test:gsub("_", " ") .. (ok and "" or "\n        " .. tostring(err)))
end
os.exit(failed == 0)
