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
