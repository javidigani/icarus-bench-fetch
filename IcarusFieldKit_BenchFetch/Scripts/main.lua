-- IcarusFieldKit_BenchFetch
-- Adds to the game's bench windows how much of each ingredient is in the storage boxes around the
-- bench. While the switch is on and the boxes hold everything that is missing, the Craft button
-- can be used: a click brings only the missing amounts and then crafts. The OK button of
-- the repair bench's list of repairs works the same way, and so does the player's own crafting
-- screen, with the boxes around the player. Ingredients that nearby boxes cover show
-- purple in the game's own tiles, and the list of recipes shows what they make possible as craftable.
-- Nothing moves without a click.

local Renamed = require("renamed")
if Renamed.oldCopyIsOn(debug.getinfo(1, "S").source:gsub("^@", ""):match("^(.*)[/\\][Ss]cripts[/\\]") or ".") then
    print("[IcarusFieldKit_BenchFetch] " .. Renamed.MESSAGE .. "\n")
    return
end

local Tracker = require("tracker")
local UI = require("ui")
local Contents = require("contents")
local Items = require("items")
local Sounds = require("sounds")
local Window = require("window")
local Nearby = require("nearby")
local Fetch = require("fetch")
local Repair = require("repair")
local Queue = require("queue")
local Craft = require("craft")
local Tiles = require("tiles")
local Recipes = require("recipes")
local Bar = require("bar")

local LOOK_SECONDS = 0.25       -- how often to read the recipe's amounts again
local ARRIVE_SECONDS = 2        -- how long to wait until the bench sees what was fetched
local CRAFT_HINT = "CRAFT fetches only what's missing, then crafts."
local REPAIR_HINT = "OK fetches only what's missing, then repairs."
local RESULT_SECONDS = 5        -- how long to say that a craft was started

local function log(msg) print("[IcarusFieldKit_BenchFetch] " .. msg .. "\n") end
for _, part in ipairs({ Tracker, UI, Contents, Items, Sounds, Window, Nearby, Fetch, Repair, Queue, Craft, Tiles, Recipes, require("fonts") }) do part.log = log end

local valid = UI.valid

-- The engine object lives as long as the game, so it is safe to keep. Everything else is
-- looked up again on each use, because the game frees objects on its own.
local engine = nil
local function localController()
    if not valid(engine) then engine = FindFirstOf("GameEngine") end
    if not valid(engine) then return nil end
    local ok, pc = pcall(function() return engine.GameViewport.GameInstance.LocalPlayers[1].PlayerController end)
    return ok and valid(pc) and pc or nil
end

local world = nil
local use = { craft = true, repair = true }     -- the switches: use nearby boxes
local job = nil                 -- a fetch that is under way, see fetch.lua
local order = nil               -- a craft or repairs waiting for materials, see startOrder
local bench = nil               -- path of the window they are for
local result, resultTill = "", nil      -- what the last fetch did, and until when to show it
local ingredients, nextLook = {}, 0
local recipe = nil              -- see Window.recipe
local possible = false          -- the game itself can craft the recipe
local ready = false             -- it can't, but it could with what is in nearby boxes
local making = nil              -- the choice whose craft is under way, see lookAtQueue
local carried = nil             -- a result to show in the next window: { text, till }

local function say(text, till) result, resultTill = text, till end

local function shortage(done)
    local missing = {}
    for _, need in ipairs(done.needs) do
        if need.count > 0 then missing[#missing + 1] = need.count .. " " .. Window.name(need) end
    end
    if #missing == 0 then return nil end
    local why = done.refusals > 0 and "Not moved: " or done.full and "No room for: " or "Not in nearby boxes: "
    return why .. table.concat(missing, ", ")
end

-- The recipe and the number of crafts, to notice when the player changes them.
local function choice(open, list) return Window.recipe(open, list) .. " x" .. open.screen.Multiplier end

local function enoughNearby(list, nearby)
    for _, g in ipairs(list) do
        if g.missing > (nearby and nearby[g.key] or 0) then return false end
    end
    return true
end

-- Notes whether the recipe on the screen is being crafted. Its materials have been brought by then,
-- so the tiles stay green until it is done or the player chooses another amount.
local function lookAtQueue(open)
    local name = not open.repairBench and Craft.recipeName(open)
    if not name or not Queue.holds(open.processing, name) then
        making = nil
    elseif not making then
        making = choice(open, ingredients)
    end
end

local function isMaking(open) return making ~= nil and #ingredients > 0 and making == choice(open, ingredients) end

-- A click on Craft or OK while materials are missing: fetch them, then craft or repair.
-- order: { repair, what, till, moved, listed }. what: the choice at the click. listed: the game was
-- asked to make its list of repairs again, because it doesn't notice new materials by itself.
local function startOrder(pc, open, nearby, now)
    Sounds.play(pc, Sounds.CLICK)
    nextLook = 0
    ingredients = Window.ingredients(open, pc.Pawn)
    if not enoughNearby(ingredients, nearby) then return end     -- changed since the last look
    local needs = {}
    for _, g in ipairs(ingredients) do
        if g.missing > 0 then needs[#needs + 1] = { item = g.item, kind = g.kind, count = g.missing } end
    end
    order = { repair = open.repairBench ~= nil, till = now + ARRIVE_SECONDS, moved = 0 }
    if not order.repair then order.what = choice(open, ingredients) end
    if #needs == 0 then return end
    log(pc:HasAuthority() and "this game is the server" or "connected to a server")
    job = Fetch.start(open.actor, needs, Window.targets(open, pc.Pawn))
    say("Fetching...")
end

-- Craft or repair once the materials have arrived. Call every frame while there is an order.
local function finishCraft(pc, open, now)
    if choice(open, Window.ingredients(open, pc.Pawn)) ~= order.what then
        say("Not crafted, because the recipe or the amount changed.")
    elseif Craft.possible(open) then
        Craft.press(open)
        if order.moved > 0 then
            local items = order.moved == 1 and " item" or " items"
            say("Fetched " .. order.moved .. items .. ", then started the craft.", now + RESULT_SECONDS)
        end
        making = order.what
        log("pressed Craft")
    elseif now < order.till then
        return
    else
        say("The materials are here, but this can't be crafted now.")
    end
    order, nextLook = nil, 0
end

local function finishRepairs(pc, open, now)
    local missing = 0
    for _, g in ipairs(Window.ingredients(open, pc.Pawn)) do missing = missing + g.missing end
    if not order.listed then
        if missing > 0 and now < order.till then return end
        if Repair.refresh(open.repairBench) then
            order.listed, order.till = true, now + ARRIVE_SECONDS
            return
        end
        say("The materials are here. Close this list and open it again to repair.")
    elseif #ingredients == 0 then       -- the new list has nothing it can't repair
        Repair.release()
        Repair.press(open.popup)
        log("pressed OK")
    elseif now < order.till then
        return
    else
        say("Not repaired, because the game still lists something as missing.")
    end
    order, nextLook = nil, 0
end

local function forget()
    Repair.release()
    job, order, bench, recipe, ingredients, nextLook = nil, nil, nil, nil, {}, 0
    possible, ready, making = false, false, nil
    say("")
    Nearby.forget()
    Tiles.forget()
    Craft.forget()
    Recipes.forget()
end

local function look(pc, open, nearby)
    ingredients = Window.ingredients(open, pc.Pawn)
    local now = Window.recipe(open, ingredients)
    if now ~= recipe then
        recipe, nearby = now, nil
        if not (job or order) then say("") end
        Nearby.again()
    end
    possible, ready = false, false
    if #ingredients == 0 then return end
    if open.repairBench then
        ready = use.repair and Repair.known() and open.popup ~= nil and enoughNearby(ingredients, nearby)
        return
    end
    lookAtQueue(open)
    Recipes.learn(Craft.recipeName(open), ingredients)
    possible = Craft.possible(open)
    ready = use.craft and not possible and enoughNearby(ingredients, nearby) and Craft.onlyLacksMaterials(open)
end

local function fetchDone(open, now)
    local short = shortage(job)
    local moved = job.moved
    log("done: " .. moved .. " items moved. " .. (short or "Fetched everything."))
    say(short or "Fetched everything.")
    if moved > 0 then Bar.did() end
    job = nil
    Nearby.reset()
    if order then
        if short then
            order = nil
            if not open.repairBench then
                say("Not crafted. " .. short)
            elseif moved > 0 and Repair.refresh(open.repairBench) then
                carried = { text = "Not repaired. " .. short, till = now + 1 }
            else
                say("Not repaired. " .. short)
            end
        else
            order.till, order.moved = now + ARRIVE_SECONDS, moved
        end
    end
end

local nearby = nil              -- counts of the last frame, see nearby.lua

local function tick()
    local pc = localController()
    if not pc then return end
    local w, now = pc:GetWorld(), os.clock()
    local address = valid(w) and w:GetAddress() or nil
    if address ~= world then
        world = address
        forget()
        Recipes.forget(true)
        if address then Window.onWorld(); Nearby.onWorld() end
    end
    if not address then return end

    local open = Window.open(pc)
    if not open then
        if bench then forget() end
        return
    end
    if open.path ~= bench then
        local same = order and order.listed and open.repairBench and order or nil
        forget()
        order, bench, nearby = same, open.path, nil     -- the new list is still the same order
    end
    if now >= nextLook or Window.remade(open, ingredients) then
        nextLook = now + LOOK_SECONDS
        look(pc, open, nearby)
        if carried then
            if now < carried.till then say(carried.text) end
            carried = nil
        end
    end
    if resultTill and now >= resultTill then say("") end
    local counts = (#ingredients > 0 or not open.repairBench) and Nearby.count(open.actor, ingredients, now)
    nearby = #ingredients > 0 and counts or nil
    if not open.repairBench then Recipes.update(open, pc, use.craft, now) end
    local hint = open.repairBench and REPAIR_HINT or not open.onPlayer and CRAFT_HINT or ""     -- no room for it there
    hint = ready and result == "" and hint or result
    local which = open.repairBench and "repair" or "craft"
    if Window.update(open, ingredients, nearby, use[which], hint, isMaking(open), (job or order) ~= nil) then
        Sounds.play(pc, Sounds.CLICK)
        use[which], nextLook = not use[which], 0
        if not use[which] then ready = false end
    end
    local ours, clicked = ready or job ~= nil or order ~= nil, false
    if open.repairBench then
        Repair.take(open.popup, ours)
        clicked = Repair.clicked()
    else
        Craft.take(open, ours, possible)
        clicked = Craft.clicked(open)
    end
    if clicked and not (job or order) then startOrder(pc, open, nearby, now) end
    if job then
        if Fetch.step(job, pc, now) then fetchDone(open, now) end
    elseif order then
        local finish = order.repair and finishRepairs or finishCraft
        finish(pc, open, now)
    end
end

local lastError = nil
local function safeTick()
    local ok, err = pcall(tick)
    if ok then return end
    err = tostring(err)
    if err ~= lastError then lastError = err; log("error: " .. err) end
    job, order = nil, nil
    pcall(Repair.release)
end

if EngineTickAvailable then
    LoopInGameThreadAfterFrames(1, safeTick)
else
    LoopInGameThreadWithDelay(16, safeTick)
end

Bar.tell("", false)
log("loaded")
