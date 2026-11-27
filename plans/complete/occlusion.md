# Plan: occlusion (outline, halftone and fade for characters behind front art)

Order: after `plans/complete/terrain.md` TR1 (done: it added `occlude` and `occlude_radius`). Independent of `plans/complete/wisps.md` and TR2. Four milestones (OC1–OC4). Drafted 2026-11-26. The ideas behind this are in the project doc "claude/effects brainstorm", section 4 ("Occlusion") and test order step 7; this file is the part being built. Foreground grass, cloth and vines (test order 8–10) need it.

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or the other plans. **Stop for review after each milestone:** one `NOTES.md` entry and one git commit per milestone. Close `tools/playground/playground.tscn` and any terrain scenes in the editor before changing them on disk.

**Why:** with front pieces (TerrainPiece `Front`, overhangs with `base_over`, art on front layers) the player, enemies and NPCs can disappear behind solid art. Each tagged object shows what's behind it in one of three ways: an **outline** of the character drawn over the object, a **halftone** cut where the object's fill breaks into dots around the player, or a simple **fade** for things that hide on entry.

## What's already there (build on it)

- **`TerrainPiece`** (`areas/pieces/terrain_piece.gd`): `enum Occlude { NONE, OUTLINE, HALFTONE, BOTH, FADE }`, `occlude` (default `NONE`) and `occlude_radius` (120, screen pixels). Stored only. The parts that hide things: `Front`, and `Base` when `base_over`. Front is z +120 relative to its layer (+60 on the play layer).
- **z bands** (`AreaTools.sort_layers`): behind layers -200 and up, play layer -60, front layers 200 and up. Player, shots and fx at about 0; enemies take `EnemyDef.layer` (-1, 0, +1). HUD, screen halftone and Surge's wash are CanvasLayers, so they are above any world z.
- **Characters:** `Player` (`game/player.gd`, visuals under `Player/Visual` plus the beast and rider rigs), `Enemy` (`game/enemy.gd`, a rig), `Thing` (`game/thing.gd`, NPCs and props, a rig from its `ThingDef`). Rigs (`game/rig.gd`) are flat `RigPart` children; the drawing is `Sprite2D` / `Polygon2D` nodes. The art already has black outlines.
- **`Afterimage`** (`game/afterimage.gd`) already collects every visible `Sprite2D` / `Polygon2D` under a character and draws copies of them with a shared, pre-warmed shader. The outline pass copies the same sources, live instead of frozen.
- **CanvasGroup shaders** (`fx/group_effect.gdshader`): reading a group's own buffer for metaball and outline stages works in Compatibility. The outline here uses the same approach.
- **The layer look** (`fx/depth.gdshader`, `AtmosphereDef.set_look`, `Area.apply_air`): objects with their **own** material copy of the depth shader still get the look (the glow-mask path, `_masked`). Halftone occluders use the same path.
- **Screen halftone** (`fx/halftone.gdshader`) and **`halftone_gradient`**: the dot maths (45° grid, `fwidth` anti-aliasing) to reuse.
- **Surge** (`game/surge.gd`): an ink wash fading in (`_look`, 0–1) while surging.

## Decisions

From the brainstorm (2026-11-23):
- One setting per object (`occlude` plus a radius). Default `NONE`. See-through art (vines, lattices) stays `NONE`.
- **Enemies and NPCs get the outline too**, not just the player.
- Detected in **screen space**, eased in and out over about **0.15 s**.
- Objects that hide on entry use a **simple fade** (`FADE`).

New in this plan (2026-11-26). **Chris to confirm the first one:**
- **The outline is masked by the occluder's own alpha** (a change from the brainstorm). The brainstorm assumed an ink outline over the art's ink lines needs no mask. But front layers haze toward the dark foreground colour, and at night they go almost black, so an ink outline vanishes exactly where it's needed. A light outline (paper colour) reads, but then it has to show **only over the covering art**. That mask is cheap: the manager already knows the one or two occluders covering a character, so the outline shader samples their textures directly. Thin objects still work.
- **The outline traces the character's whole silhouette**, not each part. Each part outlined separately would draw part edges over other parts. The copies are drawn into one CanvasGroup, and the shader traces where the group's alpha is filled.
- **Halftone holes are for the player(s) only** (up to 2 at once). Enemies and NPCs get the outline only, so a crowd doesn't turn a wall into a sieve.
- **The `Occluder` node is generic.** TerrainPiece makes one for itself, and any other front art (a plain `Sprite2D` on a front layer) can get one by hand. Nothing hard-codes TerrainPiece.
- **Nothing is spent on `NONE`:** no node, no detection, no material change.

---

## OC1: detection and the fade

**The work:**
- **`Occluder`** (`areas/pieces/occluder.gd`, `@tool`, `class_name Occluder`, `extends Node`): `mode` (the same five values; move the enum here and have `TerrainPiece.Occlude` refer to it, without changing its saved values) and `radius`. `targets: Array[CanvasItem]` are the drawings that hide things: by default its parent when that's a `Sprite2D`, set by TerrainPiece to `Front` (plus `Base` when `base_over`). It joins the `occluders` group in game only.
  - **TerrainPiece:** when `occlude != NONE`, it adds an `Occluder` child at runtime (`_ready`, not saved into the scene) and keeps its targets in step with `base_over`.
- **The screen shape of an occluder:** for each target `Sprite2D`, `get_global_transform_with_canvas()` and `get_rect()` give a screen quad, so layers scaled about the camera are handled. To check alpha, a `BitMap` from the texture's alpha is built once per texture and cached (`static var`). It's only built for textures that have an occluder.
- **The screen shape of a character:** `Occludable` (`game/occludable.gd`, a small node on Player, Enemy and Thing, group `occludable`) gives a screen rect from the visible `Sprite2D`s / `Polygon2D`s under it (union of their screen rects), refreshed once per frame. `kind`: `PLAYER`, `ENEMY`, `NPC`.
- **`Occlusion`**, the manager (`game/occlusion.gd`, owned by `Combat` like `Surge`: made if the area has none). Each physics frame:
  - For each occludable, the occluders whose screen quad overlaps its rect. Only occluders whose target draws **above** it (`z` of the target over the character's) count.
  - Covered = at least one of a 3×3 grid of sample points in the overlap is opaque in the occluder's bitmap. This is a static function: `covered(char_rect, occ_xform, bitmap) -> bool`.
  - Keeps a **set** of covering occluders per character, so leaving one rock while still behind another keeps the effect. Each character keeps `amount` (0–1) eased toward 1 when covered and 0 when not (0.15 s; `Tune.occlude_ease`).
  - Each occluder keeps `amount_for_player` too (the highest of any player covered by it), for the fade and halftone.
  - Skips occluders and characters off screen. Keeps no per-frame allocations (reuse arrays).
- **`FADE`:** the occluder's targets tween `modulate.a` from 1 to `Tune.occlude_fade_alpha` (0.35) by the player amount. Player only.
- **Debug:** with the existing debug toggle, draw the occluder quads and character rects, with the rect red while covered.
- **Playground spot:** a big rock TerrainPiece with a `Front` (`OUTLINE` for later), a canopy (`FADE`), a thin pillar (`OUTLINE`), a vine piece (`NONE`), and a plain `Sprite2D` on a front layer with a hand-added `Occluder`. Put one drifting enemy and one Thing near them.

**Tests:** `covered()` is true for a rect over the opaque middle of a test texture, false over its transparent border and false off the quad. It also works through a scaled and offset transform. Two overlapping occluders: leaving one keeps the character covered. The ease reaches 1 in about 0.15 s and returns to 0. An occluder under the character (lower z) never counts. `NONE` pieces add no `Occluder`. Toggling `base_over` changes the targets.

**Done when:** in the playground the debug view shows the right characters as covered (behind the rock and the pillar, not behind the vines). The canopy fades smoothly as you fly in and back as you leave, including when two fading objects overlap. **Stop for review.**

---

## OC2: the outline pass

**The work:**
- **`OcclusionOutline`** (`game/occlusion_outline.gd`), made by `Occludable` the first time its amount goes above 0 (pooled, never freed while the area runs). It's a `CanvasGroup`, `top_level`, z above every front layer (e.g. `RenderingServer.CANVAS_ITEM_Z_MAX - 10`, absolute), with live copies of the character's `Sprite2D`s / `Polygon2D`s. Each frame while the amount is above 0, it copies each source's global transform, texture, region, frame, flip, polygon and visibility. It's hidden at 0.
  - **Shared source collection:** move Afterimage's `_collect` into a static helper (e.g. `Afterimage.sources(root)`, or a small `RigCopy` class) used by both.
- **`fx/occlude_outline.gdshader`** (on the group, shared, warmed once at load like Afterimage):
  - **Silhouette edge:** where the group's alpha is filled and some pixel within `line_px` is empty, draw `outline_color`. Add an optional ink band just outside it (`rim_px`) so it reads on light art too. Optionally fill the inside with `fill_color` at `fill_alpha` (default 0): a faint silhouette.
  - **Mask:** up to 2 occluders (`occ_tex_0/1`, `occ_xform_0/1` screen → texture UV, `occ_count`): keep a pixel only where one of their textures is opaque. Filled by the manager from the character's covering set (the 2 nearest to its centre if more). A `Polygon2D` target, or any target without a texture, falls back to its screen rect.
  - **Strength:** everything × the character's `amount` (the ease).
- **Colours by kind** (in `Tune`): player paper (`#ece4d0`, the rig colour) with an ink rim; enemies a warm red or the enemy's tell colour; NPCs paper, thinner. Try each on day and night presets and note the picks in `NOTES.md`.
- **Width matches the art:** measure the rigs' own line width on screen at the default zoom and set `line_px` to that. Line width stays in screen pixels, so it's the same at any zoom.
- **Flash and tell:** the outline brightens briefly when its character is hit (the rig's `_flash`) and pulses with an enemy's `tell`, so attacks behind cover are still readable.

**Tests:** the copies match their sources' transforms after a step (and stay hidden at amount 0). The mask maths: a screen point maps to the right texture UV through a scaled, rotated and offset quad (a static function, the GDScript twin of the shader's mapping). The covering set feeds at most 2 occluders. The shared shader is the same object for every outline.

**Done when:** behind the rock and the pillar, the player, the enemy and the Thing each show a clean silhouette outline **only over the covering art**. There are no lines between rig parts, and nothing shows where they're uncovered. It eases in and out with no pop. It's readable under the day and night presets. A hit and an enemy tell show through. Note the cost with ~8 covered enemies (hitch log). **Stop for review.**

---

## OC3: the halftone cut

**The work:**
- **An occlusion block in `fx/depth.gdshader`**, off by default (`occ_on = false`, so other objects are unchanged): `occ_holes[2]` (`vec4`: screen centre x, y, radius, amount), `occ_dot` (dot spacing in screen pixels, about 10) and `occ_angle` (45°).
  - For each hole, `t = distance(FRAGCOORD, centre) / radius`. A pixel stays only inside a dot of radius `mix(0, full, smoothstep(0, 1, t))`, so dots shrink toward the centre and the fill turns into a field of shrinking dots. Then × amount: at amount 0 the object is whole.
  - Lines are dotted too, so the cut reads as print, not a clean hole.
  - Use the halftone shaders' anti-aliasing (`fwidth`).
- **Screen pixels that hold across zoom and window size:** the manager feeds centres and radii in framebuffer pixels (`occlude_radius` in base-resolution pixels × the viewport's stretch scale). `occ_dot` is scaled the same way.
- **Which objects get it:** `HALFTONE` and `BOTH` occluders give their targets their **own** depth-shader material (a copy), registered with `Area` the way glow masks are (`_masked`), so they keep the layer's look and light. `BOTH` also outlines (OC2).
- **Holes from players only** (up to 2, from the covering set). Each hole's amount is that player's ease.
- **Static twin:** `Occlusion.halftone_keep(px, centre, radius, spacing, angle) -> bool` matches the shader, for tests.

**Tests:** `halftone_keep` keeps everything far outside the radius and nothing at the centre, and keeps more pixels the further out you go. The base-resolution radius scales with the stretch factor. A `HALFTONE` target gets its own material with the layer's look values (same `amount` and `color` as its layer). A `NONE` neighbour keeps the shared layer material.

**Done when:** flying behind a big rock tagged `HALFTONE` breaks its fill into dots that shrink toward you, eased in and out, the same size at any zoom and window size. `BOTH` shows dots and the outline together. The rock keeps its layer's haze and light. **Stop for review.**

---

## OC4: edge cases and tuning (small)

**The work:**
- **Surge:** while `_look` is above 0, the outline colours swap toward the wash's palette (paper ↔ ink) so the outline still reads in the ink wash. Try it before deciding whether it should just turn off; note the pick.
- **Talk screens, death screen, pause:** the outline and the halftone fade out while the world is behind a full-screen UI.
- **Two players:** if a second player exists (or in a playground test with two `Occludable` players), each gets its own hole and outline. Nothing assumes one player.
- **Areas changing:** outlines, materials and bitmaps are released or reused on area exit. Bitmaps stay cached by texture.
- **Tuning pass:** ease time, fade alpha, line width, colours by kind, default `occlude_radius`. Put them in `Tune` with what each does.
- **Tag the existing pieces:** go through `areas/terrain/` and the test areas and set `occlude` on the big solid fronts. List what was tagged in `NOTES.md`.
- **A short how-to** at the top of `occluder.gd`: which mode to pick for which art, and when to add an `Occluder` by hand.

**Tests:** the outline colour at Surge look 0 and 1 (a static function). Two players give two holes. Leaving and re-entering an area doesn't grow the number of outline nodes.

**Done when:** a pass through the test areas by day and night, with a Surge and a talk, shows nothing hidden that should show and nothing odd left behind. **Stop for review.**

---

## Not in this (on purpose)

Front-plane grass, cloth and vines using the halftone material (they come with their own plans: grass strip, verlet, cloth). Occlusion by terrain on the play layer itself (solids at z -60 are behind the player). Pickups and shots behind art. Painted per-object masks for occluders. Y-sorting.
