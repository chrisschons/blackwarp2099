# Plan: painted clouds (image clouds that the time of day recolours)

Order: after `plans/sky.md` (SK1–SK7 are done). Four milestones, CA1–CA4. Drafted 2026-11-27. **Built and tried in the Sky bench and `areas/biome_ocean.tscn`.**

**Status:** CA1 done (2026-11-27). CA3's deletion of the generated clouds done early at Chris's request (2026-11-27): only image clouds and image settings are left, `fx/cloud_art.gdshader` is now `fx/cloud.gdshader`, the presets use `cumulus_art`.

**Status:** CA1 done (2026-11-27).

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or `plans/sky.md`; the parts of it this plan touches are summarised below. **Stop for review after each milestone:** one `NOTES.md` entry and one git commit per milestone. **Close `areas/biome_ocean.tscn` and the sky presets in the editor before editing them on disk.**

**Why:** the generated clouds (faceted polygons, then puffy Moebius-style puffs) didn't look good enough. Clouds become **painted images** instead: Chris draws each cloud in black ink, white and one grey tone. A packing script turns the drawing into channels, and the shader sets every colour from the time of day: a light tone by day, darker at sunset with a sunset gradient over the whole cloud, silhouettes at night. The tone is drawn as **halftone with soft edges**. Everything else in the sky (the field, drift, wind, the sun and moons, silver linings, the cycle's cloud fields) stays.

## What's already there (build on it)

- **`areas/pieces/cloud.gd` (`Cloud`, `@tool`):** builds a `CloudShape` for its `CloudDef` and `seed` and draws it as one triangle array through an internal child with `fx/cloud.gdshader`. The UVs tell the shader what each triangle is (body, rim strip, ink). It has `wind_side`, `ink`, `creep` / `tail_k` with `reshape()`, `width()`, `material_of()`, a Reroll button. It takes the area's look through `Area.track_look` (editor: `AtmosphereDef.set_look`).
- **`fx/cloud.gdshader`:** the depth shader's look uniforms (light step, haze, `line_key`), the cloud fields `cloud_under`, `cloud_tint`, `cloud_rim`, `rim_dir` / `rim_color` / `rim_strength`, the `sky_light` / `sky_light_color` shader globals (the brightest body, for silver linings), bands by height with halftone (`dot_r45`, cloud-local space) and the rim lit where an edge faces the light.
- **`defs/cloud_def.gd` (`CloudDef`):** `style` (`FACETED`, `PUFFY`), the shape fields, colours `body` / `top` / `under`, `under_h`, `top_h`, `dot`, `dot_edge`, `rim`, `ink` (`INK_PX`), `ink_color`. Presets `content/clouds/bank`, `heap`, `streak`.
- **`areas/pieces/cloud_field.gd` (`CloudField`):** weighted defs, cover, y band, scale range, min gap, drift with the wind, wrap upwind with a new seed, `creep_rate` reshaping. It only uses a cloud's `width()`, `scale`, `seed`, `wind_side`, `creep` and `reshape()`.
- **`AtmosphereDef` Clouds group:** `cloud_under`, `cloud_tint`, `cloud_rim`, all blended by `look_at`. Dusk lights the undersides; night tints clouds to navy silhouettes.
- **Presets:** `areas/pieces/sky/open_ocean.tscn`, `overcast.tscn`, `clear_night.tscn`. The ocean has three fields (far, -600, -300).
- **Shared shader code:** `fx/light.gdshaderinc` (`line_key`, `light_step`, `dot_r`, `dot_r45`, `banded`).
- **Art:** `img/cloud-cumulous.png` (the first drawing: black lines, white, grey `#c3c3c3`, transparent outside) and `img/cloud_cumulus_packed.png` (packed, see below; `img/cloud_cumulus_packed_1.png` and `img/cloud-cumulous-rgb.png` are duplicates to delete).
- **Packing script:** `tools/pack_cloud.py` (Python 3, numpy, Pillow, scipy).
- **Tests:** `tests/test_sky.gd`.

## The packed format

One RGBA image per cloud. **The channels are data, not colour:**

| Channel | Meaning |
|---|---|
| **R: ink** | how much of the pixel is line (1 = full ink), measured against what's under the line, so a line over tone is still full ink |
| **G: tone** | how much shade (1 = full tone). Soft edges become halftone dots shrinking to nothing |
| **B: rim** | distance in from the silhouette's edge, 0 at the edge to 1 at 48 source px in. Used for the rim light and its direction |
| **A: coverage** | the silhouette (gaps between lines filled; soft only on the outer edge) |

`python tools/pack_cloud.py <drawing.png> <packed.png> [preview.png]`. The preview shows the four channels as greys in a 2 × 2 sheet.

## Decisions (2026-11-27)

- **Painted, not generated (decided 2026-11-27).** A new `CloudDef.Style.ART`. **The generated styles are deleted** (`FACETED`, `PUFFY`, `CloudShape`, their presets and tests) in CA3, once the ocean and the presets run on art, so nothing is left without clouds in between. After that, art is the only kind of cloud and `Style` can go too.
- **One packed image per cloud, colours from the look.** No colour is baked in. Ink, white and tone colours come from the def × the look's cloud fields, so one image works at every hour.
- **Its own shader, replacing the old one.** `fx/cloud_art.gdshader`, built by copying what it needs from `fx/cloud.gdshader`: the look uniforms, the light step, the haze, the rim / silver-lining maths. No shared include: `fx/cloud.gdshader` is deleted in CA3. At that point `fx/cloud_art.gdshader` can be renamed to `fx/cloud.gdshader`; say in `NOTES.md` whether you did.
- **The halftone is drawn by dot size, never by transparency.** Tone value `t` → a pixel is tone where `dot_r45(local, dot_px) < t`, anti-aliased with `fwidth`. Where `t` fades out, the dots shrink. The cloud never turns see-through inside. **Dots are in the cloud's own space, so they drift with it (decided 2026-11-27).**
- **Soft tone edges come from the packer.** The drawing's tone is flat grey. `pack_cloud.py` gets `--tone-feather <px>` (default 12 source px): G ramps from 1 to 0 across that width outside the painted shape, so the halftone has room to fade. The 1 px softening it does now stays for the inner side.
- **The sunset gradient is vertical over the cloud, from the look.** A ramp by height inside the image (0 at the bottom of the art, 1 at the top): the bottom takes `cloud_under`, the top stays the body colour, with a halftone fringe where they meet (`under_h`, `dot_edge` from the def, as now). Dusk's `cloud_under` is the hot pink-orange, so the undersides glow. **Sky bleed** (new `AtmosphereDef.cloud_sky`, 0–1): the cloud's white and tone lean toward the sky gradient's colour at the cloud's screen height. Clouds low on the horizon pick up the horizon's warmth, high ones stay cooler, and the whole sky agrees with itself. Default 0 at base, about 0.35 at dusk, about 0.6 at night.
- **Ink by time of day.** New `AtmosphereDef.cloud_ink` (colour; alpha = how much it replaces the def's ink). At night black lines vanish against a navy sky, so **night lifts the ink toward the sky colour (decided 2026-11-27)**: night clouds read as dark shapes with soft edges. Base and dusk: alpha 0, pure black.
- **The rim comes from the B channel.** Rim pixels are where B < `rim_px` / 48. The edge's outward direction is the gradient of A (four extra taps one texel apart). Lit where that direction faces the light, as now: the look's sun, or the brightest body through `sky_light` with the silver lining near it. The rim skips the light step.
- **Light step and haze as now,** after the colours are composed, so an art cloud in a depth layer matches its layer exactly like a generated one.
- **Variety without more drawings.** A def holds **several images** (`art: Array[Texture2D]`). The seed picks one, `wind_side` flips it (the def says which way the art's tail already points: `art_tail`), scale comes from the field. A slow **breathing**: `creep` moves a small tone bias (±0.08) so the shading shifts very slowly while it drifts. Nothing is rebuilt; it's one uniform.
- **Import settings for packed images:** Compress **Lossless** (VRAM compression mangles the channels), **mipmaps on** (far clouds are small), filter linear-mipmap, *Fix Alpha Border* on. Godot 4 has no sRGB import switch for this. The shader samples the texture **without** `source_color`, which keeps the channels linear. **Packed size:** the packer gets `--max-width` (default 2048) so a cloud isn't a 3840 px texture. Note the memory in `NOTES.md` (web build).
- **Testable as static functions** (`game/cloud_art.gd`, `CloudArt`), GDScript twins of the shader maths kept in step with it: `tone_cover(t, r)`, `under_k(h, under_h, edge, r)`, `compose(ink, tone, under_k, colours) -> Color`, `rim_facing(normal, to_light)`, `pick_art(seed, n)`, `flip_for(art_tail, wind_side)`, `art_width(def, tex)`.

### Painting rules (for Chris; also in the def's description)

- Three values only: **pure black lines**, **white**, **one flat grey for tone** (`#c3c3c3`, or change `TONE_LUM` in the script). No gradients in the drawing: soft edges come from `--tone-feather`.
- Transparent outside the cloud. Gaps between lines inside it are fine; the packer fills them.
- The **flat base at the bottom** of the image (the sunset gradient runs bottom to top of the art). Draw the tail, if any, consistently on one side and set `art_tail` to match.
- Big: about 3000–4000 px wide. The packer scales it down.
- Tone shapes narrower than about 3 px are treated as line edges and dropped; draw tone as real shapes.

---

## CA1: the pipeline, the art shader and one cloud at noon

**Goal:** the cumulus drawing standing still in the Sky bench at noon, looking like the drawing.

**The work:**
- **Files:** move the drawing to `img/clouds/src/cumulus.png` and the packed image to `img/clouds/cumulus.png`. Delete the duplicates in `img/`. A short `img/clouds/README.md`: the format table, the painting rules, the command.
- **`tools/pack_cloud.py`:** add `--tone-feather` (default 12) and `--max-width` (default 2048; resize *after* computing the channels, Lanczos). Re-pack the cumulus.
- **Import:** set the packed image's `.import` to lossless, mipmaps, Fix Alpha Border. Say in `NOTES.md` how to make it the default for `img/clouds/` (a `.gdignore` doesn't help; an import preset or `import_defaults` in `project.godot`).
- **`CloudDef`:** `Style.ART`; an **Art** group: `art: Array[Texture2D]`, `art_scale` (local px per texture px, default 0.5), `art_tail` (`LEFT` / `RIGHT` / `NONE`), `rim_px` (source px), `tone_bias`. Reuses `body`, `under`, `under_h`, `dot`, `dot_edge`, `ink_color`. Preset **`content/clouds/cumulus_art.tres`**.
- **`fx/cloud_art.gdshader`:** sample R, G, B, A; tone by halftone (`tone_cover`), white `body` or tone `under`; ink over that; the rim from B and the gradient of A; the look's light step and haze (copied from `fx/cloud.gdshader`, same uniform names so `AtmosphereDef.set_look` feeds it). `UV.y` flipped gives the height inside the art for the gradient (CA2 uses it; at CA1 `under_h` only).
- **`Cloud`:** when `the_def().style == ART`, draw **one textured quad** (the picked image, size × `art_scale`, flipped by `flip_for`) with `fx/cloud_art.gdshader` instead of the triangle array. `width()` returns the image width × `art_scale`. `reshape()` only sets the tone bias uniform (no rebuild). Reroll picks another image when the def has several.
- **Sky bench:** the art def in its list; a **channel view** (normal / ink / tone / rim / alpha) for checking a packed image.
- **`game/cloud_art.gd`:** the static functions in Decisions.

**Tests (`tests/test_cloud_art.gd`):** `tone_cover` is 1 at `t` 1 for every `r`, 0 at `t` 0, and covers more as `t` rises; `pick_art` is stable for a seed and in range; `flip_for(RIGHT, -1)` flips and `flip_for(RIGHT, 1)` doesn't; `flip_for(NONE, …)` never flips; `art_width` scales with `art_scale`; `compose` with ink 1 gives the ink colour whatever the tone. A test that loads `img/clouds/cumulus.png` and checks the packed image: R is 0 wherever A is 0, and some pixels have G between 0.05 and 0.95 (the feather is there).

**Done when:** at noon in the Sky bench the art cloud reads like the drawing: black lines, white body, the grey areas as halftone that fades out softly at their edges, no see-through patches inside the cloud, no dark fringe around the outline. The generated clouds still work (they're deleted in CA3). **Stop for review.**

---

## CA2: art clouds through the day

**The work:**
- **The sunset gradient:** `under_k` by height inside the art with the halftone fringe, `cloud_under` on the bottom part (as the generated clouds do by band). Check that dusk's underside glow reads on the art.
- **Sky bleed:** the Backdrop already has the sky gradient. Publish it as a **shader global** (`sky_gradient`, a sampler, or the three stops `sky_top` / `sky_middle` / `sky_horizon` as colours plus the glow) when the look changes, so clouds in any layer can read the sky colour at their screen height. `AtmosphereDef.cloud_sky` (0–1, in the Clouds group, in `LIGHT_FIELDS`). White and tone lean toward the sky colour by it. Values: base 0, dusk 0.35, night 0.6.
- **Night ink:** `AtmosphereDef.cloud_ink` (colour, alpha = amount, blended). Night: a navy a little lighter than night's `sky_top`, alpha about 0.7.
- **Rim and silver lining:** check the B-channel rim against the sun at dusk and the Moon at night, and the silver lining when a cloud crosses a body. Tune `rim_px`.
- **Bench:** the time slider runs through dawn, noon, dusk and night with the art cloud.

**Tests:** `under_k` is 1 at the bottom and 0 above `under_h` + `dot_edge`; `compose` with `cloud_sky` 0 ignores the sky colour; with `cloud_sky` 1 white becomes the sky colour; `cloud_ink` alpha 0 leaves the def's ink; `look_at` at noon gives the base's `cloud_sky` and `cloud_ink`, halfway to dusk the blend; `rim_facing` is 0 facing away and 1 facing the light.

**Done when:** scrubbing the bench from 16:00 to 23:00, the art cloud goes from a white body with pale tone to a darker tone with a glowing pink-orange underside that matches the horizon, then to a dark navy shape with soft lines and a faint moonlit rim. **Stop for review.**

---

## CA3: art clouds in the field and the ocean

**The work:**
- **`CloudField` with art defs:** it already only needs `width()`, scale, seed and `wind_side`; check spacing, wrap and min gap with textured clouds. `creep` drives the breathing (tone bias) instead of rebuilding. Tails don't stretch with the wind on art clouds (ignore `tail_k`).
- **Far clouds:** the far layer's clouds are small. Check the mipmaps keep the ink from flickering when drifting. If it does, add `ink_fade` on the def (ink fades out below a screen size).
- **The ocean and the presets:** switch the three ocean fields and `open_ocean.tscn`, `overcast.tscn`, `clear_night.tscn` to art defs (with only one drawing, use the cumulus at different scales and flips; note where more drawings are needed).
- **Performance:** frame cost of the ocean's full sky at night with art clouds vs the generated ones (measure before deleting them), and texture memory; in `NOTES.md` against `plans/performance.md`.
- **Delete the generated clouds** once nothing uses them (search the areas, presets and benches for the old defs first):
  - `game/cloud_shape.gd` (`CloudShape`), the `FACETED` / `PUFFY` code in `Cloud` (`geometry`, `_stroke`, `_quad`, the triangle array, `tail_k`) and `CloudField` (the tail stretch, `TAIL_MAX` / `TAIL_WIND`).
  - The shape fields on `CloudDef` (`width_min` / `width_max`, `height`, `facet`, `lumps`, `flat_base`, `head`, `tail`, `tail_thin`, `strands`, `tiers`, `tier_offset`, the puff fields, `top`, `top_h`, `Ink` / `INK_PX`) and `Style` itself.
  - `content/clouds/bank.tres`, `heap.tres`, `streak.tres`; the old `fx/cloud.gdshader` (rename `fx/cloud_art.gdshader` to it if you like).
  - The `CloudShape` tests in `tests/test_sky.gd` (keep the field, sky body, star and meteor tests).
  - Leave `AtmosphereDef`'s Clouds group (`cloud_under`, `cloud_tint`, `cloud_rim`); art clouds use it.

**Tests:** a field of art defs spawns `count_for(cover, max_count)` clouds; a wrapped art cloud keeps its def and picks an image again from its new seed; `width()` × scale is what `find_spot` gets; `reshape` on an art cloud only changes the tone bias. The whole suite passes after the deletion.

**Done when:** the ocean through a full live day has only painted clouds, drifting, flipping with the wind, no pops at wrap, no flicker in the far layer; the generated cloud code is gone and the project opens with no missing-script or missing-resource errors. **Stop for review.**

---

## CA4: more clouds and tuning

**The work:**
- **More art:** Chris paints 2–3 more (a long flat bank, a thin streak, a small puff). Pack them, one def each or several images in one def, weights in the fields.
- **Tune the presets** at every key with the new drawings; fix pops at the keys (gradient, sky bleed, ink).
- Move `plans/sky.md` to `plans/complete/` if it isn't already, and this plan when CA4 is done.

**Done when:** the ocean has visible variety (no cloud obviously repeated on screen) and Chris is happy with day, dusk and night. **Stop for review.**

---

## Not in this (on purpose)

Painted normal maps or lit-side masks (the B-channel rim and the vertical gradient are the only form for now), animated drawings (frames), flying into clouds, clouds casting shadows on the ground or the sea, clouds driving the weather's `darkness`, lightning inside clouds, a packer inside Godot (Python is enough for now).
