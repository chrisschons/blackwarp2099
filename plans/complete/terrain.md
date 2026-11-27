# Plan: layered terrain pieces (back, base, front in one scene)

Order: independent of `plans/complete/water.md` and `plans/complete/wisps.md`; can go before either. Two milestones (TR1, TR2). Drafted 2026-11-26.

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or the other plans. **Stop for review after each milestone:** one `NOTES.md` entry and one git commit per milestone. **Close `areas/terrain-editing.tscn` and the rock scenes in the editor before changing them on disk.**

**Why:** a terrain object (a rock, a ruin, a bone) is often more than one picture: a solid **base** you bump into, plus a **back** piece that draws behind the player and a **front** piece that draws over the player. Today that would mean three objects split across layers in the area. Instead, one scene holds all of it, so you place, move and duplicate it as one thing.

## What's already there (build on it)

- **Terrain scenes started by hand:** `areas/float_rock_001.tscn`, `areas/float_rock_002.tscn` (a `StaticBody2D` root, a `Sprite2D`, a `CollisionPolygon2D`), placed in `areas/terrain-editing.tscn`. Art in `img/terrain/`.
- **Depth layers** (`areas/depth_layer.gd`): an area's `Layers` children are named by depth (`-300`, `0 play`, `200`). `AreaTools.sort_layers` gives them z bands: **behind -200 and up, play layer -60, in front 200 and up.** The play kit (player, shots, fx) is outside `Layers` at **z 0**; fx draws under the shots at -1; enemies take `EnemyDef.layer` (-1, 0, +1).
- **The atmosphere already reaches children:** `Area` gives each layer's material to everything under it (`use_parent_material`), so a terrain piece's sprites get its layer's tint and light with no extra work. Depth 0 layers are not scaled; other layers are scaled about the camera each frame.
- **Occlusion decisions** (`claude/effects brainstorm` in the project, decided 2026-11-23): `occlude: none / outline / halftone / both` per object plus a radius; enemies and NPCs get the outline too; detected in screen space; objects that hide on entry use a simple fade instead.

## Decisions (2026-11-26)

- **One scene per terrain object**, with optional children `Back`, `Base`, `Front` (all `Sprite2D`), and the collision. Missing children are fine: a plain rock is just `Base` + collision.
- **Draw order lives inside the scene, by relative z_index.** Children keep `z_as_relative` on, so the piece works on whichever layer it sits in. Don't use a `CanvasLayer` for this (it drops out of the camera and the depth scaling).
- **Base is behind the player by default**, with a flag to put it over the player (for art whose painted edges hang past its collision, such as overhangs).
- **Occlusion is opt-in, default none.** Big solid chunks get tagged; objects with lots of see-through gaps (vines, lattices) stay `none` because they already show the player through them. TR1 only adds the setting; the effect is a later plan.

---

## TR1: the TerrainPiece

**The work:**
- **`areas/pieces/terrain_piece.gd`**, `@tool`, `class_name TerrainPiece`, `extends StaticBody2D`.
  - **Offsets relative to its layer** (constants on the class, so nothing else hard-codes numbers): `BACK := -10`, `BASE := 0`, `FRONT := 120`. On the play layer (z -60) that gives Back -70 (behind the play layer's shapes, above the -100 layer), Base -60 (behind the player at 0), Front +60 (over the player, shots, fx and enemies, under the 200 layer). Check these against the real numbers in `sort_layers` and the play kit before settling them, and note the final values in `NOTES.md`.
  - **`@export var base_over: bool = false`**: when on, `Base` takes `FRONT` instead of `BASE`. The setter re-applies straight away in the editor.
  - **`@export var occlude: Occlude = Occlude.NONE`** with `enum Occlude { NONE, OUTLINE, HALFTONE, BOTH, FADE }`, and **`@export var occlude_radius: float`** (screen pixels, used by halftone). Stored only; nothing reads them yet. Doc comment: which pieces it applies to (`Front`, and `Base` when `base_over`), and that `FADE` is for things that hide on entry.
  - **`static func z_for(part: StringName, base_over: bool) -> int`**: the offset for `&"Back"`, `&"Base"` or `&"Front"` (keeps the rule testable). `_apply()` uses it on whichever children exist (`get_node_or_null`), and runs from `_ready` and each setter.
  - **Configuration warnings:** no `Base` and no `Front` (nothing to see); collision on a piece that isn't under a depth-0 layer (scaled layers move the drawing but not the body, so solids stay on the play layer for now).
- **A starting scene:** `areas/pieces/terrain_piece.tscn` (root with the script, `Back`/`Base`/`Front` sprites with no texture, a `CollisionPolygon2D`). New terrain objects are **inherited scenes** of it, in a new folder `areas/terrain/` (e.g. `areas/terrain/rock_float_04.tscn`).
- **Convert the two rocks:** move `float_rock_001` and `float_rock_002` to `areas/terrain/` as inherited TerrainPieces (their sprite becomes `Base`), keeping their uids so `terrain-editing.tscn` still finds them. Give one of them a `Front` piece to test (a cropped piece of its own art, or any spare sprite from `img/terrain/`).
- **Try it in an area:** place both rocks under `0 play` in a test area (or the playground) and fly behind the front piece and around the base.

**Tests:** `z_for` returns the three offsets and swaps Base to `FRONT` when `base_over`; a TerrainPiece with only `Base` applies without errors; Back < Base < player z (0) < Front once added under a play layer at -60; toggling `base_over` changes `Base.z_index` and nothing else.

**Done when:** one rock scene shows a back piece behind the player, a solid base you bump into, and a front piece that draws over the player (and over enemies and shots), all moved and duplicated as one object; flipping `base_over` in the inspector puts the base over the player live in the editor. **Stop for review.**

---

## TR2: authoring comfort (small)

**The work:**
- **Editor hints:** in the editor only, a faint label or tint per part on selection (Back / Base / Front), so it's clear which sprite is which when they overlap. Off in game.
- **Collision from the sprite (optional button):** a tool button on TerrainPiece that traces `Base`'s opaque area into the `CollisionPolygon2D` (`BitMap.create_from_image_alpha` + `opaque_to_polygons`, grown slightly and simplified), for a quick first shape you then adjust by hand. If `plans/complete/wisps.md` WS1's outline tracer exists by then, reuse it.
- **A short how-to** at the top of `terrain_piece.gd`: make an inherited scene, drop art into the parts, set `base_over` and `occlude`.

**Tests:** the traced polygon of a test texture (a filled square with a transparent border) is close to the square.

**Done when:** a new terrain object takes about a minute: inherit, drop in art, trace collision, tweak. **Stop for review.**

---

## Not in this (on purpose)

The occlusion effect itself (outline, halftone, fade; a later occlusion plan that reads `occlude` and `occlude_radius`, detects in screen space and covers enemies and NPCs), solid terrain on scaled layers (background or foreground collision terrain), Y-sorting, moving or breakable terrain, grass, vines and cloth attached to pieces (the verlet and grass plans).
