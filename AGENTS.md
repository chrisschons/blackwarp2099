# Agent rules

This is a time-boxed Godot test for The Black Warp. `PLAN.md` starts with an index of the current plans, one file per task in `plans/`: **read only the plan for the task you're on** (plus this file); `NOTES.md` holds one entry per milestone.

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
- **`../theblackwarp` is read-only reference.** Never edit it. Read numbers and behaviour from it; the file paths are given in each milestone of `PLAN.md`.
- **Stop after each milestone.** Chris plays it before the next one starts. Keep a short entry per milestone in `NOTES.md` (what changed, what to try, what's next).
- **One git commit per milestone.**
- **Field names follow the new terminology:** direct and logic-like (`min`/`max`, `on_fire`, `charges` not `orbs`, `cooldown`), no "at least" or "up to".

## Project facts

- Renderer: Compatibility (keeps a web build possible).
- Base size 1280×720, stretch mode `canvas_items`, aspect `expand`.
- Input actions: `move_left`, `move_right`, `move_up`, `move_down` (WASD + arrows), `boost` (Space), `flip` (F), `primary` (J / left mouse), `special` (K / right mouse), `heavy` (L / middle mouse / pad B), `use` (O / pad Y; separate from heavy), `confirm` (Enter / pad A) and `back` (Escape / pad B) for menus and talk, `pause` (P). Keys use physical keycodes.
- Folders (`godot-transition.md` section 3): `defs/` Resource classes, `content/` `.tres` files, `game/` gameplay, `rooms/` room scenes and `room.gd`, `rigs/` rig scenes, `fx/` shaders, `ui/` HUD and debug screens, `tools/` editor scripts and the playground (`tools/playground/`).
- Main scene: `game/boot.tscn` (continues from the save, else the start room in `content/world.tres`, else its first room; with no rooms it opens the playground). Rooms live in `rooms/` as `<id>.tscn`; each carries the play kit (`game/play.tscn`) and plays on its own. The old JS rooms are in `_archive/rooms_2026-11-22/` (ignored by Godot; read-only, for borrowing layouts). The tests' room: `tests/scenes/test_room.tscn`. Playground: `tools/playground/playground.tscn`. F8 in game: every room. P in game: the pause screen (loadout, relics, level). The **World** tab in the editor (`addons/world_editor`) edits rooms' connections and map layout; new rooms start from `rooms/room_template.tscn`.
- **Close a scene in the Godot editor before changing its `.tscn` on disk** (or reload it from disk after). The editor once saved an open copy over a newer file.
- `../theblackwarp` stays untouched until Chris answers the gate; freezing it (final NOTES entry, `pixi-final` tag) waits for that.
- **Tests:** gdUnit4 (`addons/gdUnit4`, v6.2.3) with suites in `tests/`. Run them from the editor's GdUnit panel, or headless:
  `GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot bash addons/gdUnit4/runtest.sh --headless --ignoreHeadlessMode -a res://tests`
  (`--ignoreHeadlessMode` is fine for tests that don't need input events.) Test the maths, not the pictures; keep rules testable as static functions.
