# Agent rules

This is a time-boxed Godot test for The Black Warp. `PLAN.md` holds the milestones; `NOTES.md` holds one entry per milestone.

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
- Input actions: `move_left`, `move_right`, `move_up`, `move_down` (WASD + arrows), `boost` (Shift), `flip` (F), `primary` (J / left mouse), `special` (K / right mouse), `pause` (P). Keys use physical keycodes.
- Folders: `defs/` Resource classes, `content/` `.tres` files, `game/` gameplay, `fx/` shaders, `scenes/`, `tools/` editor scripts.
