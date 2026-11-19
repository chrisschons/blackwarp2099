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
