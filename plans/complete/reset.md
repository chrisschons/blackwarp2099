# Plan: reset (areas and rooms)

Order: **reset** → `plans/complete/atmosphere.md` → `plans/complete/area-template.md`. Decided 2026-11-22.

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or the other plans for this task. Stop at each **Stop for Chris**, write one `NOTES.md` entry and make one git commit per step.


**Why:** Chris is starting environment art, and the 19 rooms ported from the JS build are in the way. Time for a clean start: snapshot everything, archive the old levels, rename the terms, then build one template (after A) and five small test areas, each testing one core thing. Decided by Chris 2026-11-22.

**Terms (Chris, 2026-11-22):**
- **Area:** a level. Class `Area` (`areas/area.gd`), folder `areas/`. (Not to be confused with Godot's `Area2D`; never shorten our class to that.)
- **Room:** a small interior area: fewer layers, maybe a single screen. **Not a separate class or template:** a room is an `Area` from the same template with `lock_camera` on and the extra layers deleted.
- In docs, UI and the World editor, say "area" and "room", never "scene" for a level (in Godot "scene" means any `.tscn`).

## R0. Snapshot (Chris, or the agent with his OK)

- Commit all current work. Tag it: `git tag pre-reset-2026-11-22`. That's the restore point.
- Optional: zip the project folder (without `.godot/`) to outside the project as `godot-game-project_2026-11-22.zip`.

## R1. Archive the old levels (1 hour)

- Move `rooms/world/` and `rooms/sandbox/` into `_archive/rooms_2026-11-22/` and add an empty `.gdignore` there, so Godot ignores it (no import, nothing loads by accident). They stay readable for borrowing layouts.
- **Keep** all code and tools: `room.gd`, `depth_layer.gd`, `room_shape.gd`, `pieces/`, the playground, the Workshop, everything in `content/`, the World editor.
- The world map, exits, saves and NPC placements point at the old room ids: **reset them** to empty (the World editor starts with no areas). Old saves are allowed to break; make loading an unknown area fail cleanly to the first area, not crash.
- `tools/room_import.gd` (JS room import) moves to the archive too; it's no longer needed.

## R2. Rename rooms to areas (half a day)

- `rooms/` → `areas/`; `Room` → `Area`, `room.gd` → `area.gd`, `RoomShape` → `AreaShape`, the `Rooms` autoload → `Areas` (`game/areas.gd`), `room_template.tscn` goes (replaced in T1). Update `extends Room` in `tools/playground/playground.gd` and `tools/workshop/demo.gd`, the World editor (`addons/world_editor`), tests, `AGENTS.md` and docs.
- Mechanical rename only: no behaviour changes. Use Godot's file moves (or fix `.uid` / `res://` paths) so nothing loses its references.
- **Done when:** the project opens with no missing-resource errors, the playground and the Workshop run, and the tests pass.

