# Plan: oil slicks, oil falls and pools, and tears in reality

Order: **OS1** any time. **OS2** after `plans/waterfall.md` WF2 (it needs the `Waterfall` piece, `FallDef` and the `Water` cel option). **TR1–TR2** any time; nothing here needs the others. Five milestones. Drafted 2026-11-26 from a chat about the effects; the related ideas are in the project doc "claude/effects brainstorm" (section 2 "Smoke and water", section 3 "Fluids").

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or the other plans, except `plans/waterfall.md` for OS2. **Stop for review after each milestone:** one `NOTES.md` entry and one git commit per milestone. Close `areas/rail.tscn` in the editor before editing it on disk.

**Why:**
- **Oil slick:** the rainbow film on oil, swirled and folded like marbled paper, drifting very slowly. Reads as a polluted or alien surface.
- **Oil falls and pools:** dark, viscous falls into dark pools, where the **slick creeps up out of the pool onto the fall** in ragged fingers. It meets the pool with no seam.
- **Tears in reality:** a wobbling metablob whose edge breaks into halftone dots, and through it a window onto somewhere else: drifting fog, layered stars, sparkles. The inside is fixed to the screen (not the blob), so it reads as a hole rather than a sticker.

## What's already there (build on it)

- **Noise:** `fx/fx_common.gdshaderinc` (`hash`, `vnoise`, `fbm`). It also declares the Fx layer uniforms (`shift`, `zoom`, …); if including it into a piece shader is awkward, move the noise into `fx/noise.gdshaderinc` and include that from both.
- **Metablob:** `fx/metablob.gdshader`: drifting balls melted into one shape, printed as halftone dots on a world-space grid, big in the middle and shrinking to nothing at the edge. **The tear starts here.**
- **Water** (`plans/complete/water.md`): `Water` piece, `fx/water.gdshader` (bands, `band_edge`, refraction, foam, the light and haze uniforms), `WaterFeelDef` (`calm.tres`; `goo.tres` is thick and slow), `disturb()`, `surface_global()`.
- **Waterfall** (`plans/waterfall.md`, once built): `Waterfall` piece, `FallDef`, `fx/fall.gdshader`, swappable bottom effects, the `Water` **cel option**. Its "Accounting for lava" section already keeps the piece general; oil is one more look the same way.
- **Light and air:** `Area.track_look(material, item)`, the `glow` group, `fx/refract.gdshader`.
- **Particles:** `AmbientEffect`, the group shader's metaball cut and posterize, `fx_budget.gd`.
- **Wind:** `Area.wind_from(w, p, t)`.

## Decisions (proposed 2026-11-26; confirm at the OS1 review)

- **One film function, shared.** The slick is one function, `oil_film(world_pos, t, def) → colour + thickness`, in `fx/oil.gdshaderinc`. The water, the slick piece and the fall all call it with **world positions**, so wherever two of them overlap the pattern lines up.
- **The look: domain-warped fbm → "film thickness" → interference colours.** Two levels of warp (noise fed into the coordinates of noise), each drifting at its own slow rate; the result is treated as thickness and run through a repeating cosine palette (`0.5 + 0.5·cos(2π(thickness + phase))`). Dark where the film is thin, gold-brown patches from the first warp level. Speeds around 0.01–0.05 (slow; faster looks like boiling).
- **Fits the house style:** the colours are **posterized into flat bands** (3–6 hard-edged tones from the palette, like the cel waterfall), with a `smooth` switch for comparison. No halftone on the film by default. Try both at the review and say which reads better.
- **The film takes the light** (`Area.track_look`), so slicks darken at night. Not glowing.
- **`OilFilmDef`** (`defs/oil_film_def.gd`) holds the look: `scale` (swirl size, per world px), `speed`, `warp`, `bands` (how many rainbow bands across the thickness), `phase` (palette shift; about (0, 0.15, 0.3) leans gold/magenta, (0, 0.33, 0.67) is full rainbow), `dark`, `gold`, `tones` (posterize count; 0 = smooth), `stretch` (a vec2, for streaky slicks).
- **The tear's dots stay on the world grid** (like `metablob.gdshader`), so the tear moves *through* the print, and **its inside is in screen space**, with a small parallax.

---

## OS1: the slick

**The work:**
- **`fx/oil.gdshaderinc`:** `oil_film()` as above, reading an `OilFilmDef`'s values as uniforms (prefix `film_`, so it can sit inside other shaders). Posterize step at the end.
- **`OilFilmDef`** + `content/oil/slick.tres` (the default look).
- **On water:** `fx/water.gdshader` gets a **film option** (`film_on`, `film_amount`): the film replaces or tints the surface bands, strongest at the top and fading with depth. Set from a `film: OilFilmDef` on `WaterFeelDef` (or the `Water` piece; pick whichever fits the existing code and say why).
- **On its own:** an `OilSlick` piece (`areas/pieces/oil_slick.gd`, `@tool`, a `Polygon2D`) for slicks on ground, floors and puddles: the film, clipped to the polygon with a soft wobbling edge (noise on the edge distance). Shows in the editor.
- **GDScript twin** of the thickness → colour step (static), so the posterize can be tested.
- **Rail or the playground:** one slick on water and one `OilSlick` on a floor; say where in `NOTES.md`.

**Tests (static):** with `tones` > 0 the colour function only returns that many distinct tones (plus the thin anti-aliased edge); `speed` 0 gives the same colour at any time; the same world position and def give the same colour from the water path and the `OilSlick` path.

**Done when:** a slowly drifting, marbled rainbow film on water and on a floor, flat-banded in the house style, darker at night, staying put when the camera moves. **Stop for review.**

---

## OS2: oil falls and oil pools

**After `plans/waterfall.md` WF2.** No new pieces: an oil `FallDef` and an oil water feel, plus a few general options the waterfall gains.

**The work:**
- **`FallDef` gets:** `film: OilFilmDef` (null = none), `film_strength` (how strong the film is on the fall), `creep_height` (0–1 of the fall's length, from the bottom), `creep_fingers` (raggedness of the line), `creep_speed` (how fast the fingers wander), `seam` (share of the fall's length at the bottom that blends into the pool).
- **`fx/fall.gdshader`:**
  - **The film on the fall,** stretched down the fall (world y scaled by about 0.25) and dragged down by the flow.
  - **The creep:** a ragged line at `creep_height` (noise across the width, plus a slow breathing sway); the film shows below it and fades out over a short band above it. So the slick looks like it's climbing out of the pool.
  - **The seam:** in the bottom `seam` share, the fall computes the **pool's own colour at that pixel** (same `oil_film` call, same world position, same def) and blends into it. No visible join.
  - Water falls are unchanged (`film` null).
- **The pool:** `content/water/oil.tres` (a thick feel like `goo.tres`: slow, heavy, little `interaction`), near-black tones, the cel option, `film` on.
  - **Churn where the fall lands:** within a radius of the landing point the film is broken up and darkened (freshly fallen oil is thick and dark), and the film comes back further out. Slow glossy ripple rings from the landing point bend the film coordinates a little. Chop-as-a-look only (the waterfall plan's rule: never a steady stream of real pushes).
- **`content/falls/oil.tres`:** slow `speed` and `accel`, thick streaks, near-black and dark brown tones with a glossy `light` streak tone, film on with `creep_height` about 0.35.
  - **Bottom effects:** no foam or mist. Slow glossy blobs (metaball cut, 2 flat tones) welling up at the base, and a few heavy drips (`DRIP`, high drag) instead of spray.
- **Gameplay hook:** `creep_height` and the pool's `film_amount` can be tweened from script (a level getting more polluted, or cleaned). Expose a `set_pollution(0–1)` on the waterfall that moves both. No gameplay on top of it yet.
- **Rail or a test area:** one oil fall into an oil pool.

**Tests (static):** at the very bottom of the fall its colour equals the pool's colour at the same world position (the seam); above `creep_height` + its band the film share is 0; the churn darkens near the landing point and not past its radius; `set_pollution(0)` gives no film and `1` gives the full creep.

**Done when:** a slow, glossy oil fall lands in a dark pool with no seam; the rainbow slick spreads out from the landing point and creeps up the fall in ragged, wandering fingers; changing the pollution makes it climb or recede. **Stop for review.**

---

## TR1: the tear

**The work:**
- **`fx/tear.gdshader`,** starting from `fx/metablob.gdshader`:
  - **Shape:** the same drifting-balls field, plus a **ragged edge** (the field times `1 + wobble·(noise − 0.5)`, the noise crawling slowly).
  - **Halftone fringe:** dots on the world grid (as now), their radius from how far inside the edge band the pixel is (`edge_softness` sets the band's width). Dots merge solid well inside (radius past ~0.71 of a cell).
  - **The other side, in screen space** (aspect-correct screen position plus `parallax_offset`):
    - **Fog:** domain-warped fbm drifting slowly, two colours (`fog_a`, `fog_b`), posterized like the rest.
    - **Stars:** 2–3 layers of a hashed grid (one star per cell, random offset, size, colour between cool white and pink), smaller and slower in deeper layers, twinkling.
    - **Sparkles:** rarer 4-point glints with a brief sharp flash (a high power of a sine).
  - **Rim:** a thin glowing line at the edge, and the fringe dots tinted the rim colour.
  - **Open and close:** `open` (0–1) maps to the threshold (high = a few dots, 1 = the full tear).
- **`Tear` piece** (`areas/pieces/tear.gd`, `@tool`, a rect sized to where the blob can wander): `def: TearDef`, `open()` / `close()` tweening `open` over `open_time`, and `parallax` (sets `parallax_offset` from the camera each frame so the other side shifts a little as you move). In the `glow` group (skips the light; it's the brightest thing on screen at night).
- **`TearDef`** (`defs/tear_def.gd`) + `content/tears/warp.tres`: colours, dot size, edge softness, wobble, blob count and speed, star density, fog speed.
- **A bench or a test spot:** a key in debug builds to open and close the tear in the playground.

**Tests (static):** the field-to-dot-radius step (a GDScript twin): 0 well outside, solid well inside, growing through the band; `open` 0 shows nothing and 1 the full shape; the screen-space inside doesn't move with the tear's own position.

**Done when:** a tear grows out of a scatter of dots, wobbles with a crawling ragged edge, and shows a slowly drifting starry fog through it that stays put while the tear moves; it closes back into dots. **Stop for review.**

---

## TR2: the tear in the world

**The work:**
- **Bent space around it:** a halo outside the edge where what's behind is pulled toward the tear (screen texture sampled with an offset along the field's gradient, as `fx/refract.gdshader` does). Off by default per `TearDef`; try it on the Warp look.
- **Bloom:** check the rim and sparkles with the area's glow (colours above 1 if the renderer allows); say what works in Compatibility.
- **Ties to the Warp:** a tear can carry an `AmbientEffect` (Warp motes leaking out, drifting with the wind) and, if `plans/rain.md` RN5's upward Black Ink rain exists, turn it on nearby. Hooks only; no story logic.
- **Sound:** a low looping hum by distance (rain RN4's looping voices if they're in; placeholder sound fine).
- **Cost:** the tear is about 20 noise samples per pixel inside its rect. Measure with the hitch log; if needed, render the inside at lower resolution (a small `SubViewport`) or drop a star layer at a lower quality setting.
- **Occlusion:** a tear on a front layer gets an `Occluder` (FADE or OUTLINE) like other front art.

**Tests:** the halo bends nothing when off; the hum's volume falls with distance and is 0 past its range; a lower quality setting draws fewer star layers.

**Done when:** a Warp tear in a test spot bends the scene around it, glows at night, leaks motes, hums as you get close, and its cost is measured. **Stop for review.**

---

## Not in this (on purpose)

Gameplay on oil (tar slowing you, `envSpeedMod` from the old notes, coating you until a spring clears it): later, on top of OS2's hook. Story placement of tears. Oil fires. Metaball fluid oil (brainstorm section 3) and soft bodies.
