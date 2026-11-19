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

| Question | Answer | Notes |
|---|---|---|
| 1. Feel | | |
| 2. Look | | |
| 3. Editor on the laptop | | |
| 4. Custom tools | | |
| 5. Cursor | | |

**Time spent per milestone:**

| Milestone | Hours | Notes |
|---|---|---|
| 0 | | |
| 1 | | |
| 2 | | |
| 3 | | |
| 4 | | |
| 5 | | |
| 6 | | |
| 7 | | |
| 8 | | |

**Bullet stress test:** 2,000 bullets at ~95–117 fps (120 Hz display; bullet step ≈2.5 ms). See NOTES.md, milestone 3.
