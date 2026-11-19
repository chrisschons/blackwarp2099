# Notes

## Milestone 0: setup (2026-11-19)

**What changed**
- `git init`; existing `.gitignore` kept.
- Cursor: installed `geequlim.godot-tools` (v2.7.1).
- Godot Editor Settings → Text Editor → External (set by hand in the editor): Use External Editor on, exec path `/Applications/Cursor.app/Contents/MacOS/Cursor`, flags `{project} --goto {file}:{line}:{col}`.
- Project settings: renderer switched to **Compatibility** (was Forward+); base size 1280×720; stretch `canvas_items` unchanged; input map added (move, `boost`, `flip`, `primary`, `special`, `pause`); main scene set to `scenes/test_room.tscn`.
- Empty `scenes/test_room.tscn` (a single `Node2D`) and the target folders from PLAN.md.
- `AGENTS.md` with the coding rules.

**Renderer change:** nothing to compare yet (the room is empty). Re-check when the halftone shader lands in milestone 5.

**What to try**
1. Godot: Project → Reload Current Project, then open `test_room.tscn` and press F6.
2. In Cursor, open this folder with Godot still running (the language server is on port 6005). Add a typo to any `.gd` file, run it, and click the error in Godot's debugger: it should open Cursor at that line.

**Next:** milestone 1, flight and camera.

## Milestone 1: flight and camera (2026-11-19)

**What changed**
- `game/tune.gd`, autoloaded as `Tune`: every number from `tuning.js` with the same defaults, in snake_case and grouped (`flip_cooldown`, `look_ahead`, `follow_x`, `primaries_max`, `charge_time`…). Edit them live while the game runs: Scene dock → **Remote** → `Tune`.
- `game/player.gd` (`CharacterBody2D`, floating motion): speed 380, boost ×1.5, accel 0 = instant. Facing follows the mouse once you click a mouse button; J/K/F switch back to keys, where F flips with a 0.33 s cooldown and a 0.25 s queue. Same as the JS, including that a second F within ~0.08 s of a flip is lost (the queue runs out before the cooldown does). The boost flame from the beast rig shows while Shift is held.
- `game/camera.gd`: chases a guide point (player + 80 × facing), easing 0.03 per 60 fps frame converted to time (the same `ease()` as `camera.js`), zoom = view height 540 → zoom 1.33 at 720 high. Guide and view stay inside the room. Lerped by hand, not `position_smoothing`, so the numbers mean the same as in JS.
- `game/room.gd` (`Room`): room `size` (2400×1400) and `view` (540). The player and camera clamp to it.
- `scenes/test_room.tscn`: seven solid shapes, a `Parallax2D` layer of hills (scroll 0.6) and the rider sprite at the JS rig's scale (0.18 of the full-size art) and pivot.
- Physics runs at **120 Hz with physics interpolation on**, to match the JS fixed 120 Hz step.

**Not ported:** gamepad, dash, `slow`/`speedUp`, zoom zones. The `parallax` tune isn't wired up (the Parallax2D uses a fixed 0.6).

**What to try**
1. F6 in `test_room.tscn` next to the PixiJS build. Fly, boost, flip with F, then click and move the mouse around the rider.
2. If it feels off, tune live in Remote → `Tune` and tell me which numbers moved.

**Next:** milestone 2, definitions as Resources.

## Milestone 2: definitions as Resources (2026-11-19)

**What changed**
- `defs/projectile_def.gd` (`ProjectileDef`): one class for bullets, bombs and bomblets. Groups: Look (`look` points or a circle, `color`), Flight (`speed`, `jitter`, `lift`, `gravity`, `life`, `life_random`), Hit (`damage`, `radius`, `knock`, `pierce`, `inflicts`), Fuse (`fuse`, `bounces`), Blast (`blast_radius`, `blast_damage`). Every number at 0 means off, so a bullet simply leaves the bomb groups at 0.
- `defs/weapon_def.gd` (`WeaponDef`): `name`, `desc`, `color`, `slot`, `cooldown`, `proc`; Fire (`on_fire: Array[ProjectileDef]`, `from`, `inherit`). Charge and Volley groups show only when `slot` is Special.
- `defs/full_charge_def.gd` (`FullChargeDef`): what a full-charge release changes. For now: split each projectile into `split_count` × `split_into`, flying out at `split_speed` over `split_arc`. This is the data version of "a full charge splits each bomb", for milestone 4.
- `defs/enemy_def.gd` (`EnemyDef`): Body (`hp`, `radius`, `mass`, `touch_damage`, `respawn`) and `brain` (Still, Hover, Swarm). Only the chosen brain's settings show (Hover: `hover_size`, `hover_rate`, `hover_pull`; Swarm: `speed`, `sight`, `seek_push`, `jitter`, `apart`, `apart_push`, `speed_max`).
- `tools/import_json.gd` (EditorScript; open it, File → Run) calls `tools/json_import.gd`, which wrote `content/weapons/{crystals,bomb}.tres`, `content/projectiles/{crystals,bomb,bomb_cluster}.tres` and `content/enemies/{dummy,drifter,swarmer}.tres`. Projectiles are their own files, linked from the weapons.

**Import choices**
- Crystals: `fire.every` 0.085 → `cooldown`.
- Bomb: `fire.tap`/`per`/`max`/`cooldown` → `charge_tap` 0.15, `charge_every` 0.2, `charges_max` 7, `cooldown` 0.55. `fire.rate` (0.4) is dropped: the JSON note says only `cooldown` counts. `bomb.charge.every` → `volley_every` 0.07; `throw.farther`/`higher` → `volley_farther`/`volley_higher`.
- `bounces` 2 comes from the JS tune default (`bombBounce`), not the JSON. `Tune.bomb_bounce` now duplicates it; decide in milestone 4 which one wins.
- The cluster bomblet: its blast is the bomb's × the cluster's `size` 0.5 (radius 55, damage 4). It keeps the bomb's gravity.
- Hover `rate` is radians per second (`sin(t * rate)`), so `hover_rate` is too.
- Swarmer's `goHome` step is left out of the data; it will be part of the Swarm brain's code.

**What to try**
1. Open `content/weapons/crystals.tres` and `bomb.tres` in the inspector. Switch `slot` and watch Charge/Volley come and go. Open the three enemies and switch `brain`.
2. Tell me any names or groups that read badly. That's the point of this milestone.

**Next:** milestone 3, bullets, Crystals, three enemies, hit feel.
