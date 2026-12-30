# Current plans (start here)

One file per piece of work in `plans/`; finished ones move to `plans/complete/`. **Read only the plan for the task you're on, plus `AGENTS.md`.** The rest of this file is history and older milestones; don't read it unless a plan points you to it.

| Order | Plan | Status |
|---|---|---|
| 1 | `plans/complete/reset.md`: snapshot, archive the old levels, rename rooms to areas | done |
| 2 | `plans/complete/atmosphere.md`: depth from layer names, the four-control atmosphere | done |
| 3 | `plans/complete/area-template.md`: one template (`lock_camera` makes a room), five test areas | done |
| 4 | `plans/complete/backdrop-atmosphere.md`: the backdrop gets the atmosphere (depth from its name, default -1000) | done |
| 5 | `plans/complete/light.md`: light and time of day (L0 Light bench, L1 light step and presets, L2 clock, L1b overlays and gradient light, L3 light sources, L4 day and night town) | done (L5 moved to the underground plan) |
| 6 | `plans/complete/particles.md`: P1 sparks (streaks, bounce, embers, effect shader warm-up), P2 debris and dust (shards, settling, lit effects), P3 scenery emitters (AmbientEffect, polygon and edge emitters, glints), P4 wind, P5 dust clouds and a smoke column | done |
| 7 | `plans/complete/water.md`: spring water along the bottom of rail (SW1 surface and look, SW2 waves and splashes, SW3 being in the water, SW4 chop, floaters, bubbles, lamp reflections; **SW5 calmer water**: break the floater loop, chop as a look, stiffer springs, one interaction scale, limits, calm and goo presets) | done |
| 8 | `plans/complete/wisps.md`: wispy swirls around an object, no halftone (WS1 Taken: dark Ink tendrils with a bright rim, traced outline, WISP particle; WS2 Spirit: additive flame tongues on ribbons) | done |
| 9 | `plans/complete/terrain.md`: layered terrain pieces (TR1 one scene with back, base and front parts, base behind or over the player, an `occlude` setting for later; TR2 editor hints and collision from the sprite) | done (the occlusion effect: row 10) |
| 10 | `plans/complete/occlusion.md`: characters behind front art (OC1 detection and the fade, OC2 the outline pass masked by the occluder, OC3 the halftone cut, OC4 Surge, talk, two players, tuning) | done |
| 11 | `plans/rain.md`: weather, starting with rain (RN1 rain shader and bench, RN2 depth bands, gusts and sheets, RN3 weather over time: light, build, heavy, ease off, RN4 splashes, water and sound, RN5 tuning and other rains; clouds and lightning later) | RN1–RN4 done |
| 12 | `plans/waterfall.md`: flat colour, cel shaded waterfalls (WF1 the fall: Waterfall piece, FallDef, fall shader; WF2 foam, mist, spray and the pool, a cel option on the water; WF3 flying through it, sizes, far falls, sound; built so lava is a second look) | WF1–WF3 done |
| 13 | `plans/underground.md`: the underworld (UG1 depth-driven looks instead of time, UG2 the player's own light and light zones for crystal caverns and lava lakes, UG3 **lava falls and lava pools** on the waterfall and water pieces, to plan) | UG1–UG2 done |
| 14 | `plans/oil-and-tears.md`: oil slicks (OS1 the film on water and floors), oil falls and pools (OS2 creep, seam, churn, pollution), tears in reality (TR1 the tear, TR2 halo, motes, hum, cost); all in `areas/down.tscn` | OS1–OS2, TR1–TR2 done |
| 15 | `plans/sky.md`: sky over the ocean, in `areas/biome_ocean.tscn` (SK1 cloud shape, Cloud piece and Sky bench, SK2 drifting cloud field, SK3 the sun and two moons, setting only, SK4 clouds through the day, SK5 night sky and stars, SK6 shooting stars, SK7 tuning) | SK1–SK7 done |
| 16 | `plans/cloud-art.md`: painted clouds recoloured by the time of day (CA1 packed format, art shader and one cloud at noon, CA2 through the day: sunset gradient, sky bleed, night ink, rim, CA3 in the field and the ocean, generated clouds deleted, CA4 more clouds and tuning) | CA1 done, old clouds deleted |
| 17 | `plans/planet-core.md`: the planet core, a looping warp space around a glowing globe (PC1 looping area, skyway tear door, seeded landmarks; PC2 see-through outlined tendrils with contour rings, through depth; PC3 tendrils as obstacles where they cross the play layer; PC4 slow sway and pulses from the core; PC5 the globe and low gravity; **PC6–PC9 the ink-string tendrils**: PC6 bench port of the prototype (sprawling path, stacked shapes, deform in the last quarter), PC7 into the core (parallax from the globe, anchors loop, obstacles at the plane), PC8 warp tear at the end, PC9 sway, pulse, clean-up) | PC1–PC9 done (PC6–PC9 to review) |
| 18 | `plans/eyeballs.md`: eyeballs for creatures, decor and a boss (EY1 the eye: white, coloured iris art, contracting pupil, highlight, looks at you; EY2 patterns on the white; EY3 watcher enemy and decor eyes; EY4 death: X, shake, dissolve; EY5 boss eye with several blob retinas lost at damage thresholds) | EY1–EY5 done, to review (workshop area: `areas/death_valley.tscn`) |
| 19 | `plans/dungeons.md`: dungeon runs (generated layouts, map, enemies, hazards, guardian; chained, with offers, stacks and the replace screen; harder each time) | DG1–DG5 built, DG5 to play |
| 20 | `plans/super-attacks.md`: super attacks made from the summons you hold, replacing Surge (SA1 bombs and drills, shared charge level; SA2 the hunt, with the dungeon runs; SA3 Surge out; SA4 the other four types and size 3) | SA1 played; SA3 built, to review |
| 21 | `plans/flicker-speed-tests.md`: stray shots and flickering enemies, the failing tests, then speed (FS1 shots and flicker, FS2 failing tests, FS3 a steady 60 FPS, FS4 120 FPS only if wanted) | planned, waiting for go |
| later | `plans/performance.md`: a steady 120 FPS (fullscreen jitters at 120 because the game runs 105–112; Max FPS capped at 60 until then) | later |

Still open in this file: W2–W4 (wave room), MW (music-based weapon sounds), L (legendary weapons). These move to `plans/` when they're picked up next.

---

# Godot test: plan

Draft 1, 2026-11-19. A **time-boxed test** (aim: one weekend, two at most) of whether The Black Warp should move from the PixiJS build plus a custom Studio (`../theblackwarp`) to Godot. It also tests working in **Cursor** again.

The test is not a port. It moves a thin slice (one rider, one primary, one special, a few enemies, the halftone look, a weapon playground) and then answers a few questions. Stopping after the gate and staying with PixiJS is a fine result.

---

## The questions this test answers

1. **Feel:** does flying and shooting feel as good as the PixiJS build, side by side?
2. **Look:** does the halftone shader, plus one programmatic effect, look right?
3. **Editor on the laptop:** can Chris live in the Godot editor on a laptop screen, with docks hidden and a saved layout?
4. **Custom tools:** is making our own tools (the weapon playground, Resource inspectors) quick, compared with building Studio panels?
5. **Cursor:** does Cursor plus Godot work day to day (GDScript help, jumping to errors, the agent writing correct Godot 4 code)?

Answer each in the **Results** section at the bottom as you go.

---

## Rules for whoever is coding (agent or human)

- **Godot version: 4.7** (see `project.godot`). Use Godot 4 APIs only. Models often slip into Godot 3, so watch for these:
  - `await`, not `yield`
  - `signal.connect(callable)`, not `connect("signal", obj, "method")`
  - `@export`, `@onready` and `@tool`, not `export`, `onready` and `tool`
  - `CharacterBody2D` with `velocity` and `move_and_slide()` (no arguments), not `KinematicBody2D`
  - `Node2D.queue_redraw()`, not `update()`
  - `instantiate()`, not `instance()`
- **Typed GDScript** (`var speed: float = 380.0`, typed function arguments and return types).
- **2D only.** No 3D nodes.
- **Scenes and resources stay text** (`.tscn`, `.tres`) so diffs and agents can read them.
- **`../theblackwarp` is read-only reference.** Never edit it. Read numbers and behaviour from it; the file paths are given in each milestone.
- **Stop after each milestone.** Chris plays it before the next one starts. Keep a short entry per milestone in `NOTES.md` (what changed, what to try, what's next).
- **One git commit per milestone.**
- **Field names follow the new terminology** from Chris's UI notes: direct and logic-like (`min`/`max`, `on_fire`, `charges` not `orbs`, `cooldown`), no "at least" or "up to".

---

## Folder layout (target)

```
godot-game-project/
  PLAN.md            this file
  NOTES.md           one entry per milestone
  AGENTS.md          the rules above, for Cursor's agent (milestone 0)
  img/               art (player.png, pon.png, lips.png already here)
  defs/              Resource classes: weapon_def.gd, projectile_def.gd, enemy_def.gd
  content/           .tres files: weapons/, projectiles/, enemies/
  game/              player, camera, bullets, enemies, combat, slots
  fx/                shaders and effects
  scenes/            test_room.tscn, playground.tscn
  tools/             editor scripts and plugins (JSON import, playground helpers)
```

---

## Milestones

### 0. Set up Cursor and the project (about 1 hour)

- `git init`. Keep the existing `.gitignore` (it already ignores `.godot/`).
- **Cursor:** install the **godot-tools** extension (GDScript language server, debugger). In Godot's Editor Settings → Text Editor → External, turn on **Use External Editor**. Point it at Cursor with the exec flags `{project} --goto {file}:{line}:{col}`. Make sure Godot is open so the language server (port 6005 by default) is running when Cursor needs it.
- **Project settings:**
  - Renderer: switch to **Compatibility**, so a web build stays possible later. Note in NOTES.md if anything looks different.
  - Display: a sensible base size (for example 1280×720), stretch mode `canvas_items` (already set).
  - Input map:
    - move: WASD and arrows
    - `boost`: Shift
    - `flip`: F
    - `primary`: J or left mouse
    - `special`: K or right mouse
    - `pause`: P
- Write **`AGENTS.md`** with the rules section above. Cursor reads it, and so do other agents.
- **Done when:** an empty `test_room.tscn` runs with F6, and a GDScript error in Cursor jumps to the right line.

### 1. Flight and camera (half a day)

Port from `../theblackwarp/game/src/game/player.js`, `game/tuning.js` and `engine/camera.js`.

- `game/player.gd` (`CharacterBody2D`): free flight in X and Y, no gravity. Speed 380, boost ×1.5, accel 0 (instant), facing follows the mouse when the mouse is in use, otherwise the F flip with a 0.33 s cooldown (a press during the cooldown is queued for 0.25 s).
- `game/camera.gd` (`Camera2D`): follow 0.03 per frame on X and Y, look-ahead 80 in the facing direction, zoom ease 0.03. Use `position_smoothing` only if it matches the old feel; otherwise lerp by hand.
- **Tuning as an autoload** (`game/tune.gd`) with the same defaults, so numbers live in one place.
- `scenes/test_room.tscn`: a few solid shapes (`StaticBody2D` + `CollisionPolygon2D` + `Polygon2D`), one `Parallax2D` layer of decor behind, and `img/player.png` as the rider (scaled down).
- **Done when:** flying around the room next to the PixiJS build feels the same. Adjust here before going on. **Gate question 1 starts here.**

### 2. Definitions as Resources (half a day)

This is the test of "the inspector for free".

- `defs/projectile_def.gd` (`class_name ProjectileDef extends Resource`):
  - `look` (polygon points or radius), `color`, `speed`, `damage`, `radius`, `knock`, `jitter`
  - `pierce`, `life`, `inflicts`
- `defs/weapon_def.gd` (`class_name WeaponDef`):
  - `name`, `slot` (enum primary or special), `cooldown`, `proc`
  - `on_fire: Array[ProjectileDef]` (several projectiles per weapon, for the gjallarhorn later)
  - for specials: `charge_tap`, `charges_max`, `charge_every`, `full_charge` options
- `defs/enemy_def.gd`: `hp`, `radius`, `mass`, `touch_damage`, `brain` (enum), `speed`, `respawn`.
- Use `@export_group`, `@export_range(0, …)` starting at 0 (off), and short direct names. **Look at it in the inspector** and adjust names and groups until it reads cleanly. This is the "terminology all over the place" fix.
- `tools/import_json.gd` (an `EditorScript`, run from the script editor): reads `../theblackwarp/game/src/content/weapons/crystals.json`, `bomb.json` and `content/entities/dummy.json`, `drifter.json`, `swarmer.json`, and writes matching `.tres` files into `content/`. Proves old content can come across.
- **Done when:** `content/weapons/crystals.tres` opens in the inspector, grouped and readable, and changing a value there changes the game (milestone 3).

### 3. Bullets, Crystals, three enemies, hit feel (one day)

Port from `game/combat.js`, `game/behaviours/guns.js` and `game/enemies/`.

- **Bullets in one node, not one node each.** `game/bullets.gd` holds arrays (position, velocity, life, def) and draws them all in `_draw()` (or a `MultiMeshInstance2D` if `_draw()` is slow). Collisions are circle-vs-circle against enemies and against the solid shapes, like the JS. This is the known Godot way to handle bullet-hell counts.
- **Crystals** (from `crystals.json`): sustained, a shot every 0.085 s, speed 950, damage 1, radius 3, jitter 0.035, knock 30.
- **Primary slot:** holds up to 4 primaries that fire together (only Crystals now, but the slot shouldn't assume one).
- **Enemies** from the imported defs: `dummy` (stands still, respawns), `drifter` (slow figure-eight), `swarmer` (tiny, fast, jittery packs).
- **Hit feel:** knockback, white flash on hit, small hitstop, screen shake, using the tune multipliers (`shake`, `hitstop`).
- **Stress test:** a debug key that fires 2,000 bullets. Watch the FPS readout (Debugger → Monitors). Note the number in NOTES.md.
- **Done when:** shooting a swarm feels as good as PixiJS, and the stress test holds 60 fps. **Gate question 1 finishes here.**

### 4. Special slot and the Bomb (one day)

Port from `content/weapons/bomb.json`, `game/behaviours/specials.js` and the charge code in `game/abilities.js`. This is the test of conditional weapon logic ("if released at full charge, do the thing").

- **Special slot owns the charge:** tap below 0.15 s gives one bomb; holding adds a charge every 0.2 s up to 7; full charge time comes from tune (`chargeTime` 1 s). The slot has a cooldown (0.55 s). A charge meter on the HUD.
- **Bomb:**
  - throw from (10, −4): speed 400, lift 160, gravity 900, radius 7
  - fuse 2.2 s, bounces twice, then blows on the next contact
  - blast radius 110, damage 8
  - a volley's bombs come out 0.07 s apart
  - **at full charge each bomb splits into a cluster**
- Express "full charge splits" as data on the def (for example a `full_charge` sub-resource), not as hard-coded `if bomb`. Note how that felt to write compared with JSON plus behaviour code.
- **Done when:** tap, hold and full charge all behave like the PixiJS bomb.

### 5. Halftone and one programmatic effect (half a day)

Port from `../theblackwarp/game/src/engine/gfx/shaders.js` (`halftone`).

- `fx/halftone.gdshader`: a `canvas_item` shader on a full-screen `ColorRect` reading `hint_screen_texture`. Same maths: a 45° dot grid, dot size from darkness, strength 0.55, size 7.
- **One extra from the stray-thoughts list,** to see how cheap these are now. Pick one:
  - a gradient backdrop with a halftone gradient
  - a dotted pattern fill whose dot size grows with nearness (depth)
  - a metablob halftone splat on bomb blasts
- Settings exposed as shader uniforms, so they tune live in the inspector.
- **Done when:** the room looks right with halftone on, and the extra effect took under two hours. **Gate question 2.**

### 6. Weapon playground (one day)

This is the test of "custom extensions instead of a full editor".

- `scenes/playground.tscn`:
  - a grid background, the player fixed at the centre and auto-firing
  - an exported `weapon: WeaponDef` slot to drop any weapon `.tres` into
  - a small overlay with Auto-fire on/off and Clear enemies
- **Click to spawn:** pick an enemy def from a short list in the overlay, then click in the playground to add one. Optional: click an enemy to give it a status.
- **Live edits:** run it with F6 in the editor's embedded Game view. When the weapon's `.tres` is saved, the playground notices (check the file's modified time twice a second) and reloads it, so changes show while it keeps firing.
- **Trajectory preview (stretch):** a faint line showing each projectile's path.
- **Done when:** Chris can change Crystals' speed or spread in the inspector, save, and see it firing differently within a second. Note how long the playground took to build. **Gate question 4.**

### 7. Rig check (2 hours)

- A `Skeleton2D` with 3–4 `Bone2D`s. Parts are a mix of `img/pon.png` (or `lips.png`) sprites and `Polygon2D`s, the way the rig notes want.
- A short idle loop in `AnimationPlayer`, plus one part set to draw behind the player (z-index), to check the "boss engulfs the player" layering.
- **Done when:** it works without fighting the editor. No need for polish.

### 8. Laptop and Cursor review (1 hour)

- **Editor on the laptop:**
  - set the editor display scale
  - hide docks you don't use and save a layout (Editor → Editor Layout → Save)
  - turn off 3D with an Editor Feature Profile
  - try distraction-free mode
  - work in the playground for 30 minutes
- **Cursor:** note what worked and what didn't. Did the agent write Godot 3 code? Did errors jump to lines? Did completion know your Resource classes?
- **Gate question 3 and 5.**

---

## The gate

After milestone 8, fill in Results and decide:

- **All five yes:** move to Godot. The next plan covers porting the full kit (all primaries and specials, relics, statuses), the scenes and the content import, and retires the Studio shell work.
- **Feel or look is a no:** stay with PixiJS. Restyle the Studio (Tailwind + shadcn, the UI notes list), keeping what was learned here (Resource-style grouped inspectors, playground design).
- **Mixed:** write down what's blocking and decide with Claude.

---

## Results (fill in as you go)

| Question                | Answer | Notes |
| ----------------------- | ------ | ----- |
| 1. Feel                 |        |       |
| 2. Look                 |        |       |
| 3. Editor on the laptop |        |       |
| 4. Custom tools         |        |       |
| 5. Cursor               |        |       |

**Time spent per milestone:**

| Milestone | Hours | Notes |
| --------- | ----- | ----- |
| 0         |       |       |
| 1         |       |       |
| 2         |       |       |
| 3         |       |       |
| 4         |       |       |
| 5         |       |       |
| 6         |       |       |
| 7         |       |       |
| 8         |       |       |

**Bullet stress test:** 2,000 bullets at ~95–117 fps (120 Hz display; bullet step ≈2.5 ms). See NOTES.md, milestone 3.

---

# Game milestones (after the move)

Written 2026-11-20 from the design doc (Claude Project "game on", `claude/design doc`, sections 5a, 5b and 6). The design doc's phase order is now: **1. combat kit** (built in T2; left: tune it), 2. feel pass, 3. world loop. The same rules apply as above and in `AGENTS.md`: Godot 4.7, typed GDScript, text scenes, **stop after each step for Chris to play**, one `NOTES.md` entry and one git commit per step, close a scene in the editor before changing its `.tscn` on disk.

**Order (2026-11-20):** W1 (done) → **H, the other heavies** → W2, W3, W4. H is tried out in the wave room, so it needs only W1. **WS (the Workshop) comes after H3, and S (a basic sound pass) comes straight after WS6, then M (music tools and starter files).** WS, S and M are done (2026-11-20). **Next: W2–W4, then L (the four legendary weapons).** L only needs W1, WS2 and S1, so it can go first if Chris wants.

## W. The wave room

**Why:** the kit (8 primaries, 7 specials, 10 bomb types, 22 relics, 8 statuses, Surge) is built, but it has only been tried on dummies in the playground and on placed enemies. A wave room puts it under pressure: enemies spawning offscreen in growing numbers, so hold-to-fire, charge timing, proc rates and Surge are tuned while being chased. The spawner is also the wreck heart's ~90-second swarm phase later (design doc 5a), so build it to be reused, not as a one-off.

**Terminology:** the slot stays "special" (the specials are summons torn out of the Warp; the Bomb is one of them). Don't use "bomb" for anything that means specials or blasts in general (see the NOTES entry "Bomb only where it means the Bomb").

### W1. The spawner and the room (one day)

- **`WaveDef`** (`defs/wave_def.gd`, files in `content/waves/`):
  - `length` (seconds; 0 = endless)
  - `alive` (Curve): how many enemies should be alive at time t, over `ramp_time` seconds (x 0–1 = 0–`ramp_time`, y × `alive_max`); after `ramp_time` it holds the curve's end
  - `alive_max`
  - `gap_min` / `gap_max`: seconds between spawns while below the target
  - `group_min` / `group_max`: how many come out of one tear
  - `mix: Array[WaveEntry]`
  - `elites: Array[WaveElite]`
  - `quiet`: seconds of nothing at the start (default 2)
- **`WaveEntry`** (`defs/wave_entry.gd`): `enemy: EnemyDef`, `weight`, `from` / `until` (seconds; `until` 0 = to the end). Picked by weight among the entries active at time t.
- **`WaveElite`**: `enemy: EnemyDef`, `at` (seconds). One-off arrivals: the heavy dummy, the midboss.
- **`WaveSpawner`** (`game/wave_spawner.gd`, a node a room carries, `@export var wave: WaveDef`):
  - Starts when the room is entered (after `quiet`). Signals: `started`, `spawned(enemy)`, `finished` (when `length` runs out). Exposes the time, alive count, target and kills for the HUD.
  - **Where they come from:** a point just outside the camera's view (margin `Tune.wave_margin`, start at 80), inside the room, not inside a solid (`Solids.has_point`, with the enemy's radius via `push_out`), and at least `Tune.wave_min_distance` (start at 420) from the player. Try a handful of random points round the view's edge; skip that spawn if none fit.
  - **Ground enemies:** a crawler starts on the nearest terrain edge to the chosen point (`Solids.nearest_edge`); a hopper drops in from above the view. Turrets don't move, so leave them out of wave mixes for now.
  - **Telegraph:** spawns are offscreen, so show the warning on the **screen edge**: a small ink Warp-tear mark on the edge facing the spawn point for `Tune.wave_tell` (start at 0.6 s), then the enemy comes in. Use existing `Fx` pieces (ink splat, dissolve burst) for the tear; no new art. A tear right at the spawn point too, for when the camera catches it.
  - **Spawned enemies don't respawn but do drop** ink, scrap and relics (the kit needs ink for levels and the Surge meter). Today `Enemy.summon` means both "no respawn" and "no drops". Split it (for example `respawns` and `drops`, with the midboss's summons setting both off), and keep the midboss working as it does now.
  - Spawned enemies go into `Combat.current.enemies` like placed ones and are freed when they die.
- **`rooms/wave_room.tscn`**, from `rooms/room_template.tscn`: about 3200 × 1400, a floor and ceiling, two or three solids for cover and corners (a mound, a floating slab), the play kit and a `WaveSpawner`. Add it to `content/world.tres` with no exits so F8 lists it (like canyon).
- **Death:** the existing death screen. Retry restarts the wave from 0 with the same loadout; return goes to the world.
- **Done when:** in the wave room, enemies come in from offscreen behind an edge warning, the count climbs along the curve, kills drop ink, and dying then retrying starts it over.

### W2. Readout and controls (half a day)

- **HUD, in a room with a `WaveSpawner` only:** time, alive / target, kills, **DPS** (the player's damage over the last 5 s, from `Events.hit`; relic hits counted, status damage counted separately), damage taken this wave.
- **The P screen** gets a Wave section when the room has a spawner: Restart wave, Hold spawns (on/off), Ramp speed (× 0.5 / 1 / 2 / 4), and a picker for the `WaveDef` (every file in `content/waves/`). The loadout and relic sections already there stay as they are; changing the loadout mid-wave is the point.
- **Done when:** Chris can pause mid-wave, swap the loadout or add relics, change the ramp speed, resume, and see DPS change.

### W3. Three waves (half a day)

Starting numbers; Chris tunes them.

- **`swarm.tres`:** swarmers (weight 6) and drifters (2), then chasers from 30 s (2). `alive_max` 40, `ramp_time` 120, gap 0.3–0.8, groups 3–6. Endless.
- **`mixed.tres`:** chasers (3), darters (2) from 20 s, orbiters (2) from 40 s, hoppers (1) and crawlers (1) from 60 s. `alive_max` 24, `ramp_time` 180, gap 0.6–1.4, groups 1–3. Elites: heavy dummy at 90 s and 150 s, midboss at 210 s. Endless.
- **`heart.tres`** (the wreck heart's swarm phase, design doc 5a): `length` 90; builds over 60 s to `alive_max` 30, holds, `finished` at 90 s. Swarmers and chasers, darters from 30 s. This is the reuse check: the wreck will listen for `finished` to start the boss.
- **Done when:** all three play, and the heart wave ends itself at 90 s.

### W4. Tests and frame time (2 hours)

- Keep the rules static so they're testable: the target at time t (curve, `ramp_time`, hold after), the weighted pick with `from` / `until` windows, a spawn point's validity (outside the view plus margin, inside the room, not in a solid, far enough from the player). **`tests/test_wave_rules.gd`** for these; the pick test seeds its RNG and checks the ratios over many rolls (like the proc-ratio test).
- **Frame time:** the swarm wave at 40 alive with four primaries, a full-charge special and Surge running. Note the fps in `NOTES.md` next to the 2,000-bullet numbers. If it drops under 60, find out whether it's the enemies (brains, `Combat.enemies` scans, the spatial hash) or the bullets before changing anything.
- **Done when:** the tests pass and the frame time is written down.

### W done when

Chris plays three minutes of `mixed` twice with two different loadouts, and **the two runs feel different** (the design doc's phase 1 check). Then: which weapons, relics and statuses felt weak or too strong, written up in `NOTES.md` as a tuning list for the next steps.

### Not in W (on purpose)

Wave rewards, scrap chests, shrines, seals or anything else from the wreck loop (5a); new enemies; Supers; a score screen. Enemy variety and readable tells come after W, probably shaped by what the wave room shows is missing.

## H. The other heavies (next, after W1)

**Why:** the heavy slot only has the Punch. The PixiJS build had six heavies the player could pick from (`punch`, `swipe`, `longswipe`, `ram`, `uppercut`, `slam`), plus a hidden `grab`. Each is a strike with its own shape and feel, and every heavy also blocks (hold past `block_after`). The heavy is picked in the loadout like the primaries and specials (the P screen already has a heavy picker).

**Source** (read only): the PixiJS repo, `../theblackwarp` in `AGENTS.md` (on disk it is now `~/Dev/zzztheblackwarp`; ask Chris if that path isn't readable). The numbers are in `game/src/content/weapons/<id>.json` (the strike under `params`, the block under `hold.block`); the code and drawings are in `game/src/game/behaviours/heavies.js`; the list and order are in `game/src/game/weapons/heavies.js`; recorded runs are in `game/tests/heavies.test.js` and `tests/recorded/heavies.json` (scripts worth copying as play checks: a tap, fast taps, strike then block, a strike while flying into enemies).

### H1. Heavies as behaviours (half a day)

- Today `HeavySlot._strike` is the Punch, hard-coded, and `HeavyDef`'s fields are the Punch's. Give heavies their own code the same way primaries and specials have it: **`HeavyBehaviour`** (`defs/heavy_behaviour.gd`, scripts in `behaviours/heavies/`) with `strike()`, `tick()` (for strikes that last: the ram's dash, the slam's ring) and `draw()`, and `HeavyDef.behaviour`.
- **What stays in `HeavySlot` for every heavy:** the input (the shared L key with Use, as now), the cooldown, the block (hold past `block_after`: slow, shots in front bounce back), `Events.heavy`, and the shared reflect helper.
- `HeavyDef` keeps what every heavy shares (name, colour, cooldown, damage, knock, shake, hitstop, the block group). Shape numbers that only one heavy uses move into its behaviour (as `GatlingBehaviour` holds the gatling's).
- **Move the Punch** into `PunchBehaviour` with the same numbers. The T1.3 checks must still hold: a dummy from 30 to 25.5 with hitstop and the lunge, a punch reflects a shot, a block reflects a shot at half speed.
- **The player needs a dash:** the ram and uppercut move the player for a moment (the JS set `dash` time and a `dashVx` / `dashVy` velocity on the player, overriding movement). Add a small `Player.dash(time, velocity)` that the behaviours call; it respects `fixed` (the playground) and the room bounds.
- **Done when:** the Punch plays exactly as before, now through its behaviour.

### H2. The five heavies (one day)

Import their JSON (extend `JsonImport.import_heavies()` and `tools/import.tscn -- heavies`) to `content/heavies/<id>.tres`, and port each strike and its drawing:

- **Swipe** (pink): a wide claw swipe, reach 105, ±90 tall; **cuts enemy shots** near the front (within 70 of a point 45 ahead); alternates an up-swipe and a down-swipe each strike; drawn as three claw arcs. Cooldown 0.32.
- **Long swipe** (light pink): a long, flat swipe, reach 210, ±48; drawn as flat crescents sweeping from above the line to below. Cooldown 0.34.
- **Ram** (orange): a shoulder charge, a dash at 1100 for 0.16 s (keeping 30% of your vertical speed); hits each enemy it touches once along the way (radius 26), knock 700; reflects shots within 40 while dashing; sparks behind. Cooldown 0.6.
- **Uppercut** (green): a rising strike with a hop (0.09 s, 120 forward, 520 up); hits a tall box (reach 100, 150 up, 50 down) and launches enemies upward (knock 820); cuts enemy shots in that box. Cooldown 0.45.
- **Shockwave** (`slam`, blue): a ring grows from where you were to 170 over 0.28 s, hitting each enemy once as it passes (knock 600, pushed straight away from the centre) and wiping enemy shots inside it; a thump of screen shake at the start. Cooldown 0.8. Drawn as two rings.
- **Proc:** heavies are close and personal, so they should trigger relics well (the design doc gives the Chainsaw 1.5). Add `HeavyDef.proc` (start: 1.5 for all) and pass it with the hit like the weapons do. Chris tunes it.
- **Screen shake:** heavies keep their own shake (it isn't behind `Tune.blast_shake`), capped by `shake_max` like everything else.
- **Loadout:** the P screen's heavy picker lists all six (it reads `content/heavies/`). Add the heavy to the **playground's** loadout panel too.
- **Not in H:** `grab` (hidden in the JS; it was meant to become part of the block on every heavy; that's a separate decision), relics that change heavies (the old notes' drill punch and hammer), any new heavies.
- **Done when:** all six can be picked mid-wave from the P screen in the wave room, and each plays like the JS (Chris compares; the recorded scripts above are the checklist).

### H3. Tests (2 hours)

- Keep each strike's "who does it reach" as a static function and test it: the punch and swipe boxes, the long swipe's reach, the uppercut's tall box, the slam ring's radius at time t (and that it hits each enemy only once), the ram's sweep along its dash. Also that every heavy blocks, and that the Punch's numbers didn't change.
- **Done when:** the tests pass alongside the rest.

## WS. The Workshop (after H3)

**Why:** a place to build enemies, test weapons and edit effects, and where the tools' UI gets to be fun. The reasoning, the options and the workspace detail are in **`workshop-plan.md`**; read it first. The shape: a **Workshop** tab in the editor (`addons/workshop/`, like the World tab) for building, plus a **Demo** scene (`tools/workshop/demo.tscn`; called Live until WS-R1; grown from the playground) that the tab launches and drives through `EditorDebuggerPlugin` messages.

### WS0. Spike (half a day). Stop for Chris.

Three throwaway checks in 4.7, in a scratch branch or folder; nothing here is kept unless it works:

1. **The link:** an editor plugin launches a scene with `EditorInterface.play_custom_scene`, it runs in the embedded Game view, the plugin sends it a message (`EditorDebuggerPlugin` / `EngineDebugger.send_message`, e.g. "spawn chaser at x, y") and the scene sends one back (e.g. its frame time). Note what works on macOS and what doesn't.
2. **Effects in the editor:** an `Fx` running as a `@tool` node in a `SubViewport` inside a main-screen tab, looping one effect (`spark-spray`, `halftone-explosion`). Guard the hitstop code (`Combat.current`, `Tune`) for the editor. Check that the CanvasGroup shader effects draw there.
3. **The inspector:** can an `EditorInspector` be created inside the tab and edit a `.tres`? If not, the tab uses the main Inspector dock (`EditorInterface.edit_resource`).

- **Done when:** a short NOTES entry says which of the three work, and the plan is confirmed or changed (fallback: Live floats beside the editor, or everything live goes in-game, option B).

### WS1. The shell (one day)

- `addons/workshop/` main-screen plugin: the **Workshop** tab.
- **Library** column: sections for Weapons, Projectiles, Heavies, Enemies, Rigs, Effects, Statuses, Relics, Waves (read from `content/` and `rigs/`), each collapsible, with a filter. Single click previews in the workspace; double click or an edit pins (preview-tab rule).
- **Workspace area** with an empty workspace per kind (filled in WS2–WS6), the inspector beside it (per WS0), and the **Live** button (now **Demo**) that launches `tools/workshop/demo.tscn` with the message channel from WS0.
- Theme: dark, effect-yellow accent, our own icons; panels resize and remember their size.
- **Done when:** every content file shows in the Library and opens to its (empty) workspace, and Live launches and answers a ping.

### WS2. Weapons bench (one day)

- Live takes over the playground's job: loadout (heavy, primaries, specials, relics with counts), auto-fire, charge choice, Surge, click to place enemies or statuses, hot reload. The tab's weapon workspace drives it.
- **Readouts:** DPS, time to kill, shots, procs per relic, frame time.
- **Projectile shape editor** in the tab: drag `ProjectileDef.look` points; colour, tail and spin shown.
- **Done when:** Chris can tune the Spread in the Workshop and see how fast it kills a dummy row in Live, without leaving the Workshop. (A/B was built here and removed in WS-R1; see `workshop-plan.md`, open questions.)

### WS3. Effects (one day)

- The effect workspace: layers as timeline tracks (drag to retime), a looping preview over a chosen backdrop, the caller's settings as sliders (power, count, direction, colour, radius, a moving host), play as hit / muzzle / blast, send to Live.
- **Done when:** Chris can retime and retune an existing effect and watch it loop while editing.

### WS4. Enemies (one day)

- In the tab: the look or rig, with `radius`, `bite_reach` and the brain's `sight` as draggable rings.
- In Live: spawn 1 / 5 / 20, brains on or off, the trace (paths, state, tells), time to kill against the loadout, elite toggle; "send to wave".
- **Done when:** Chris can tune a chaser's speed and sight and watch five of them change behaviour live.

### WS5. Typed rig data (half a day)

- `RigPose`, `RigMotion`, `RigAim` and `RigSet` resources (in `defs/`) replace `Rig`'s Dictionaries; re-import or convert the 8 rig scenes; tests that every rig's rest pose and a pose blend give the same positions as before.
- **Done when:** the rigs play as before and their poses, motions and aims are readable in the inspector.

### WS6. Rigs (one to two days)

- Layers panel (reorder, re-parent, visible, lock, add, remove), Poses list with scrubbing, **Edit** tab (pivots, aim wedges, sockets, sets) and **Live** tab (looseness, chains, motions, wind, hit test, play speed, aim target), on-canvas handles.
- All edits go through the scene open in the editor with `EditorUndoRedoManager`; nothing rewrites a rig `.tscn` on disk.
- **Done when:** Chris can build a small new rig (three parts, a chain, an aim, two poses) without opening Godot's 2D scene view.

### WS done when

Day-to-day building and tuning (a weapon, an effect, an enemy, a rig) happens in the Workshop, and the next tuning session is faster for it.

### Not in WS (on purpose)

A node-based brain editor (only if brains get hard to write as scripts); room editing (the 2D editor and the World tab cover it); sprite editing or painting; relic and status workspaces beyond the inspector (until they're missed).

## S. Sound pass: basic SFX (after WS6)

**Why:** the game is completely silent, and it's sad to play muted. Decided 2026-11-20 (design doc phase 0b): once the editor work (the Workshop, WS) is done, get plain, functional sound effects in before more tuning, so tuning happens with sound on. This is **not** the mood pass: drones, music and the quiet night-time mix stay in the design doc's feel pass (phase 2).

**Tone:** dry and synthy, not cartoony or comic (the design doc's "not pop-comic" rule). Small and readable beats loud.

### S1. Plumbing (half a day)

- **Buses** in `default_bus_layout.tres`: `Master` → `SFX`, `Music` (empty for now), `UI`. A light limiter on `Master` so a full swarm can't clip.
- **`SoundDef`** (`defs/sound_def.gd`, files in `content/sounds/`): `streams: Array[AudioStream]` (picked at random), `volume_db`, `pitch_min` / `pitch_max` (jitter), `voices_max` (how many of this sound can play at once), `gap` (seconds before it can play again), `bus`, `positional` (2D or flat).
- **`Sfx` autoload** (`game/sfx.gd`): a pool of `AudioStreamPlayer2D` (positional) and `AudioStreamPlayer` (flat) voices (start at 24 + 8). `Sfx.play(id, at := Vector2.INF)`. Applies `voices_max` and `gap` per sound and steals the oldest voice when the pool is full. This is what stops 4 stacked primaries from turning into a wall of noise.
- **Hook up through `Events` where a signal exists** (`hit`, `kill`, `full_charge`, `boost_start`, `relic_found`, `player_died`, `heavy`, `surge_start`, `surge_end`), so combat code doesn't call sound directly. Add signals only where needed (firing, charge start, pickups, hurt) and call `Sfx` from the slot or pickup code for the rest.
- **Settings:** SFX, music and UI volume in the P screen, saved with `Progress`; a **mute** key (M). Hitstop doesn't pause sound.
- The Workshop's Live scene plays sound like the game; a mute toggle in the tab.
- **Done when:** one test sound plays on each `Events` signal, volume and mute work, and 2,000 bullets don't make 2,000 sounds.

### S2. The sounds (one day)

Placeholders first (made with an sfxr-style generator, e.g. jsfxr or ChipTone, or a CC0 pack; credit any pack in `content/sounds/CREDITS.md`). Real sounds replace them later without code changes. One `SoundDef` each:

- **Player:** each primary's fire (one per weapon, pitch-jittered; the gatling's pitch rises with spin; the chainsaw is a loop while held), special charge (a rising loop) and release (tap vs full charge differ), each heavy's strike, block, reflect, boost, flip, hurt, death and Pon's pull-back.
- **Hits and enemies:** hit, crit, kill, elite kill, enemy shot, enemy tell (chargers, darters), midboss enrage, wave tear (W1's edge warning). Status ticks quiet or none.
- **Pickups and systems:** ink, scrap, relic, level up, Surge ready / start / end (the hard stop must be heard).
- **UI:** P screen open / close, select, talk blip, room travel.
- **Done when:** a playground or Live session and a walk through a few rooms all feel right with sound on, and three minutes of the `swarm` wave isn't tiring to listen to.

### S3. Mix check and tests (2 hours)

- A **mix pass** in the wave room: the swarm wave at 40 alive with four primaries and Surge. Turn down whatever drowns the rest; the player's hurt and Surge end must always cut through.
- **Tests** (`tests/test_sfx.gd`): `voices_max` and `gap` limit plays, voice stealing picks the oldest, every `SoundDef` in `content/sounds/` has at least one stream.
- **Done when:** the tests pass and the mix notes are in `NOTES.md`.

### Not in S (on purpose)

Music, ambience and drones, room reverb or filters, Surge's music jump (all feel pass, design doc phase 2); final sound design; voices.

## M. Music tools and starter files (next, after S)

**Why:** music is fun but overwhelming. The aim is **starter files from a prompt**: Chris describes a moment ("a lonely drone for an empty wreck"), Claude makes a small, tidy starting point, and Chris opens it, listens and changes it by hand. Claude can't hear anything, so Chris does all the listening and decides. The tools and the reasoning are in the Claude Project "game on", doc `claude/sound and music tools`. This is setup plus first sketches; the real music work is the design doc's feel pass (phase 2).

**Folders:** sources go in **`audio_src/`** (with a `.gdignore`, so Godot doesn't import it): `audio_src/lmms/` (`.mmp`), `audio_src/midi/`, `audio_src/stems/`, `audio_src/prompts.md` (each starter's prompt and what came out). Only finished `.ogg` / `.wav` files go into the game, in `content/music/`.

### M1. Install and check the three tools (half a day). Stop for Chris.

Install on the Mac, one at a time, and write in `NOTES.md` what worked:

1. **music-skill** (<https://github.com/owoevan-dev/music-skill>): `/plugin marketplace add owoevan-dev/music-skill`, then `/plugin install music-skill@music-skill`. `brew install fluidsynth ffmpeg`, then `bootstrap.py --system`. Fetch **one** sound bank group to start (for example `--only band`), not all 3.4 GB. Check: a 16-bar loop renders to Ogg with loop points.
2. **lmms-mcp** (<https://glama.ai/mcp/servers/ZipseLu/lmms-mcp>, code `TypeWolf/lmms-mcp`): install LMMS (`brew install --cask lmms`), `pip install lmms-mcp`, add `python -m lmms_mcp` as an MCP server (Claude Desktop config, or `claude mcp add lmms -- python -m lmms_mcp` in Claude Code), `LMMS_PROJECTS_DIR` = `audio_src/lmms/`. Its docs are Windows-first, so check on macOS: a project it writes opens in LMMS, and `render_project` renders (if rendering fails, editing alone is still useful).
3. **PyTheory skill** (<https://github.com/kennethreitz/pytheory-skill>): `/plugin marketplace add kennethreitz/pytheory-skill`, `/plugin install composing-with-pytheory@pytheory`, `pip install pytheory`. Check: a four-chord progression comes out as MIDI and imports into LMMS.

- **Done when:** each tool has a yes / no / partly in `NOTES.md`, with what broke. Anything that doesn't work on the Mac is dropped, not fought.

### M2. Pick the key and tempo (1 hour)

- One key and tempo for the game's core loops, so the explore, combat and Surge layers fit and can cut between each other. Ask PyTheory for options that feel lonely but warm (the *Oblivion* side) and still lift into euphoric (the *Starships* side). Chris picks; write it in `NOTES.md` and in the design doc's sound section.

### M3. Four starters (half a day)

Each one small: 2–4 parts, 8–16 bars, parts named and coloured clearly (drone, pad, pulse, bass, melody), in the M2 key and tempo. Each starter comes as an **LMMS project** (lmms-mcp) where it works, plus **MIDI and stems** (music-skill) and a rendered loop.

1. **Empty wreck:** a low drone and a slow, cold pad, almost silent.
2. **Swarm room:** the same, plus a pulse and a bass. A layer on top of 1, not a new piece.
3. **Surge:** the full, bright synth version, the *Starships* moment, able to cut in on top of 2.
4. **Keyhole glimpse:** a 10-second strange sting.

- Write each prompt and any follow-ups ("darker", "half the notes") in `audio_src/prompts.md`, so a starter can be made again or varied.
- **Done when:** Chris has opened all four in LMMS, and each one is either kept to work on, sent back for a variation, or dropped.

### M4. One loop in the game (2 hours, optional)

- Put the empty-wreck loop (Ogg with loop points) on the `Music` bus from S1, playing in one cave room, to hear it in place. No layering or switching yet; that's the feel pass.
- **Done when:** it loops cleanly in the room and the music volume slider controls it.

### Not in M (on purpose)

Layered or adaptive music, switching on combat or Surge, ambience, final music, and sound effects from these tools (placeholder SFX are S2's job).

## MW. Music-based weapon sounds (next, 2026-11-21)

**Why:** the SFX pass (S) went well, and the music (M3–M6) went much better than expected: the sounds in the music beat the SFX. So the player's own weapon sounds are now made from musical material, with the same script-built pipeline as the music (`audio_src/projects/`, `compose.py` → `song.json`, music-skill render). Decided by Chris 2026-11-21; the reasoning is in the Claude Project "game on", `claude/design doc`, section 6, "Music-based weapon sounds".

**First pass: three sounds, no stacking.**
- **Primary:** one held, rhythmic loop.
- **Special:** one charge-and-release sound: guitar chords building through the charge, a bit of sparkle once fully charged, a big chord hit on release.
- **Heavy:** a guitar chord hit.
- **No stacked sounds:** holding several primaries or specials still plays one primary sound and one special sound. No per-weapon sounds or layers in this pass.

**Key and tempo:** the game key, **D minor, 120 BPM** (M2). One bar = 2 s. Chords from D minor and its relatives (Dm, F, Bb, Gm, A, C; the core progression is Dm-Bb-F-C).

**References (Chris):**
- **Fight feel:** `thrash_a` (The Hare in the Hexagon), `thrash_b` (The Elephant in the Aquarium), `mix_thrash_sparkle` (Magpie).
- **Special charge:** the doom guitar parts in `mix_doom_ambient` (Giant Sleeps) and `mix_pop_doom` (Shadow on the Mesa).
- These are for sound and feel only; none of them is in D minor 120. **Gondola over the Pit** (`projects/doom/`, starter 2) **is** in D minor 120 with the same drop-D doom guitars (`fsbs_direct` through `high_gain`), so start the guitar setup from it.
- **Primary (Chris):** not high-pitched. Subtle and rhythmic, and **the rhythm gets faster with fire-rate buffs.**

### MW1. The sources (one day). Stop for Chris.

One project, `audio_src/projects/weapons/` (`compose.py`, `brief.md`, prompts appended to `audio_src/prompts.md`). Render to `audio_src/stems/weapons/` and LMMS `audio_src/lmms/17_weapons.mmp` (stand-ins plus muted `render:` tracks, like M3).

- **Primary loop, four steps** on the 120 BPM grid: **8th notes → 16th-note triplets → 16th notes → 32nd notes.** Same sound and pitch in each, only the rhythm changes. Each step is a seamless **1-bar loop** (2 s) with loop points, plus a fuller **Surge** version of the top step. Low, muted and percussive (palm-muted chug on the low D, a low pulse, a ticking hat), not a melody; it sits under the music. Plus one short, quiet **tap** transient for fire start.
- **Special:**
  - `charge`: a doom guitar chord (Dm) swelling up, volume and filter opening, exactly `Tune.charge_time` long (1.0 s now).
  - `charge_full`: a sparkle loop (shimmer, bells, high glitter; Magpie's sparkle side), 1 bar, seamless, to hold over full charge.
  - `release`: a small chord stab (tap).
  - `release_full`: the big chord hit with a low boom under it.
- **Heavy:** 2–3 short palm-muted chord hits (different chords, e.g. Dm, Bb, A), shorter and chunkier than `release_full` so the two never blur.
- Level them against the game music (`wreck_base` −27.5 LUFS, the surge and doom loops −14): the primary loop should sit well under the doom loop.
- **Stop for Chris:** he listens to the renders (and in LMMS) and keeps, varies or redoes each before they go into the game.

### MW2. In the game (one day)

- **SoundDefs** in `content/sounds/` for each file above (`mw_primary_1`…`mw_primary_4`, `mw_primary_surge`, `mw_tap`, `mw_charge`, `mw_charge_hold`, `mw_charge_full`, `mw_release`, `mw_release_full`, `mw_heavy` with its 2–3 streams picked at random).
- **Toggle:** `Tune.music_weapons: bool` (default on), and a button in the playground and the Workshop's Live scene, so Chris can switch old/new and compare. Off = today's per-weapon `fire_*`, `charge`, `release`, `heavy_*` sounds exactly as now.
- **Primary:** one `Sfx.hold("primary", …)` voice while fire is held, whatever the number of primaries (legendaries: see "Not in MW"). Fade in on press, out fast on release (~50–80 ms). `mw_tap` on every fire start so a quick tap is heard.
  - **Step from fire rate:** the player's fire-rate multiplier (`Run` stat relics plus anything else that raises fire rate) picks the step; thresholds in `Tune` (`music_primary_steps: Array[float]`, start at 1.0 / 1.4 / 1.9 / 2.6; after MW2 three steps, 16ths / 16th triplets / 32nds at 1.0 / 1.5 / 2.2, Chris 2026-11-21). Changing step swaps the loop at the next beat, not mid-note. **Surge** always plays `mw_primary_surge`.
  - **Beat sync:** add `in_game_key: bool` to `MusicDef` (true for `game.tres` and `doom.tres`). When the current music is in the game key, start and swap the loop in phase with the music's bar (sound starts at once; its position follows the music clock). Otherwise play free. Use whichever is simpler, `AudioStreamSynchronized` or the music player's playback position, and say why in `NOTES.md`.
  - Duck the music a little (start −3 dB) while the primary loop plays.
- **Special:** `mw_charge` starts on charge start and stops on release; when it ends (at full charge) `mw_charge_hold` loops on under it, and on `Events.full_charge` `mw_charge_full` (the sparkle) plays **over** the hold, not instead (Chris 2026-11-21); both until release; release plays `mw_release` (tap) or `mw_release_full` (full). One voice each however many specials are stacked.
- **Heavy:** every heavy strike plays `mw_heavy` (one of its streams at random) instead of its own `heavy_*` sound; block and reflect stay as they are.
- **Everything else stays dry:** hits, kills, crits, enemy, pickup, Surge and UI sounds don't change.

### MW3. Mix check and tests (2 hours)

- **Mix:** the `swarm` wave at 40 alive, four primaries, fire-rate relics stacked to the top step, Surge, in a doom room and in a game-music room. Nothing clashes or turns to mud; hurt and Surge end still cut through; three minutes of held fire isn't tiring.
- **Tests** (`tests/test_music_weapons.gd`): the step for a given fire-rate multiplier; four primaries still make one primary voice; the toggle off plays the old sounds; tap vs full release picks the right sound; every `mw_*` loop loops and is a whole number of bars at 120 BPM.
- **Report, don't change:** the key and BPM of every fight piece in `audio_src/projects/` (none is in D minor 120 yet), as a list in `NOTES.md` for Chris to decide what to transpose and retime.
- **Done when:** the tests pass and Chris has compared old and new in the playground and a wave and picked one (or sent sounds back).

### Not in MW (on purpose)

Per-weapon musical sounds or layering stacked weapons; chords that follow the music's current harmony (later idea); transposing or retiming any music piece; musical hit, kill or enemy sounds. **Legendaries keep their own sounds (L) in this pass;** whether a held legendary also plays the primary loop is for Chris to decide after MW2.

## L. Legendary weapons (after W4; can go earlier)

**Why:** four named weapons requested 2026-11-20 (design doc section 5c, Claude Project "game on", `claude/design doc`): THE ??? SCYTHE, THE FROST SCEPTER, THE BURNING MACE and THE HONEY AXE. Each has its effects built in, rather than coming from relics. They're loud on purpose: a deliberate break from "deadpan, not pop-comic". What they do and look like was requested; numbers below are starting points for Chris to tune. **They reuse what's built**: the ice and burn statuses, the Tentacles lash, homing, boomerang flight, `Pickups.drop`, `Bullets.add` / `count_from`, `tools/sfx_gen.py`. No new systems beyond what L1 lists.

**Order:** the design doc puts them after the kit is tuned in the wave room, so after W2–W4. They only need W1, the Workshop's weapon bench (WS2) and the sound plumbing (S1), so they can go first if Chris wants. Stop after each step for Chris to play, one `NOTES.md` entry and one commit per step, as everywhere.

**Names:** in code and file names, `scythe`, `frost_scepter`, `burning_mace`, `honey_axe`. Display names are in capitals with the article (`WeaponDef.name = "THE ??? SCYTHE"`). The question marks are the real name (decided), not a placeholder.

### L1. What every legendary shares (half a day)

- **`WeaponDef.legendary: bool`** (default false) and **`WeaponDef.caption: String`** (the pickup line, in the relic style). In a new `Legendary` export group, so ordinary weapons don't show it.
- **One copy each:** `Run.ensure` and every place that adds a primary (the P screen picker, the Workshop bench loadout) refuse a second copy of the same legendary. Ordinary weapons still stack as now.
- **Where they come from, for now:** the P screen's primary picker and the Workshop weapon bench (both read `content/weapons/`). There are no weapon drops in a run yet, and where legendaries drop (a heart, a shrine, a scrap chest) waits for the wreck loop; don't build drops here. Mark them in the picker (the caption as a tooltip, a gold name) so they stand out.
- **`WeaponDef.scrap_multiplier: int`** (default 1). In `Combat._kill`, when `source.weapon` has one above 1 and `source.from_relic` is false, the drop's scrap is multiplied (`pickups.drop(e.position, e.def.ink, e.def.scrap * m)`). Ink is not multiplied.
- **Zero-damage hits:** the Scythe's icicles do no damage but push. Check how `Combat` treats a hit with `damage == 0` today. It must still knock back and show its hit effect, but **not** emit `Events.hit` (so no relic procs, no Surge fill, no DPS count) and not flash the enemy. Add a flag on the hit if needed (for example `ProjectileDef.harmless`, true when damage is 0 by default) rather than special-casing the Scythe.
- **Green burn:** add `content/statuses/burn_green.tres`, a copy of `burn.tres` with a green colour (`#6cff5a`-ish). Check that wherever burning enemies draw flames, the flames take the status colour; if they're hard-coded orange, make them read `StatusDef.color`.
- **Sounds:** one `SoundDef` per legendary action (listed per weapon below), made with `tools/sfx_gen.py` and kept in `content/sounds/`. Fire sounds follow the existing `fire_<id>` names.
- **Done when:** a test legendary (a copy of Crystals with `legendary` on and `scrap_multiplier` 2) can be picked once and only once, its kills drop double scrap, and a zero-damage test shot pushes a dummy without a proc or a hit flash. Delete the test weapon afterwards.

### L2. THE ??? SCYTHE (one day)

Requested: long range, a 50% chance for tentidrills to come out of the ground, icicles that do no damage (they **push enemies back, with sparkles**, decided), Super Mario-style noises, glowing purple.

- **`ScytheBehaviour`** (`behaviours/weapons/scythe.gd`), modelled on `ChainsawBehaviour` for the hold-to-swing timing and on the Swipe heavy for the arc shape:
  - While held, a sweep every `cooldown` (start 0.45 s): an arc in front, reach 170 (the chainsaw is 78), ±70°, damage 4, knock 300, `proc` 1.5. Each enemy is hit once per sweep.
  - Keep "who does a sweep reach" as a static function (point in arc), for L6.
  - Speed factor 0.85 while sweeping.
- **Icicles:** each sweep also fires the weapon's `on_fire`: `content/projectiles/icicle.tres`, 3 in a narrow fan (arc 0.25), speed 900, life 0.7, damage 0 (harmless, see L1), knock 220, radius 4, pale purple-white, a short tail. On a hit: a small spark spray (existing `Fx`) for the sparkle.
- **Tentidrills:** a 50% roll **per sweep that hits at least one enemy**. On success, 2 tentacles burst up out of the ground under the enemy that was hit (or the nearest hit one), reaching up through it.
  - Reuse the Tentacles lash: move `TentaclesBehaviour`'s lash maths (`_points`, the per-lash hit check, the drawing) into static helpers both can call, and give a lash an origin and angle instead of always the player.
  - The origin is the nearest terrain edge below the target (`Solids.nearest_edge`, within 300). With no ground in reach, start just below the target.
  - Lash damage 3, reach 200. Their hits carry the Scythe's source with `proc` × 0.5.
  - Keep the 50% as an exported field (`tentidrill_chance`).
- **Look:** a big curved blade drawn in the behaviour's `draw()`, glowing purple (`#b26bff`), with an additive glow and a purple trail along each sweep.
- **Sounds:** chiptune-style, made from scratch with `tools/sfx_gen.py`'s jump / coin / power-up style presets (sfxr-type square-wave blips; **no samples from any Nintendo game**). `fire_scythe` (a springy jump-like blip per sweep), `scythe_tentidrill` (a rising power-up), `scythe_kill` (a coin ding on each kill by the Scythe, in place of the usual kill sound). They're allowed to be brighter and louder than the rest, but keep `voices_max` and `gap` sensible so a swarm isn't a wall of dings.
- **Caption:** "THE ??? SCYTHE. Nobody knows its name. Not even the scythe."
- **Done when:** in the wave room, the Scythe sweeps at range, the icicles push enemies back with sparkles and no damage, about half the hitting sweeps bring tentidrills up from the ground, and it sounds like a bouncy old console game.

### L3. THE FROST SCEPTER (half a day)

Requested: looks frozen, causes freezing, multiplies scrap.

- A plain `WeaponDef` (no behaviour): `content/weapons/frost_scepter.tres`, cooldown 0.14, `proc` 0.6, `scrap_multiplier` 2.
- **Projectile** `frost_bolt.tres`: speed 800, damage 1.2, radius 5, `inflicts [&"ice"]`, white-blue with a frosty tail and a little cold smoke (`smoke_every`, pale blue).
- **Freezing:** `ice.tres` as it is (freezes for 1 s, then 1.5 s before it can freeze again). Don't change `ice.tres` itself for this weapon. If it needs to freeze for longer, give the Scepter its own status file.
- **Shatter:** when an enemy dies while frozen (by any weapon), a burst of ice shards (existing `Fx` sparks, ice colour) and an `ice_shatter` sound. This is where the doubled scrap is seen coming out.
- **Look:** the staff drawn at the muzzle (`main_color` ice blue), with frost mist puffs on each shot.
- **Sounds:** `fire_frost_scepter` (a cold crackle), `ice_shatter` (a glassy break).
- **Caption:** proposed "THE FROST SCEPTER. Cold to the touch. Colder to the wallet." (Chris can change it.)
- **Done when:** its hits freeze enemies, frozen enemies shatter when killed, and its kills drop twice the scrap (check against Crystals in the bench).

### L4. THE BURNING MACE (half a day)

Requested: causes burn, a strong spiked mace with green flames, looks really cool.

- **`MaceBehaviour`** (`behaviours/weapons/mace.gd`): while held, a heavy overhead swing every 0.6 s. The arc is in front, reach 110, ±80°, damage 9, knock 600, hitstop 0.05, screen shake 4. `proc` 1.5, and every hit applies `burn_green`. Speed factor 0.8 while swinging. Keep the reach as a static function for L6.
- **Burn:** `burn_green` spreads like burn does (`spread_within`), so a crowd catches green fire.
- **Look:** a big black spiked head on a heavy handle, drawn in `draw()`, wrapped in green flames that trail the swing (green smoke and sparks from `Fx`), and green embers on hit.
- **Alternative (not now):** the design doc notes it could be a heavy instead. Build it as a primary. If Chris prefers it as a heavy, the arc code moves into a `HeavyBehaviour` later.
- **Sounds:** `fire_burning_mace` (a heavy whoosh), `mace_hit` (a crunch with a flame roar).
- **Caption:** proposed "THE BURNING MACE. The flames are green. Nobody asks why."
- **Done when:** swings hit hard, enemies catch green fire and spread it, and it looks and sounds heavy.

### L5. THE HONEY AXE (one day)

Requested: spawns bees, a 35% chance to spawn a big red bee, looks goopy and yellow.

- **`HoneyAxeBehaviour`** (`behaviours/weapons/honey_axe.gd`) on a `WeaponDef` whose `on_fire` is `honey_axe.tres`, a boomerang-style projectile (copy `boomerang.tres`'s flight): `returns_after` 0.35, spin 18, damage 3, radius 10, pierce 6, `limit` 1, cooldown 0.5. It leaves a yellow honey-drip trail (`smoke_every`, honey colour, falling drips if gravity can be given to smoke; otherwise just the trail).
- **Bees:** the behaviour listens to `Events.hit`. When the source is the axe's own projectile (not a bee), it spawns 2 bees at the hit point with `Bullets.add`: `bee.tres`, small yellow-black, speed 380, homing (`home_rate` 8), a buzzy wobble (`curl_random`), life 3, damage 0.6, pierce 0.
  - **Bees never make bees:** bee hits carry their own `HitSource` (proc 0.2) that the behaviour ignores.
  - **Cap:** at most `bees_max` (start 24) bees out at once (`Bullets.count_from` on the bee source); skip spawns past it.
- **Big red bee:** a 35% roll each time bees spawn. On success, one of the two is `red_bee.tres`: three times the size, red, damage 2.5, pierce 3, life 6, `home_rate` 5. Keep the 35% as an exported field (`red_bee_chance`).
- **Look:** the axe drawn goopy and yellow, dripping. Bees are dots with a flicker of wings; the red bee is big enough to see from across the screen.
- **Sounds:** `fire_honey_axe` (a wet spinning whoosh), `bees` (a buzz loop whose volume follows how many bees are out, silent at 0), `red_bee` (a deep, low drone while one is alive).
- **Caption:** "THE HONEY AXE. Sticky. Buzzing. Do not lick."
- **Done when:** axe hits release bees that chase and sting, the cap holds in a swarm, about a third of spawns include a red bee, and bees never spawn more bees.

### L6. Tests (2 hours)

`tests/test_legendaries.gd`:

- One copy each: adding a legendary twice leaves one. Ordinary weapons still stack.
- `scrap_multiplier`: a weapon kill drops ×m scrap, a relic kill and a non-legendary kill don't, and ink isn't multiplied.
- Harmless hits: a zero-damage icicle knocks back, and `Events.hit` doesn't fire.
- The Scythe's and the Mace's arc reach (static functions): inside, at the edge, behind.
- Rolls, with a seeded RNG over many tries, like the proc-ratio test: tentidrills about 50% of hitting sweeps, red bees about 35% of bee spawns.
- Bees: bees can't spawn bees, and the bee cap holds.
- **Done when:** the tests pass alongside the rest.

### L done when

All four can be picked in the P screen and the Workshop bench, each plays the way section 5c of the design doc describes, and Chris has played each one in the `mixed` wave. Write a short tuning list in `NOTES.md` (too strong, too weak, too noisy).

### Not in L (on purpose)

Legendary drops and rarity (wait for the wreck loop), legendaries as specials or heavies, combos between two legendaries, Surge behaviour beyond what the slot already does, new enemies.
