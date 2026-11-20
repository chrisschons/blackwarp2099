# The Black Warp: Godot transition plan

Draft 2, 2026-11-19 (open questions answered; see section 10). How The Black Warp moves from the PixiJS build plus Black Warp Studio (`../theblackwarp`) to Godot 4.7 (this folder).

**Status:** the Godot test (`PLAN.md`) is through milestone 3 and promising. This plan assumes the test's gate passes. **Phase T0 is finishing the test.** Nothing below starts until the gate questions in `PLAN.md` are answered.

**Not in this plan:** the node-based world editor as a Godot plugin. It gets its own plan once the rooms exist in Godot (after T5). T5 keeps the world data it will need.

---

## 1. Principles

1. **Hard cut, not a slow port.** When the gate passes, the PixiJS build is frozen. It stays playable as the reference for "did it feel like this?", but nothing new goes into it. The Studio milestones stop.
2. **Godot is the editor.** We don't rebuild Studio panels. We build only what Godot lacks, as small tools: the playground, the in-game debug screen, and later the world editor plugin.
3. **`.tres` and `.tscn` are the source of truth** after a one-time import. JSON in `../theblackwarp` is not re-imported after its phase is done.
4. **Behaviour first, dressing later** (from the design doc). Each phase ends playable and **at least as good** as the PixiJS version of the same thing.
5. **Port in design priority, not file order:** combat kit → enemies → looks → rooms → tools → builds.
6. **Small enough to finish.** The time cap and stop rules in section 9 apply.

---

## 2. What moves, what's rewritten, what's retired

| Thing                                                             | In `../theblackwarp`                                      | Fate                                                                                                |
| ----------------------------------------------------------------- | --------------------------------------------------------- | --------------------------------------------------------------------------------------------------- |
| Design, numbers, terminology                                      | `docs/`, the design doc, content JSON                     | **Moves**                                                                                           |
| Weapons | 34 files (21 offered, 13 hidden) | The 21 offered are **imported** to `.tres`. The 13 hidden stay behind; any comes back only when needed |
| Bomb types | 10 | **All imported** as specials, playable in the playground. Which stay specials, become Supers (flare, black hole) or get cut is decided after testing |
| Relics                                                            | 22                                                        | **Imported**                                                                                        |
| Statuses | 8 | **All imported** (bleed and burn first) |
| Enemies and entities                                              | 16                                                        | **Imported** as `EnemyDef` plus brain scripts; NPC, switch and hazard become small scenes           |
| Rigs                                                              | 8                                                         | **Rebuilt** as Godot rig scenes (Skeleton2D, Polygon2D, Sprite2D)                                   |
| Sprites | 17 definitions plus `public/art/` | **Moved** into Godot's own formats (`Texture2D`, `SpriteFrames`); art copied into `img/` |
| Effects                                                           | 13                                                        | **Rebuilt** as Fx presets (Resource) on the test's `fx.gd`                                          |
| Rooms | 22 scenes plus `world.json` | **Imported** to `.tscn`; `world.json`'s order and positions, plus the exit links, kept in `WorldDef` for the world plugin |
| Shaders                                                           | `engine/gfx/shaders.js`, `shaderlib.js`                   | **Rewritten** as `.gdshader`, the same maths                                                        |
| Engine and game code                                              | `src/engine`, `src/game` (about 5,000 lines)              | **Rewritten** in GDScript                                                                           |
| Tests                                                             | about 1,400 plus recorded runs                            | **Replaced** by a small set guarding the tricky maths (section 7)                                   |
| Studio, React editors, Electron, the defs registry and migrations | `game/studio`, `game/editor`, `game/electron`, `src/defs` | **Retired**                                                                                         |

---

## 3. Architecture in Godot

Grows out of what the test already has (`game/bullets.gd`, `combat.gd`, `fx.gd`, `primary_slot.gd`, `special_slot.gd`, `defs/*.gd`).

### Folders

```
defs/        Resource classes (*_def.gd)
content/     .tres: weapons/ projectiles/ relics/ statuses/ enemies/ effects/ sprites/
behaviours/  scripts a def can point to: weapons/, enemies/, relics/
game/        player, slots, combat, bullets, fx, run state, HUD
rigs/        rig scenes (.tscn) and their parts
rooms/       one .tscn per room, plus room pieces (exit, door, entrance, zoom zone, NPC)
fx/          shaders (.gdshader) and effect scenes
ui/          HUD, pause and debug screen, dialogue
tools/       editor scripts and plugins (importers, playground helpers, later the world plugin)
tests/       gdUnit4 tests
img/         art
```

### Autoloads

- **`Tune`** (exists): live-tunable global numbers.
- **`Events`**: the signal bus for triggers:
  - `hit(source, target, info)`, `kill(source, target)`
  - `full_charge(slot)`, `boost_start`, `heavy(strike)`
  - `surge_start`, `surge_end`
  - later `crit`

  Relics, statuses and the HUD subscribe to it. This replaces the JS `when.on` wiring.

- **`Run`**: the current run's loadout: primaries, specials, the heavy, relic counts, Surge meter, ink and scrap for the run. Cleared on death or exit.
- **`Progress`**: what persists: unlocked weapons and relics, level, ink, scrap, keyholes found. Saved as JSON to `user://`.

### Definitions (Resources)

Already in the test: `ProjectileDef`, `WeaponDef`, `FullChargeDef`, `EnemyDef`. New:

- **`RelicDef`:**
  - `name` and `caption` (the dry one-liner)
  - `trigger` (enum: none or stat, `on_hit`, `on_kill`, `on_full_charge`, `on_boost`, `on_heavy`, `on_surge`)
  - `chance`, `cooldown`
  - `stat` block (fire rate, damage, shot speed, charge speed, speed)
  - `stack` block (`chance`, `count`, `damage`, `mode`: linear or diminishing)
  - `action` (a `ProjectileDef`, a status to inflict, or a behaviour script)
- **`StatusDef`:** `max_stacks`, `duration`, `tick` (damage, every), `moving_multiplier` and `moving_above` (bleed), look.
- **`EffectDef`:** an Fx preset (count, speed, life, colours, gravity, shape), replacing the effects JSON.
- **No `SpriteDef`.** Sprites use Godot's own `Texture2D` and `SpriteFrames`.

**Behaviour scripts:** any def can have an optional `behaviour: Script`. Plain weapons are pure data. Odd ones (tentacles, quake, boomerang, chainsaw) attach a script that gets the def and the slot. This is the Godot version of the JS `behaviour` field.

### Combat

- **One `Bullets` node for everything fired** (exists): packed arrays, the solid-cell grid, the enemy spatial hash, MultiMesh drawing. Extended with:
  - `pierce`, homing, boomerang return, sticking (drill spears)
  - enemy shots (a second pool or a team flag)
  - player reflection by the punch
- **Proc coefficient** on every shot, carried to anything it sets off. Relic-made damage is flagged so it can't trigger relics, except during Surge.
- **Hit pipeline** in `Combat`: damage → statuses → knockback, flash, hitstop, shake → `Events.hit` → kill check → `Events.kill` → drops.

### Rooms

- A room is a `.tscn` with a `Room` root (exists):
  - **Size and view:** `size`, `view`
  - **Look:** `bg`, `fog`, backdrop
  - **Depth:** `Parallax2D` layers, solids (`StaticBody2D` plus polygons, baked into the solid-cell grid at load)
  - **Pieces:** small reusable scenes for exits, doors, entrances, zoom zones, NPCs, enemy spawns and pickups
- **Over and behind the player:** `z_index` on layers and on rig parts (the "boss engulfs the player" note).
- **Changing rooms:** an exit names a target room and an entrance id, like the JS. A `Rooms` helper loads the target and places the player.

### Rigs

- A rig is a scene: `Skeleton2D` → `Bone2D`s, with parts as `Sprite2D` or `Polygon2D`, mixed freely.
- Animations live in `AnimationPlayer`. Code-driven wobble (bones that follow motion) goes in a small `rig.gd`.

---

## 4. Terminology (applies to every import and every new field)

From Chris's UI notes: direct, logic-like names. Every number at 0 means off.

| Old (JS or Studio)           | New                                     |
| ---------------------------- | --------------------------------------- |
| orbs, max orbs, time per orb | charges, `charges_max`, `charge_every`  |
| `fire.every`                 | `cooldown`                              |
| "at least" / "up to"         | `min` / `max`                           |
| "when it fires"              | `on_fire`                               |
| buff, blessing               | relic                                   |
| `kind: "buff"`               | `RelicDef`                              |
| bomb types                   | specials (or Supers: flare, black hole) |
| the beast's "relic" part     | trophy (proposed)                       |
| camelCase keys               | snake_case                              |

Weapon colour lives on projectiles, not weapons. About and Basics are one group. There are no description or notes fields in the inspector; notes go in this repo's docs.

---

## 5. Phases

Each phase ends with Chris playing it. Each step in a phase gets an entry in `NOTES.md` and a git commit.

### T0. Finish the test (PLAN.md milestones 4–8)

The special slot and Bomb (`ProjectileDef.bounces` wins; remove `Tune.bomb_bounce`), halftone, the weapon playground, the rig check, the laptop and Cursor review. **Gate.**

- **Done when:** all five gate questions in `PLAN.md` are answered yes.
- **On passing:** freeze `../theblackwarp` (write a final NOTES.md entry there saying so and tag the commit `pixi-final`). Update the design doc: the prototype is now in Godot.

### T1. Foundations

- **Tidy the test code:** move it into the section 3 folders, keep the git history.
- **Autoloads:** `Events`, `Run`, `Progress` (save and load to `user://`).
- **Player:**
  - health, death and respawn: death ends the run with retry or return; Pon's pull-back is a placeholder fade
  - the heavy: punch with bullet reflection
  - boost, gamepad input, zoom zones
- **Ink as experience:** ink droplets fly to the player; levels give health and damage. **Scrap** as currency.
- **HUD:** health, the charge meter, the Surge meter (empty until T2), ink and level.
- **Tests:** add gdUnit4 and write the first test (the charge rules from T0).
- **Done when:** a room plays with dying, retrying, levelling and reflecting shots, and a save survives a restart.

### T2. The combat kit

The heart of the transition. Port from `src/game/weapons/`, `behaviours/`, `effects/` and `actions/`, and from `docs/design/attacks.md`.

1. **Primaries (8):** Crystals (done), Spread, Helix, Shotgun, Gatling, Boomerang, Blades, Chainsaw. Up to `Tune.primaries_max` fire together.
2. **Specials (7):** Bomb (done in T0), Charge shards, Homing missiles, Gjallarhorn, Drill spears, Quake, Tentacles. One release fires all carried specials; each has its own cooldown.
   - **Bomb types (all 10):** mine, hole, cluster, ink, chain, flak, missiles, laser, quake and flare are imported as specials (black hole too, if it exists as a file). They're pickable in the playground but not offered in runs by default. After testing, Chris decides which stay specials, which become Supers and which are cut.
3. **Statuses (all 8):** bleed (more while moving; from Blades) and burn (from the Gjallarhorn) first, then the other six, so relics and weapons can use any of them.
4. **Relics (22),** imported:
   - stat relics, folded into the numbers weapons read
   - trigger relics on `Events`
   - stacking by `stack` block
   - the proc coefficient (Spread 0.2, Shotgun 0.3, Crystals 0.5, Chainsaw 1.5, full-charge special ×1.5)
   - no proc chains except during Surge
5. **Surge** (never built in JS; built here first):
   - a meter filled by kills, ink and close hits
   - player-triggered, lasting 5–8 s, then a hard stop
   - each weapon surges its own way
   - an ink-wash palette flip
   - relics can feed it
6. **Playground upgrades:**
   - pick any carried primaries, specials and relics with counts
   - click an enemy to apply a status
   - trajectory lines
7. **Tests** for the maths: the proc ratio, stacking (linear and diminishing), `perStack` growth, no chains (and Surge lifting it), charge tap, half and full, bleed while moving.

- **Done when:** every primary with every special, and a few relic stacks, play at least as well as PixiJS. **Design doc phase 3 check: two runs feel different.**

### T3. Enemies

Port from `src/game/enemies/` and `content/entities/`.

- **Brains as behaviour scripts:** dummy, drifter and swarmer (done), plus turret, chaser, bigdummy, darter, orbiter, crawler (multi-part, follows the terrain outline), hopper and midboss (summons, enrage below half health).
- **Enemy shots** through `Bullets` with a team flag; the punch reflects them.
- **Drops:** ink, scrap, the odd relic from elites.
- **Over and behind the player** on large enemies.
- **Projectile look** for enemies: polygons first.
- **Done when:** the swarm room and the midboss play like PixiJS.

### T4. Looks

- **Rigs (8):** rebuilt as rig scenes. Enemies and the rider use them.
- **Sprites:** art copied into `img/` as `Texture2D`; animated ones as `SpriteFrames`. No custom sprite definition.
- **Effects (13):** `EffectDef` presets on `fx.gd`. GPU particles only where the CPU version is too slow.
- **Shaders:**
  - halftone (done in T0)
  - atmosphere and fog from `engine/atmosphere.js`
  - the ink look
  - gradients and pattern fills for backdrops (dot size by depth)
  - one programmatic effect from the stray-thoughts list (metablob halftone, thick-outline blobs)
- **Done when:** the test room plus one real room look as good as PixiJS with halftone on.

### T5. Rooms and the world

- **Importer** (`tools/import_rooms.gd`): each `src/scenes/*.json` becomes `rooms/<id>.tscn`:
  - shapes become solids or decor on their layer, with `rough` outlines kept
  - layers become `Parallax2D` (several images per depth layer allowed, for the "way back might have 5 images" note)
  - backdrop, exits, entrances, zoom zones, NPCs and enemy placements become room pieces
- **World data:** `world.json`'s `order` and `positions` become `content/world.tres` (a `WorldDef`), along with each room's exit links (room, entrance, target). The game doesn't need positions; the world plugin will. Keep room creation and exit wiring in small helper functions (`tools/rooms.gd`), so the plugin can call the same code later.
- **Interaction and dialogue:** NPC lines, door prompts, the speech bubble.
- **Progress:** "once" enemies stay dead, found items remembered.
- **Room editing happens in Godot's 2D editor from here on.** That covers asset drag and drop, layers, the scene tree, quick filters and parallax preview.
- **Done when:** you can travel the whole current world from `canyon` through every exit and back, and a room edited in Godot plays correctly.

### T6. Tools

Only what Godot doesn't already give us (section 8 maps the UI notes).

- **In-game P screen:** pause, then a weapon and relic debug screen: check items, set stacks, set level. Replaces the old debug panel's dropdowns.
- **Playground, final:** spawn tool, statuses, A/B comparison of two weapon versions side by side (the "AB mode needs more work" note).
- **Editor setup for the laptop:**
  - a saved editor layout
  - an Editor Feature Profile with 3D off
  - Tabler-style icons where we add tool buttons
- **The node-based world editor plugin:** separate plan, starts here. **Decided scope:** it creates new room scenes from a template, creates and edits the connections between them (exits and entrances on both sides), and lays rooms out on the world map.
- **Done when:** day-to-day tuning and testing doesn't miss anything from the Studio.

### T7. Builds and retirement

- macOS export (the player build), and a web export check on the Compatibility renderer.
- Archive `../theblackwarp`: README pointing here, tag `pixi-final`. Don't delete it.
- Update the design doc, section 9 (source index) and phase table.
- **Done when:** someone else can play the Godot build from a link or an app, and the PixiJS repo is archived.

---

## 6. Rules for coding (additions to AGENTS.md)

- Everything in `AGENTS.md` still holds: **Godot 4.7 APIs only,** typed GDScript, 2D only, text scenes and resources, one commit per step, stop for Chris after each step.
- **`../theblackwarp` is read-only reference** and frozen after T0.
- **Close a scene in the Godot editor before changing its `.tscn` on disk,** or reload it from disk afterwards. The editor saved an old open copy over a new file once during the test (milestone 3). Prefer building or changing rooms through importer and editor scripts over hand-editing big `.tscn` files.
- **New fields follow section 4.** Every number at 0 means off. Group with `@export_group`; show settings only when they apply (as `WeaponDef` does for specials).
- **Parity:** when porting a behaviour, state the JS file and function it comes from in the commit message, and note in NOTES.md any deliberate difference.
- **Performance:** anything that can number in the hundreds (shots, ink droplets, sparks) goes through a pooled node with packed arrays, not one node each. Note the frame-time readout after each combat step.
- **Godot MCP:** optional. Add one (for example Coding-Solo/godot-mcp) if pasting runtime errors back to the agent becomes a chore. Running `godot --headless --path . --quit` catches script errors without it.

---

## 7. Testing

- **gdUnit4** for unit tests in `tests/`. Run them from the editor or the command line.
- **Test the maths, not the pictures:** charge rules, the proc ratio, stacking, the no-chains rule, status ticks, Surge's rule lift, save and load round trips.
- **A few recorded runs** for determinism, using a fixed 120 Hz step and a seeded RNG (as in the JS `engine/rng.js`): fire a weapon for N steps into a dummy and compare total damage and hits. One recording per weapon is enough. Don't rebuild the 1,400.
- **Play checks** stay the main test: Chris plays each phase next to the frozen PixiJS build until T5, then on its own.

---

## 8. Chris's UI notes after the move

| Note                                                                                                  | After the move                                                                                   |
| ----------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------ |
| Laptop: economical with space                                                                         | Saved editor layout, 3D off, distraction-free mode (T0 review, T6)                               |
| Tailwind or shadcn?                                                                                   | Not needed                                                                                       |
| Multiple worlds and maps                                                                              | `WorldDef` per map (T5); world plugin later                                                      |
| Single-line tabs, VS Code-style scrollbar; thinner, darker scrollbars                                 | Godot's own tabs; editor theme settings                                                          |
| Remove colour dots; no favourites or pinning                                                          | Not present                                                                                      |
| Help takes too long to appear                                                                         | Editor tooltip delay setting                                                                     |
| Tabler icons                                                                                          | Only for our own tool buttons                                                                    |
| Terminology all over the place                                                                        | Section 4, applied in every def                                                                  |
| App stalls on quit; UI overflows; min window size; text selection in UI                               | Gone with the custom app                                                                         |
| Node editor for some logic                                                                            | Only if missed after T2; Godot's GraphEdit if so                                                 |
| Enemies have one Look: polygon, sprite or rig; rigs mix sprites and polygons                          | Rig scenes (T4)                                                                                  |
| No description or notes fields                                                                        | Section 4                                                                                        |
| Explorer collapses when an item opens                                                                 | Godot docks; saved layout                                                                        |
| Combine rig and enemy editors? Mob, miniboss and boss editors?                                        | An enemy is a def plus a rig scene; complexity comes from the brain script, not separate editors |
| Mob projectile editor (polygons)                                                                      | `ProjectileDef` with a polygon `look` (T3)                                                       |
| Weapon settings: tap window, cooldown, charges shared                                                 | `Tune` and the slots own shared timing; weapon defs keep only their own (T0, T2)                 |
| Orbs become charges                                                                                   | Section 4                                                                                        |
| Weapon doesn't need colour; projectiles do                                                            | Section 4                                                                                        |
| Defaults, optional features start at 0 (off)                                                          | Every number at 0 means off                                                                      |
| Weapon inspector: settings and projectile sub-tabs; projectile editor; several projectiles per weapon | `WeaponDef` plus linked `ProjectileDef`s (done in the test)                                      |
| Weapon test space: grid, player at centre, auto-fire, click to spawn                                  | The playground (T0, T2, T6)                                                                      |
| AB mode                                                                                               | Playground A/B (T6)                                                                              |
| Auto-loop attack; trajectory visuals; click to apply status                                           | Playground (T2)                                                                                  |
| Scene editing: layer panel, asset drag and drop, more parallax                                        | Godot's 2D editor plus room pieces (T5)                                                          |
| Pop-out play stays linked and editable                                                                | Godot's embedded or floating game view with the remote inspector                                 |
| Over or behind the player                                                                             | `z_index` (T3, T4)                                                                               |
| P pause debug screen                                                                                  | T6                                                                                               |
| Halftone, gradients, pattern fills, programmatic effects                                              | Shaders (T0, T4)                                                                                 |

---

## 9. Risks, time cap and stop rules

- **The trap is changing engines to avoid making the game.** Each phase must end playable and better.
- **Time cap:** Chris sets a weekly cap (the design doc still has it blank). **Stop rule:** if T2 (the combat kit) isn't playable within **4 weeks** of sessions, stop and decide with Claude whether to cut scope or go back. The frozen PixiJS build is the fallback until T5 is done.
- **Web build: kept (decided).** The project stays on the **Compatibility** renderer so it can always export to the web. Every shader and effect must work there, so check new effects in a web export, not just in the editor. The web build is heavier and slower to load than PixiJS, which is accepted.
- **Godot 3 slips** in AI-written code: `AGENTS.md` pins 4.7. Review diffs for `yield`, `instance()`, `KinematicBody2D` and string-based `connect`.
- **Editor overwrites:** see section 6.
- **Two codebases:** none after T0. The PixiJS repo is reference only.

---

## 10. Decisions (answered 2026-11-19)

1. **Bounces:** `ProjectileDef.bounces` wins; `Tune.bomb_bounce` is removed (T0).
2. **Statuses:** all 8 come across (T2).
3. **Bomb types:** all 10 come across as specials, pickable in the playground. Which stay specials, become Supers or get cut is decided after testing (T2).
4. **Sprites:** Godot's own formats (`Texture2D`, `SpriteFrames`); no `SpriteDef` (T4).
5. **Web build:** kept. The project stays on the Compatibility renderer (section 9).
6. **World plugin:** creates room scenes and the connections between them, as well as the map layout. T5 prepares for it; T6 plans it.
7. **Hidden weapons** (bow, lasers, whip, flamethrower and the rest): none come back now; each is added back only when needed. The design doc's parked list stands over the longer list in Chris's 2026-11-19 notes.

## 11. Open questions

- None right now. Add new ones here as phases raise them.
