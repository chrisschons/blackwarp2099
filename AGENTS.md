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
- Input actions: `move_left`, `move_right`, `move_up`, `move_down` (WASD + arrows), `boost` (Space), `flip` (F), `face_left` / `face_right` (the triggers, while "Triggers set facing" is on in the P menu, the default: `game/trigger_facing.gd`), `surge` (R / either bumper), `primary` (J / left mouse), `special` (K / right mouse), `beast` (L / middle mouse / pad B), `use` (O / pad Y; separate from beast), `confirm` (Enter / pad A) and `back` (Escape / pad B) for menus and talk, `pause` (P). Keys use physical keycodes.
- **The three attacks:** **Fast** (the basic attack, not always shooting), **Heavy** (the three charged attacks: bombs, drills, tentacles…) and **Beast** (the melee; called Heavy before 2026-12-29). Use these names in everything the player sees. In code, Fast is `primary`, Heavy is `special`, Beast is `beast` (`BeastDef`, `BeastSlot`, `content/beasts/`); a Heavy is never called `heavy` in ids or files, so older notes and plans that say "heavy" mean the Beast. "Summon", "tear" and "rift" are fine for describing what a Heavy does, not as the name of the type.
- Folders (`godot-transition.md` section 3): `defs/` Resource classes, `content/` `.tres` files, `game/` gameplay, `areas/` areas (`<id>.tscn`) and `area.gd`, `rigs/` rig scenes, `fx/` shaders, `ui/` HUD and debug screens, `tools/` editor scripts and the playground (`tools/playground/`).
- Main scene: `game/boot.tscn` (opens the title screen, `ui/title_screen.tscn`: Continue a saved dungeon run, Explore, Dungeon Run, or Tutorial (`areas/tutorial/tutorial.tscn`, not one of the world's areas); on the right, scenes to try: the three rushes (`tools/rush/`), the biomes (`tools/scenery_test/`) and the dungeon hearts. Explore goes to the saved area, else the start area in `content/world.tres`, else its first area; with no areas it opens the playground). **Terms:** an **area** is a level (class `Area`, `areas/area.gd`; never shorten it to `Area2D`); a **room** is a small interior area (same class and template, `lock_camera` on, fewer layers). In docs, UI and the World editor say "area" / "room", never "scene" for a level. Areas live in `areas/` as `<id>.tscn`; each carries the play kit (`game/play.tscn`) and plays on its own. Travel between them: the `Areas` autoload (`game/areas.gd`); building them in code: `AreaTools` (`tools/areas.gd`). The old JS rooms are in `_archive/rooms_2026-11-22/` (ignored by Godot; read-only, for borrowing layouts). The tests' area: `tests/scenes/test_area.tscn`. Playground: `tools/playground/playground.tscn`. F8 in game: every area. P in game: the pause screen (loadout, relics, level). The **World** tab in the editor (`addons/world_editor`) edits areas' connections and map layout; **new areas are made by duplicating `areas/_template.tscn`** (or **New area** in the World tab, which copies it). A room: the template with `lock_camera` on, `size` one screen (960 × 540 at view 540) and the unneeded layers deleted (the template root's description says how).
- **Close a scene in the Godot editor before changing its `.tscn` on disk** (or reload it from disk after). The editor once saved an open copy over a newer file.
- `../theblackwarp` stays untouched until Chris answers the gate; freezing it (final NOTES entry, `pixi-final` tag) waits for that.
- **Tests:** gdUnit4 (`addons/gdUnit4`, v6.2.3) with suites in `tests/`. Run them from the editor's GdUnit panel, or headless:
  `GODOT_BIN=/Applications/Godot.app/Contents/MacOS/Godot bash addons/gdUnit4/runtest.sh --headless --ignoreHeadlessMode -a res://tests`
  (`--ignoreHeadlessMode` is fine for tests that don't need input events.) Test the maths, not the pictures; keep rules testable as static functions.
