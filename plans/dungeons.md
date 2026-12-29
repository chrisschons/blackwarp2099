# Plan: randomized dungeons

Status: **DG1–DG4d built and played. DG5 (2026-12-27: joined with the chained runs and super attacks, new difficulty curve, blocked passages) to review.** Where older notes below differ from "How a run works now", that section wins.

**Before you start:** read `AGENTS.md` and this file. Stop for review after each milestone.

**What it is:** a short dungeon run made of handmade rooms, joined in a new order each time. You explore, double back, fill in a map, pick up relics, beat a guardian and leave.

## How a run works now (DG5)

- **A run is a chain of dungeons.** Each has a new layout. Start one from the title screen (**Dungeon Run**), F8 or the P screen (**New dungeon run**), or with a chosen layout from the bench.
- **You start fresh** with Crystals and Charge shards (`start_weapons`). Three weapon slots and three summon slots; copies stack. Everything carries into the next dungeon.
- **The guardian gives weapons and summons:** three random ones, you keep one. With full slots you choose what it replaces. **From dungeon 2 (`summons_from`) summons come faster:** winning the arena also leaves three summons to pick one from, once a dungeon, and each set of three always has a copy of a summon you hold, so stacks can grow. Always taking a summon gets you to 9 or more by dungeon 5. Regular enemies never drop any. Vaults (relics) and the rest room are unchanged.
- **The first fight in a room blocks its passages** with rubble that flies apart when the last enemy dies. After that the room never closes again, even when it fills up on a later visit (`reset_after`). If nothing has died for 45 seconds and only stragglers are left, the passages open anyway.
- **The way out** is a tear beside the offers: on to the next dungeon, or leave and keep what you carry.
- **Dying ends the run.** The next starts at dungeon 1; your level stays. **Quitting** keeps the run: **Continue** on the title screen brings you back to the start of the dungeon you were in, same layout.
- **Danger** starts at 0.5 (it was 1), rises 0.08 a minute by at most 0.5, and each dungeon starts 0.35 higher. It scales the enemies waiting, the waves and the most in a room at once (`crowd_at`), the guardian's small eyes included. Waves now count everyone in the room, so new ones come as you clear.
- **Shields come later:** Husk and Ward Orb from dungeon 2, Bulwark, Warden, Toller, Kiln, Discus, Anvil and Scribe from dungeon 3 (`DungeonFoe.from_dungeon`). The big ones wait for some danger (`min_danger`).
- **Health:** each dungeon adds 15% (`health_step`). The guardian has a quarter of its 6,000 in dungeon 1 (`guardian_health`), since you fight it with your starting kit.
- **The guardian doesn't fight alone:** enemies come out of tears until it's dead. See "The guardian's fight" below.
- **Code:** `game/dungeon_run.gd` has the chain, saving and what's done in each room; `game/dungeon_room.gd` what happens in a room; `game/dungeon_offer.gd` the guardian's offers; `areas/pieces/relic_offer.gd` a vault's. All the numbers are in `content/dungeon.tres`.
- **Replaced:** the four hand-made chain rooms, their waves and their plan; random weapon drops from kills; your own gear being put aside during a run.
- **To be decided:** stacking items that change things like bomb count and fire rate.

## What Chris asked for

- Handmade rooms to start.
- Rooms vary in size and scale, with long horizontal and long vertical ones.
- Backtracking is allowed.
- A generated map, preferably.
- Short runs, 10 minutes at most.
- Fly straight through doors, no button (2026-12-26).
- Start a run with one weapon and one summon (a special). Find more during the run, up to three of each, dropped at random for now (2026-12-26).
- All grey rooms, but try things out with background layers and shapes (2026-12-26).
- Solid terrain on every side of a room, with gaps for the exits (2026-12-26).

## Decisions (proposed; confirm at the DG1 review)

- **Each room is its own `Area` scene.** You travel between rooms with a quick fade, as between areas now. Camera limits, collision, atmosphere and looks then work as they are. *Alternative:* one seamless world. It looks smoother, but `Area` assumes one size, one atmosphere and one collision bake.
- **10 minutes is a design budget, not a countdown.** No timer on screen. Aim for 6–8 minutes.
- **Every door works both ways.** The player flies freely, so any joined layout can be finished. There are no one-way drops.
- **One seed makes the whole run.** Layout, enemies and rewards each get their own random stream from it, so tuning enemies never changes a layout. The seed shows on the map and pause screens, for replays and bug reports.
- **No locks or keys in the first version** (see Later).

## Rooms

**The grid.** One cell is 1920 × 1080 (doubled in DG4b). Room sizes are whole cells. The vault is half size: 960 × 540, though it takes up a whole cell in the layout.

| Kind | Cells | Size | Per run | To make |
|---|---|---|---|---|
| Entry | 2 × 1 | 3840 × 1080 | 1 | 1 |
| Small | 1 × 1 | 1920 × 1080 | 1–4 | 3 |
| Medium | 2 × 2 | 3840 × 2160 | 0–3 | 2 |
| **Long** | 4 × 1, 5 × 1 | up to 9600 × 1080 | 1 | 2 |
| **Tall** | 1 × 4, 1 × 5 | up to 1920 × 5400 | 1 | 2 |
| Arena | 3 × 2 | 5760 × 2160 | 1 | 1 |
| Vault (relic) | 1 × 1 | 960 × 540 | 2 | 1 |
| Rest (heal) | 1 × 1 | 1920 × 1080 | 1 | 1 |
| Guardian | 3 × 2 | 5760 × 2160 | 1 | 1 |

That's **14 rooms to make, 11–12 used per run**. Agents build greybox versions; Chris reshapes and draws over them in the editor.

**The shell.** Every room has solid terrain on all four sides, so no edge is open air. Each door is a gap in it, big enough to fly through at full speed. Vary the walls' thickness and outline from room to room, as long as the gaps stay put.

**The look.** Greys only. Use the depth layers (-600, -300, -100, 200, 600) to try out big silhouettes, columns, arches, hanging shapes and framing up close. Give each room its own background idea, so they're easy to tell apart without colour. The play layer must stay the easiest thing to read.

**Doors (`DungeonDoor`, a new piece).** Each sits on a room's edge, in the middle of a cell, named by side and cell: `L0`, `R3`, `T2`. It holds:
- an `Entrance` just inside the room, with the same id;
- fly-through travel: reaching the gap takes you to the next room. You arrive just inside, and that door only works again once you've moved away from it, so you don't bounce back;
- a plug: a solid `AreaShape` saved in the scene. An unused door keeps its plug; a used one turns it off in its own `_ready`, before the Area builds collision. (A plug added in code would be missed: `find_children` skips nodes with no owner.)

A room needs at least two doors, except the guardian, vault and rest rooms, which only need one used. More doors give the generator more to work with.

**Room files:** `areas/dungeon/<id>.tscn`, listed in `content/dungeon.tres` (id, kind, size in cells, doors). It sits beside `world.tres` because the Workshop's Library test covers every `content/` subfolder. Keep the rooms out of `content/world.tres`: its tests expect every exit to have a fixed link back.

## Making a layout

1. Place the entry.
2. Grow the main path: 5–6 rooms, always including one long, one tall and one arena, in random order. Each new room joins an open door to a matching one (left to right, top to bottom) without overlapping anything.
3. End the main path with the guardian. It has exactly one door in.
4. Add three side branches: a vault, a small room leading to a vault, and a rest room.
5. Where two unused doors already face each other, join them into a loop (two at most), if the rooms are at least three doors apart the other way round. Vaults and the guardian keep one way in.
6. If any step can't fit, start again from the same seed's next attempt.

Prefer rooms not used yet this run. Try up to 12 layouts for one with a loop, since loops make backtracking better.

**Measured on the built generator (1,000 seeds; press T in the bench):**

| | Result |
|---|---|
| Layouts that failed, overlapped or had unreachable rooms | 0 |
| Straight to the guardian | about 5:40 (4:42 to 6:48) |
| Every room, with backtracking | about 7:50 (6:31 to 9:33), not counting rooms that refill |
| Has a loop | 77% |

The times are estimates: flight at 380 px/s with a 1.5× allowance for not flying straight, plus fight lengths as the test bot managed them in DG4b (22 s small, 30 s medium, 38 s long and tall, 52 s arena) and 45 s for the guardian.

A sample (one character per cell; E entry, V vault, R rest, G guardian, numbers in path order):

```
..112......
EE113V8....
....3555GGG
....3555GGG
....344444.
....V...R..
```

## Playing a run

- **Rooms fight back.** Each fight is enemies waiting in the room, then waves of the same style out of tears. All dead: the room is clear. One you leave uncleared starts over; a cleared one fills up again if you come back after 30 seconds. Vaults, the spring and the guardian stay done. Loose drops vanish when you leave a room.
- **Fights.** Rooms carry spawn markers; the run fills them from a budget by room size and distance from the entry. Each room picks **one** style, from the `WIPnotes.md` note about not mixing them:
  - *shooters:* turret, orbiter, hopper, crawler
  - *rushers:* swarmer, chaser, darter
- **Danger** starts at 1 and rises by 0.25 a minute, up to 3. It multiplies how many enemies wait in a room and how many come in its waves. The bar under the corner map shows it.
- **Doors stay open** during fights, except the guardian's, which shuts until it's dead.
- **Your kit.** You start with one weapon and one summon: the first of each you're carrying. Your other gear and relics are put aside and come back when the run ends.
- **Drops.** Killed enemies sometimes drop a weapon or a summon you don't have yet. You can hold three of each (the rest of the game allows four); once a slot is full, that kind stops dropping. Chances come in DG4, aiming for most runs to fill up by the guardian. Legendaries stay out for now.
- **Rewards.** Each vault offers two relics; take one. The rest room heals you fully, once. Health starts at 5 and nothing else heals except levelling up, so the rest room matters.
- **The guardian** is an eyeball boss: one of the four from the Moon, picked by the seed. Beating it gives a relic and opens a tear that takes you out, so there's no flight back.
- **Ending.** Winning or dying ends the run. Ink, level and scrap are kept; what you found in the run is lost. Retry starts the same seed again with one weapon and one summon. Quitting mid-run puts you back at the dungeon's door in the world.

## The map

- Drawn from the layout data, so there's no map art to make. Rooms show at their true shape and size.
- **Shown:** rooms you've visited, where you are, and a stub for each door you've seen but not used. Icons for vault, rest and guardian once visited.
- **Full map:** Tab (a new `map` action; pad View button). Tap to open and tap to close, or hold to look and let go. It pauses the game.
- **Corner map:** top right, what you've found around you. On the full map, Use (O, pad Y) turns it off or on.

## How it fits the code

| New | Does |
|---|---|
| `defs/dungeon_room_def.gd`, `defs/dungeon_def.gd` | one room's entry; the room list, counts and budgets |
| `game/dungeon_layout.gd` | seed to layout: static, no nodes, easy to test |
| `game/dungeon_run.gd` (autoload `DungeonRun`) | the current layout, room, what's cleared and taken, the gear put aside |
| `areas/pieces/dungeon_door.gd`, `spawn_marker.gd` | the two room pieces |
| `ui/dungeon_map.gd` | both maps |

**Changes to existing files (one thread at a time):**
- `game/areas.gd`: `go()` only accepts rooms in the world and saves `Progress.room`. Add a way to open a dungeon room at a door without touching `Progress.room`.
- `game/enemy.gd`: `once` enemies are remembered by area id **in the save file**. In a dungeon that would keep them dead in every later run, and the same room used twice would share them. Dungeon enemies must ask `DungeonRun` instead.
- `ui/death_screen.gd`: Retry reloads the current scene and drops the loadout. Give dungeons their own Retry and Return.
- `game/pickups.gd`: weapon and summon pickups (it has ink, scrap, surge and relics).
- `project.godot`: the autoload and the `map` action.

Load neighbouring rooms in the background so doors don't hitch. Dungeon rooms use fixed time and no weather.

## Milestones

| | Build | Chris tries |
|---|---|---|
| **DG1** (built) | Room list, layout generator, tests, a bench that draws layouts | Open `tools/dungeon_bench/dungeon_bench.tscn`, press F6 (Run Current Scene), flip through seeds. Do the shapes look fun to explore? |
| **DG2** (built) | All 14 grey rooms with background layers, doors, travel | In the bench, press Enter to fly a layout, Backspace to go back. Do size and door feel work? |
| **DG3** (built) | Full map and corner map | Get lost, then find your way back |
| **DG4** (built) | Fights, weapon and summon drops, room memory, vaults, rest, the guardian, the way out, dying and retrying | A real run; note the time |
| **DG4c** | 19 new enemies, shields only a heavy breaks, faster busy fights | Kinds mix well, tells read, frame rate |
| **DG4d** | Hazards in the terrain, with warnings | Fair, readable, a few per run |
| **DG5** | A door in the world, a guardian of its own (it borrows the midboss), room changes from play | Start to finish, three seeds |
| **DG6** | Tuning: length, budgets, rewards | Runs land at 6–8 minutes |

DG1 is code only, so it suits a cloud thread. DG2 onward needs Chris at the Mac.

## Tests

- 1,000 seeds: every layout has the right rooms, no overlaps, every room reachable, one door to the guardian, and a longest estimate under 10 minutes.
- The same seed gives the same layout, and changing enemy tables doesn't change it.
- Every room file matches its list entry (size, doors), and every door can be reached from every other by something the player's size.
- Clearing a room keeps it cleared this run, not the next, and never writes to `Progress.cleared`.

## DG1 notes

- **New files:** `defs/dungeon_room_def.gd`, `defs/dungeon_def.gd`, `content/dungeon.tres`, `game/dungeon_layout.gd`, `tests/test_dungeon_layout.gd`, `tools/dungeon_bench/`. No existing file changed.
- **To change the rooms or rules,** edit `content/dungeon.tres` in the inspector, then run the bench again.
- **Tests:** the 8 new ones pass. In the full suite 7 others fail, and the same 7 fail without DG1 (Godot 4.7 on Linux, commit 232bc68): `test_afterimage` (warm-up ghost), `test_demo_bench` (spread kills), `test_effect_timeline` (effect lengths), `test_light` (town at night), `test_terrain_piece` (float_rock_001), `test_waves` (starter wave), `test_world` (every area loads).

## DG2 notes

- **New files:** `areas/dungeon/` (14 rooms), `areas/pieces/dungeon_door.gd`, `game/dungeon_run.gd` (autoload `DungeonRun`), `tests/test_dungeon_rooms.gd`.
- **Changed:** `project.godot` (the autoload), `game/areas.gd`, the bench. In `areas.gd`, `go()`'s fade moved into `_travel()`, which the new `go_scene()` shares. Going to a world area or starting over ends the run.
- **All 14 rooms now, not six:** layouts use every kind, and a one-screen room can't stand in for a 2 × 2 cave.
- **Bigger rooms zoom out:** caves show 620 high, the arena and guardian 760, the rest 540.
- **Editing a room:** move, reshape or delete anything. Keep `size`, the doors and their gaps as `content/dungeon.tres` lists them. `tests/test_dungeon_rooms.gd` catches a hole in the wall or a blocked door.
- **Checked:** four whole runs flown door by door, both ways (every room reached, right door each time, no bouncing back, health carried, the world save untouched), and leaving for the world and back to the bench. The 5 new tests pass; the full suite has the same 7 failures as before DG1.
- **Not yet:** enemies, the starting kit, dying in a dungeon (DG4) and a way in from the world (DG5).

## DG3 notes

- **New files:** `ui/dungeon_map.gd`, `tests/test_dungeon_map.gd`. `DungeonRun` adds the map, so there's no new autoload.
- **Changed:** `project.godot` (the `map` action), `game/dungeon_run.gd`, `ui/pause_screen.gd` (shows the seed and room name in a dungeon).
- **What counts as seen:** being in a room shows all its open doors, even ones off screen in a long or tall room.
- The corner map's on/off setting lasts until the game closes; it isn't saved.
- **Checked:** the keys (tap, hold, Escape, not over the pause screen, not during a fade, not outside a dungeon) and four whole runs again. The 4 new tests pass; the full suite has the same 7 failures as before DG1.

## DG4 notes

- **Tune it in `content/dungeon.tres`:** each room's `budget`; `foes` (price, pack size, style); `budget_growth`; `weapons_max`; `drop_step`. The arena is `content/waves/dungeon-arena.tres`, the guardian `content/enemies/dungeon-guardian.tres` (the midboss with 2,400 hp).
- **New files:** `defs/dungeon_foe.gd`, `game/dungeon_fill.gd` (the rules), `game/dungeon_room.gd` (runs the room you're in), `areas/pieces/dungeon_spot.gd`, `dungeon_offer.gd`, `dungeon_spring.gd`, `ui/dungeon_end.gd`, `tests/test_dungeon_fill.gd`, and the two content files above.
- **Spots:** rooms have `DungeonSpot` markers for enemies, relics, the spring and the guardian. Move, add or delete them in the editor.
- **Moved up from DG5:** the guardian's fight and the exit tear, so a run has an end.
- **Drops:** each kill without a drop makes the next 1% likelier. Clearing the arena always gives one.
- **Heavies:** you keep the one you're carrying.
- **Doorways** have an invisible slab at the area's edge, so hoppers don't fall out and crawlers don't walk round the outside.
- **Fixed on the way, everywhere in the game:**
  - `game/enemy.gd`: an enemy that doesn't respawn still counted as alive for the rest of the frame it died in, so shots landing together killed it several times and it dropped its ink each time. Waves will give less ink and levels than before.
  - `game/areas.gd`: the Use prompt said L; the key is O.
- **Checked by a bot** that can't be hurt and never misses: four whole runs, plus dying, Retry, Return and getting your own loadout back. It took 1:30 to 3:00 a run, so real times need playing. It says nothing about difficulty.
- The 8 new tests pass; the full suite has the same 7 failures as before DG1.

## DG4b notes (after Chris's first runs)

- **Asked for:** the camera further out, every room but the vault doubled, many more enemies ramping up over time, rooms that reset or get more waves, and an eyeball boss like the Moon's.
- **His first two full runs** took 2:30 and 3:00, with about 35 s on the guardian.
- **Rooms:** the same shapes at twice the width and height, with more enemy spots. `DungeonDoor.wide` is 2 in them.
- **View height:** 860 (was 540), caves 960 (was 620), arena and guardian 1080 (was 760), vault 720 (was 540).
- **Tune it in `content/dungeon.tres`:** per room `budget`, `wave_time`, `wave_count`; for the run `danger_per_minute`, `danger_max`, `reset_after`, `foes_max`, `guardians`. Drops are rarer per kill (`drop_step`), since there are about four times the kills.
- **The guardians** are `content/enemies/dungeon-eye-a` to `-d.tres`: copies of the Moon's four with 6,000 hp, longer sight and bigger packs. The Moon's own aren't touched.
- **Shared code changed:** `game/solids.gd` works out an area's walls row by row (the arena went from 284 ms to 4 ms at this size); `game/wave_spawner.gd` can open tears in view when there's no room outside it (off by default), and no longer spreads a crawler pack out of the area.
- **Checked:** whole runs by the bot (3:40 to 4:25 each, up to 70 enemies at once) and four flown door by door. On the test machine, which is slower than the Mac and has no graphics card, the busiest fights ran below 60 fps, so watch the frame rate.
- **Tests:** all dungeon tests pass. The full suite has 8 older failures, the same 8 without any dungeon work. (Earlier notes say 7: `test_every_exit_leads_somewhere_and_back` was hidden, because each file stopped at its first failure.)

## DG4c notes: the enemies

- **Asked for:** nothing smaller than the darter, a flying snake, a jumbo snake that breaks up, shields that must be punched, one that carries a shield, a tough walker that blinks and explodes in rings, a four-legged laser tank, and a dozen of our own design.
- **All placeholders:** drawn in code. Each is a script in `behaviours/enemies/` with its numbers in `content/enemies/`.

| Enemy | What it does |
|---|---|
| Wyrm | Flying snake. Roams, stops to aim, darts |
| Jumbo Wyrm | Mid-boss size. Loses its tail in pieces as it's hurt; each is two small quick wyrms |
| Husk, Ward Orb | Shield all round. The husk charges, the orb fires fans |
| Bulwark | Carries its shield toward you, turning slowly. Its back is open. Fast bursts |
| Powderkeg | Walks, blinks, three rings of shots; one more when it dies |
| Strider | Four legs that find their own footing. A laser that locks on, and bursts from its turret. Armoured: takes a third of the damage until enough hits on its leg joints drop it, stunned for 4 s |
| Glider | Passes over you dropping bombs |
| Pinwheel | Four arms, shots in a loose spiral |
| Splitter | Bouncing crystal: breaks into three, then two each |
| Lancer | Aims, crosses the room, sticks in the wall |
| Mortar | Toad. Lobs shells over the terrain; markers show where they land |
| Jelly | Trailing tentacles, then a shock in a circle |
| Gemini | Two orbs joined by a beam that goes on and off |
| Hive | Lets out swarmers |
| Warden | Shields the enemies near it. Doesn't fight |
| Phantom | Vanishes, comes back near you, fires a diagonal cross |
| Burrower | Comes up out of the terrain where it shakes |
| Roller | Spiked wheel on floors, walls and ceilings |

- **Shields:** any heavy breaks one, not only the punch, because you may have a different heavy. Everything else bounces off.
- **Sizes:** the swarmer went from radius 6 to 13 and the chaser from 9 to 12 (the darter is 11). These are shared files, so they changed outside the dungeon too.
- **Rooms** pick 3–4 kinds of one style (`DungeonDef.kinds_min`, `kinds_max`), one big kind at most, and their waves bring the same ones. Per enemy in `content/dungeon.tres`: `weight`, `most`, `min_danger`, `big`, `cost`.
- **Fewer at once, but bigger:** 40 at most, was 70. Chris's hitch log showed 22–45 fps in busy fights. Also: effects thin out when there are many, nothing is thrown far off screen, enemies off screen aren't redrawn, enemy shots chip the walls less often.
- **Heavies and blasts** now hit body parts, not only the head.

## DG4d notes: the hazards

- **Six kinds** (`HazardDef`, in `content/dungeon.tres`; run by `areas/pieces/dungeon_hazard.gd`): heat flame, geyser (throws you up), engine burst (430 px high, half the screen), arc gate, loose spike (falls when you pass under), tentacle nest (`TentacleArm`; can be shot off, grows back).
- **The warning is each hazard's own animation:** a pilot flame, bubbling water, glowing ribs, crackling ends, a shaking spike, tentacles rearing back. (The red area that lit up first was taken out on 2026-12-27.)
- **A run uses 1–3 kinds**, a room 1–3 hazards, and about 30% of fight rooms none. Fields: `hazard_kinds_min`/`max`, `hazards_min`/`max`, `hazard_rooms`.
- **They hurt enemies too**, and terrain shelters you from them.
- **Where:** at `HAZARD` spots in the rooms (Pieces/Hazard1…). Move, turn, add or delete them; the line shows which way it fires.

## Breakables (2026-12-27)

- **Asked for:** things to destroy in the quiet parts, so a run goes quiet, breaking things, then a fight.
- **Five kinds** (`BreakableDef`, in `content/dungeon.tres`; run by `areas/pieces/breakable.gd`): urn, crystals, ink sac, pod (hangs from the ceiling), fire pot (blows up and takes what's near with it, enemies too, never you).
- **Where:** groups along the terrain in every room but the guardian's, more where nobody fights (`clusters_quiet`, `clusters_fight`: groups per cell; `cluster_min`/`max`: how many in one). They keep clear of doors, hazards, offers and the spring. The seed places them, so a layout always has the same ones.
- **What they give:** 1 or 2 ink (a fire pot none), and 1–1.5% of the super's meter each (`meter`). They have scrap set too, for when scrap drops are back on (`Tune.scrap_drops`). Broken ones stay broken for the rest of the dungeon.
- **Not enemies:** a room clears with them still standing, they don't count as kills, hazards don't break them, and homing shots and lightning only go for them with no enemy in reach.
- Enemy counts are unchanged.

## The guardian's fight (2026-12-28)

- **Asked for:** more enemies in the boss rooms, kind of crazy by dungeon 4 or 5.
- **Alive at once,** the guardian's own small eyes included (`guardian_crowd`): 8, 16, 28, 42, then 54 from dungeon 5 on. The guardian may let out its own up to a quarter past that, so it still does when the room is full.
- **Which ones:** in dungeon 1 three cheap kinds that rush you. More kinds in each dungeon. From dungeon 4 (`guardian_wild_from`) ones that shoot too, on purpose against the one-style rule of the other rooms, and a big one (hive or jumbo wyrm); a second big one from dungeon 5 (`guardian_big_at`). At most one shielded kind, and not many of it. No Wardens, as they would shield the guardian.
- **How fast:** builds up over 15 s in dungeon 1 (`guardian_build_up`), from nothing. By dungeon 5 it starts half full and takes 9 s.
- **When the guardian dies** everyone else stops, and goes in a wave spreading out from it.
- **To try one without the run before it:** in the dungeon bench, press 1 to 5 for that dungeon's guardian, with about the loadout you'd have by then.

## Mid-size enemies (2026-12-28)

- **Asked for:** a few more mid-size enemies, shielded more often, with more interesting or larger area attacks.

| Enemy | Attack | Shield | From |
|---|---|---|---|
| Weaver | Throws three spindles round you; the threads draw tight, then cut you if you're still inside | None | Dungeon 2 |
| Toller | A wave spreads from it in a circle, with two gaps. Terrain stops it | All round | Dungeon 3 |
| Kiln | Breathes a wide cone of fire that slowly follows you | A shell. Open while it breathes and 1.5 s after. Shut, nothing gets in; three punches break it | Dungeon 3 |
| Discus | Throws its shield, which hangs spinning, then flies back | In front, and none while it's thrown. Can be shot to pieces, held or flying; then it goes into a rage: fast dashes, each ending in a fan of shots | Dungeon 3 |
| Clasper | Spreads two long tentacles either side of you, then claps them shut and drags you in | None | Dungeon 2 |
| Torcher | Sprays a jet of fire that trails behind its aim; terrain it touches burns for a while | None. Its tank, at the back, takes double | Dungeon 2 |
| Conductor | Four helpers circle it: they fire one after another, then make a ring round you and all shoot inward. It calls new ones | None | Dungeon 2 |
| Gulper | Breathes in: drags you toward it and swallows shots fired into its mouth, then spits out a spread, bigger for each one | None. A heavy in the mouth chokes it | Dungeon 2 |
| Anvil | Flies over you and drops; spikes run out both ways along the ground | All over. Open for 1.7 s while stuck in the ground | Dungeon 3 |
| Scribe | Writes a line where you fly, a moment behind you; then the line burns from its start to its end | All round | Dungeon 3 |

- **Areas, not shots:** only the Conductor's helpers, the Gulper and a Discus whose shield is broken fire any.
- **A heavy still breaks every shield,** the Kiln's in three. The Kiln and the Discus can also be beaten without one, by waiting for them to open up.
- **How many:** one lot for each 24 of a room's budget, and seldom out of tears (`DungeonFoe.wave_weight`, 0.1 for these). Beside the guardian from dungeon 4, by their cost.
- **Tune them** in `content/enemies/` (each one's Brain) and `content/dungeon.tres`.

## Later

Locks and keys, secret rooms, a shop for scrap, curses, longer runs with several floors, themed room sets by biome, a daily seed, saving mid-run.
