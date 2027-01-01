# Icarus Bench Fetch

A mod for crafting and repairing from nearby storage in the Steam game **Icarus**, built as a [UE4SS](https://github.com/UE4SS-RE/RE-UE4SS) Lua mod. Click CRAFT, and only what's missing is brought over from the crates and cupboards nearby.

**For players who love Icarus but can't play it every day.** These mods don't play the game for you. They get you back into it faster. This one helps you **find your things**. Gathering materials and filling your boxes is still up to you: the mod never puts anything away for you, and it leaves food storage alone.

- Shows how much of each ingredient is in the storage boxes around the bench, or around you when you craft by hand.
- Shows recipes in full color, and under the game's CRAFTABLE filter, when what you hold and what nearby boxes hold are enough together.
- Turns the game's ingredient tiles purple when nearby boxes hold what you're missing, and highlights what they're short of.
- Makes CRAFT usable when your boxes cover everything that's missing. One click fetches those materials and starts the craft.
- Takes only the missing amounts, also when you craft several at once.
- Does the same for the repair bench, and for what you craft by hand in your own crafting screen.
- Has a switch in the window, so you can go back to the normal game at any time.

It moves items only after you click CRAFT, or OK in the list of repairs, and uses the game's own transfer. It does not change any recipe or game file, does not edit your save, and keeps no files of its own.

**Status:** crafting from nearby boxes works in single player, at benches and by hand. Playing on a dedicated server or with others has not been tried yet.

Part of the **Icarus Field Kit**: the [Icarus Field Kit app](https://github.com/javidigani/icarus-field-kit) installs these mods, keeps them up to date and turns each one on or off.

## Install with the Icarus Field Kit app (easiest)

The Icarus Field Kit app is the easiest way to install the Field Kit mods and turn them on or off. It is a small program for Windows, and it can install UE4SS for you too.

1. Download [IcarusFieldKit-Setup.exe](https://github.com/javidigani/icarus-field-kit/releases/latest/download/IcarusFieldKit-Setup.exe) and run it. Windows may warn about an unknown publisher, because the app isn't signed. To run it anyway, choose **More info**, then **Run anyway**.
2. Open **Icarus Field Kit** from the Start menu.
3. Confirm the Icarus folder it finds, or choose the folder yourself.
4. Close Icarus. If the app offers to install UE4SS, do that first. Then turn on **Bench Fetch** with its switch. The first time, that also installs it.

If you'd rather not install the app, its [releases page](https://github.com/javidigani/icarus-field-kit/releases/latest) also has a zip with the same program. Extract it into a folder of its own and open `Icarus Field Kit.exe`.

If you only want this one mod, you can install it without the app, with an AI agent or by hand:

## Install with an AI agent

If you use an AI coding agent that can work with files on your PC (for example Claude Code), paste this prompt into it:

```text
Install the Icarus bench fetch mod from https://github.com/javidigani/icarus-field-kit-bench-fetch on
this Windows PC, following the "Manual install" steps in its README.

1. Find my Icarus install through Steam (check every Steam library folder listed in
   steamapps\libraryfolders.vdf). The target folder is
   <library>\steamapps\common\Icarus\Icarus\Binaries\Win64.
2. If UE4SS is not already there (no dwmapi.dll and ue4ss folder in Win64), download the
   stable UE4SS v4.0.0 zip (UE4SS_v4.0.0.zip, not the zDEV one) from
   https://github.com/UE4SS-RE/RE-UE4SS/releases and extract dwmapi.dll and the ue4ss
   folder into Win64.
3. Copy the IcarusFieldKit_BenchFetch folder from the repository into Win64\ue4ss\Mods\, keeping its
   enabled.txt file. If the folder is already there, replace the mod's files with the new
   ones.
   If there is a folder called IcarusVanillaPlus_BenchFetch
   or IcarusBenchFetch, the mod's earlier names, rename it to
   IcarusFieldKit_BenchFetch before copying, and remove its line from Mods\mods.txt if it has one.
4. Only add new files or update this mod's own. Don't change, move or delete any existing
   game file, and don't touch my save data.
5. Before each step, tell me what you will download or copy and where, and wait for my OK.
   At the end, list every file you added so I can remove them later.
```

Then start Icarus and load into a prospect. Check the agent's steps before you approve them, as you would with any download.

## Manual install

You only copy UE4SS and this mod folder into the game's `Win64` folder by hand.

1. Download the **stable UE4SS v4.0.0** release (the `UE4SS_v4.0.0` zip, not the `zDEV` one) from
   https://github.com/UE4SS-RE/RE-UE4SS/releases
2. Extract `dwmapi.dll` and the `ue4ss` folder into
   `<Steam library>\steamapps\common\Icarus\Icarus\Binaries\Win64`.
   These are new files; no existing game file is changed.
3. Copy the `IcarusFieldKit_BenchFetch` folder from this repository into
   `...\Win64\ue4ss\Mods\`, so you end up with `...\Win64\ue4ss\Mods\IcarusFieldKit_BenchFetch\Scripts\main.lua`.
   The `enabled.txt` file inside it turns the mod on.
4. Start Icarus and load into a prospect. Open a crafting bench and pick a recipe. The nearby amounts and the switch are under the CRAFT button.

### Updating

The app updates the mod for you. If you installed it without the app:

Close Icarus and replace the mod's folder with the new one.

The folder was called `IcarusVanillaPlus_BenchFetch` before, and `IcarusBenchFetch` before that. If you have one of those, close Icarus, rename it to `IcarusFieldKit_BenchFetch`, and copy the new folder over it. If `ue4ss\Mods\mods.txt` has a line for the earlier name, delete that line. If both folders are there and turned on, only the old one runs.

### Dedicated server

The mod runs on the PC of the player who uses it and is written to need nothing on the server. Whether a server without the mod accepts its transfers has not been tried yet.

## Controls

There are no keys. Everything is in the bench's own window, and in the crafting screen of your own menu.

| Control | What it does |
| --- | --- |
| CRAFT FROM NEARBY BOXES | The switch under the CRAFT button. On by default. It is the same switch for benches and for your own crafting screen. Off, crafting works as in the normal game, and you still see the nearby amounts. |
| CRAFT | With the switch on, fetches what's missing and then crafts. |
| REPAIR FROM NEARBY BOXES | The same switch in the repair bench's list of repairs. It is separate from the one for crafting. |
| OK, in the list of repairs | With the switch on, fetches what's missing and then repairs. |

Both switches are on again after a restart of the game.

### What the tiles show

| Tile | Meaning |
| --- | --- |
| Green | You or the bench have enough, or the recipe on screen is being crafted. |
| Purple | You don't have enough, but nearby boxes hold the rest. |
| Red | Nearby boxes don't hold enough either. |

The first number on a tile is everything you can use: what you carry, what's in the bench and what's in nearby boxes. With 30 sulfur in a box, a recipe that takes 2 shows 30/2.

With the switch off, the tiles are as the game made them.

### What the list of recipes shows

The game shows a recipe in full color, and lists it under CRAFTABLE, when you and the bench hold enough for one craft. With the switch on, materials in nearby boxes count too. Recipes that also lack water, fuel or a container to fill stay gray. With the switch off, the list is as the game made it.

In the tooltip of a recipe, the amounts have the same numbers and colors as the tiles.

If a talent makes something cheaper for you, the list uses the full price until you have clicked the recipe once.

To try this without the game, download the [crafting simulation](docs/simulation.html) and open it in a browser.

### How fetching works

- Boxes within 30 m of the bench count, or within 30 m of you in your own crafting screen, and the nearest ones are used first.
- The amount is what the recipe needs for the number of crafts you chose, less what you and the bench already have. Materials that queued crafts still need are not counted as yours to use.
- Nothing is fetched unless the boxes cover everything that's missing. For repairs, OK then repairs only what you already have the materials for, as in the normal game.
- Water, power and fuel can't be fetched. If one of them is what's missing, CRAFT stays off.
- Materials go into the bench, or into your backpack when the bench has no room. Repair materials, and materials for what you craft by hand, always go into your backpack.
- If something goes wrong on the way, such as a full backpack or another player taking the materials, nothing is crafted or repaired and the window says why. What was already fetched stays with you.

The skinning bench is left out, because it takes a carcass and not materials from a box.

## Supported containers

The mod takes materials from containers that only store things, the same ones that [Icarus Box Sorting](https://github.com/javidigani/icarus-field-kit-box-sorting) works on. Neither mod needs the other.

| Kind | Containers |
|---|---|
| Crates | Wood Crate (angled and flat), Interior Wood Crate and Iron Crate, each small and medium |
| MXC | MXC Crate, MXC "Preservation" Crate |
| Cupboards | Wood Cupboard, Interior Wood Cupboard and Iron Cupboard, each small and full size |
| Cabinets | Homestead Cabinet, Large Homestead Cabinet, Medic Cabinet, Equipment Locker |
| Rustic furniture | Bookshelf, Cabinet, Dresser, Nightstand, Wardrobe, Narrow Wardrobe |
| Carved Wood furniture | Bookshelf, Cabinet, Dresser, Nightstand, Wardrobe, Narrow Wardrobe |
| Industrial furniture | Bookshelf, Display Cabinet, Dresser, Nightstand, Wardrobe |
| Brutalist furniture | Bookshelf, Display Cabinet, Dresser, Nightstand, Wardrobe |
| Art Deco furniture | Bookshelf, Dresser, Nightstand, Safe, Vault, Wardrobe |

### Why not everything with storage

The mod should save you some carrying, not run your base for you. It doesn't take from food storage, animal and plant containers, other benches and machines, or portable storage. It also has no button to empty your backpack into boxes, because putting things away is part of the game.

The list is in `IcarusFieldKit_BenchFetch/Scripts/box.lua`.

## Uninstall

Delete the `IcarusFieldKit_BenchFetch` folder. Nothing else is lost with it. To remove UE4SS entirely, delete `dwmapi.dll` and the `ue4ss` folder from `Win64`.

## Troubleshooting

Look in `...\Win64\ue4ss\UE4SS.log` for lines starting with `[IcarusFieldKit_BenchFetch]`.

- **A box isn't counted:** check that it is a [supported container](#supported-containers) within 30 m of the bench, or of you when you craft by hand. The log has a line like `counted 6 boxes in range, 6 with something in them`.
- **CRAFT stays off although all tiles are purple or green:** the queue is full, or it needs water, power, fuel or a container to fill.
- **The window says "Not moved":** the game refused the transfer. The log has a line starting with `no effect:` for each try.
- **The list of recipes ignores nearby boxes, but the rest works:** look for `the list of recipes stays as the game shows it` in the log.
- **The tiles don't turn purple, but the rest works:** look for `no purple tiles` in the log.

## Files

| Path | What it does |
| --- | --- |
| `Scripts/main.lua` | Entry point: follows the open window and runs a fetch, then the craft or the repairs |
| `Scripts/renamed.lua` | Keeps the mod from running twice while a copy under an earlier name is still turned on |
| `Scripts/bar.lua` | Tells the optional Icarus Field Kit icon bar when to light this mod's icon |
| `Scripts/window.lua` | Finds the open bench window or your own crafting screen, reads what's missing, and adds the lines and the switch |
| `Scripts/craft.lua` | The game's CRAFT buttons, on benches and in your own crafting screen |
| `Scripts/repair.lua` | The repair bench's list of repairs and its OK button |
| `Scripts/tiles.lua` | The colors of the ingredient tiles |
| `Scripts/recipes.lua` | The list of recipes: which ones nearby boxes make possible |
| `Scripts/nearby.lua`, `Scripts/contents.lua` | Counting what is in the boxes nearby |
| `Scripts/fetch.lua` | Moving the missing amounts |
| `Scripts/queue.lua`, `Scripts/items.lua` | What queued crafts still need, and the game's own item names and recipes |
| `Scripts/box.lua` | The list of supported containers |
| `Scripts/ui.lua`, `Scripts/fonts.lua`, `Scripts/sounds.lua` | The look of what is added, with the game's own fonts and sounds |
| `Scripts/tracker.lua` | Keeps track of boxes and windows without repeated scans |
| `docs/` | An interactive simulation of the crafting window, see [docs/README.md](docs/README.md) |
| `.github/` | Publishes a release with the mod's zip, started by hand from the Actions tab |
| `tests/` | Tests of fetching and of the list of recipes against a stand-in for the game: run `lua5.4 tests/fetch_test.lua` and `lua5.4 tests/recipes_test.lua` from the repository's folder |

Tested with UE4SS v4.0.0 and the December 2026 version of Icarus, crafting at benches and by hand in single player.

## How does this mod control performance impact and lag?

Icarus can lag on its own, so this mod is built to stay out of the way:

- **Boxes are only read while a bench or your own crafting screen is open.** The mod then reads one box per frame, and starts a new count 2 seconds after the last one. Otherwise no box is read.
- **No full-object scans during play.** Scanning every object in the game is what usually causes hitches in UE4SS mods. This mod scans when a world loads or is first used, for the boxes and windows that already exist. After that the game tells it when new ones appear, and it looks them up by name. The game's fonts and item tables are each found once, the first time they are needed.
- **Network traffic only when you click.** A fetch sends the server one transfer at a time and waits for its effect before the next. If the game keeps refusing them, it stops.
- **Light per-frame work.** Each frame it checks whether a bench or your crafting screen is open. The recipe's amounts are read 4 times a second, and texts and colors change only when they are different.
- **The list of recipes is checked in small steps.** The mod looks at 20 recipes per frame, after each count of the boxes. When the game marks a recipe again, the mod only repeats its last answer.
- **Nothing extra to load.** Fonts, sounds and the purple frame are the game's own.

It has not been measured on a busy dedicated server yet.

## License

Apache License 2.0, see [LICENSE](LICENSE).
