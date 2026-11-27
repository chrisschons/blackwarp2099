# Plan: the backdrop gets the atmosphere

Order: after `plans/complete/area-template.md` (done). Small, one step. Decided 2026-11-23.

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or the other plans for this task. Write one `NOTES.md` entry and make one git commit. Stop for Chris at the end.

**Why:** the atmosphere (`plans/complete/atmosphere.md`) tints DepthLayers and Parallax2Ds by depth, but the `Backdrop` (`areas/pieces/backdrop.gd`) is a `CanvasLayer` with its own internal `ColorRect` (sky colour) and `Sprite2D` (the panning picture), so `Area.apply_air()` never reaches it. The backdrop should follow **the same rule as every layer:** depth from its name, tinted like any layer at that depth. No new controls.

## The rule

- **Depth from the node name**, with `DepthLayer.depth_from_name()` / `Area.depth_of()` as for layers. **No number in the name: `-1000`** (full background strength), and no configuration warning for the backdrop.
- **Both the sky colour and the picture** are tinted with the same look: `air().look(depth)`. At background strength 100 and depth `-1000` or deeper, the whole backdrop is exactly the background colour (picture gone). That's correct by the rule; Chris keeps a painted sky visible by lowering the strength or naming the backdrop shallower (`-700 sky`).

## The work

- **Backdrop:** add `func tint(m: ShaderMaterial) -> void` that sets `m` (or null to clear) on `_fill` and `_pic` directly. They're internal children, so `AtmosphereDef.tint()`'s `find_children` doesn't see them; don't change that function for this. Make sure `_fill` and `_pic` exist when it's called in the editor (create them if `_ready` hasn't run, or call it again at the end of `_ready`).
- **Area.apply_air():** also tint every `Backdrop` in the area (`find_children("*", "Backdrop")`) with a material for its depth, kept in `_air_mats` like the layers so clearing and re-applying work. Depth 0 isn't special for the backdrop: treat it like `-1000` only when there's no number; a backdrop literally named `0 …` is left untinted like the play layer.
- **Air zones:** `_ease_air` re-tints the backdrop's material with the blend, the same as the layers (it should come for free once it's in `_air_mats`).
- **Live in the editor:** the backdrop picture is hidden in the editor today (`_process`), so its tint can't be previewed. Show it in the editor too, placed as if the camera were at the area's centre (`f = 0.5, 0.5`) and sized to the editor viewport or the area's view, whichever is simpler; say which in `NOTES.md`. Renaming the backdrop node re-applies the air (like layer renames).
- **Names in the areas:** the template (`areas/_template.tscn`) and the five test areas have a `Backdrop` node and a separate `-1000 backdrop` layer. Rename the Backdrop node to **`-1000 sky`** in the template and all five areas so the two aren't confused. Close each scene in the editor before editing its `.tscn` on disk.

## Tests (add to `tests/test_atmosphere.gd`)

- Backdrop depth: `-1000 sky` → -1000, `-700 sky` → -700, `Backdrop` (no number) → -1000.
- Background strength 100: the backdrop's sky colour through its look is exactly the background colour; strength 0: unchanged; strength 50 at `-1000`: halfway.
- A zone blend at 0.5 reaches the backdrop's material.

## Done when

The tests pass, and in the editor changing the background colour or strength visibly changes the backdrop's sky and picture in all five test areas. **Stop for Chris.**

## Not in this (on purpose)

A separate strength or colour for the backdrop, a ramp past `-1000`, changing how the picture pans.
