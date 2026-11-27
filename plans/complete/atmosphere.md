# Plan: depth layers and atmosphere, simplified

Order: `plans/complete/reset.md` → **atmosphere** → `plans/complete/area-template.md`. Needs the reset done (the code says `Area`, not `Room`). Decided 2026-11-22.

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or the other plans for this task. Stop at each **Stop for Chris**, write one `NOTES.md` entry and make one git commit per step.


**Why:** Chris is starting environment art and needs more layers, with simple, obvious controls. The goal is **simplicity: fewer options, obvious controls, easy to understand.** This replaces the old atmosphere (far/near curves, grey, darken, pattern dots) and the earlier "inked lines" idea, which are dropped. Decided by Chris 2026-11-22. It is still called **atmosphere**; it will evolve.

**What Chris wants:**
- **Depth from the layer's name.** The play layer is `0`. Layers behind are negative (`-100`, `-300`, `-700`, `-1000`); layers in front are positive (`200`, `300`, `600`). Any number works, so there's fine control and as many layers as needed.
- **Two colours, two strengths.** A **background colour** (light, atmospheric) and a **foreground colour** (darker, if needed), each with a **strength from 0 to 100**, read as a percentage. Background strength 100 means a sprite at `-1000` is 100% the background colour; strength 50 means 50%. **Linear** from the play layer (0%) to the full depth for now; a ramp can come later.
- **Edited in the areas themselves.** No bench or separate tool: the area's atmosphere is in the inspector, and changes show live in the editor.
- **No pattern fills or other extras.** Effects like a halftone gradient overlay will be **per sprite or object**, not part of the atmosphere (later, not in A).

## A1. Layers named by depth (half a day)

- **Name convention:** a depth layer's depth is the **number at the start of its node name**: `-300`, `-300 hills`, `200 rocks`, `0 play`. Renaming a layer in the scene tree changes its depth. A layer whose name doesn't start with a number gets an editor configuration warning and is treated as `0`.
- `DepthLayer` reads its depth from the name (one source of truth; `z` becomes derived or goes). Keep `true_depth` (solid layers line up with collision); drop the JS `layer` name.
- **Parallax keeps today's feel:** new depth `-1000` behaves like today's `z = 20`. Internally `z_old = -depth / 50` in `depth_scale` (so `-1000` → 20, `-100` → 2, `600` → −12). Put the 50 in one constant.
- Hand-made `Parallax2D` layers follow the same name rule (replacing the `depth` meta and the scroll-scale guess in `depth_of`).
- **Done when:** in the playground, layers named `-1000`, `-300`, `200` sit at the right depth and parallax with no other setup.

## A2. The new atmosphere (half a day)

- Replace `AtmosphereDef`'s fields with just these four (and the two full depths as constants for now):
  - `background: Color` (light, atmospheric) · `background_strength: int` (0–100, `@export_range(0, 100)`)
  - `foreground: Color` (dark) · `foreground_strength: int` (0–100)
  - `BACK_FULL := -1000.0`, `FRONT_FULL := 1000.0`: the depths where strength applies fully.
- **The rule:** amount = strength / 100 × clamp(depth / FULL, 0, 1), on the background side for negative depths and the foreground side for positive ones; 0 at the play layer. Layers beyond the full depth stay at full strength. Linear only.
- `fx/depth.gdshader` becomes just `mix(COLOR.rgb, color.rgb, amount)` (keep alpha). Remove grey, darken and the dot pattern from the shader and the def.
- **Air zones** (`ZoomZone` air, `_ease_air`) keep easing between two atmospheres: blend the colours and strengths. If that's more than a few lines, switch zone air off and ask Chris.

## A3. Live in the editor (half a day)

- The area's `atmosphere` shows in the inspector on the Area node; changing a colour or a strength, or renaming a layer, **updates the layers in the editor straight away** (Area and DepthLayer are `@tool`; connect the resource's `changed` signal and re-apply).
- An area with no atmosphere gets a subtle default (background strength around 60, foreground around 30; Chris tunes).

## A4. Tests (2 hours)

- `tests/test_atmosphere.gd`: depth from names (`-300`, `-300 hills`, `200 rocks`, `hills` → 0 with a warning); amount at 0, half and full depth on both sides and beyond full depth; strength 0 leaves a colour unchanged; strength 100 at `-1000` gives exactly the background colour; the parallax conversion (`-1000` scales like today's 20); zone blending at 0, 0.5 and 1.
- Remove the tests for the old fields (curves, grey, darken, pattern).
- **Done when:** the tests pass.

## Not in A (on purpose)

Ramps or curves (linear only for now), per-area full depths, grey or darken, pattern fills, lifting blacks or recolouring lines, any separate bench or tool, and per-sprite effects such as a halftone gradient overlay (a later, per-object effect).

