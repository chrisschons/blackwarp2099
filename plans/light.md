# Plan: light and time of day (faux lighting, day/night cycle)

Order: after `plans/backdrop-atmosphere.md` (done). Milestones L0–L4 with L1b added after L2, plus L5 later. Decided 2026-11-24. The ideas behind this are in the project doc "claude/effects brainstorm", section 5; this file is the part being built.

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or the other plans. **Stop for review after each milestone:** one `NOTES.md` entry and one git commit per milestone.

**Why:** areas should work as day, dusk and night from the same images, with light falling on the **colours, not the black lines**, and reading as light on forms, not a gradient laid over the art. Time passes gradually in the overworld; towns hold the time you arrived at.

## Decisions (2026-11-23 / 24)

- **One image per piece.** The art is layered in its source files, but there are no separate line and colour exports. Lines are told from fills by the **line key** (below).
- **Light skips the lines.** Light is weighted by (1 − line key). Lines get their own treatment per light: black (default), colour-hold, or light bleed.
- **Banded light, not smooth falloff:** 2–3 tones, halftone dots where one band meets the next.
- **The clock pauses in `held` areas (towns).** It resumes from the same time when you leave, so the look on the way out matches the way in.
- **Depth-driven looks (L5) are for the underworld only,** not the overworld.
- **Day is the area's own atmosphere (decided 2026-11-24).** Dusk and night are overlays on top of it; dawn is dusk with the sun mirrored. See L1b.
- **Dusk is a gradient, not one colour,** and gets its colour mainly from light, not haze (L1b).

## The line key (from git history)

Added in `ea85651` ("inked lines in the air"), removed in `3dc3e74` (the atmosphere reset). Restore what's useful from `ea85651`; don't re-add the lift and line-recolour controls to the atmosphere unless a milestone below asks for them.

- `fx/depth.gdshaderinc`: `line_key`, `lift_color`
- `fx/line_mask.gdshader`: shows what the key treats as line
- `defs/atmosphere_def.gd`: the GDScript twins (`line_key`, `lift_color`, `shade`) that the tests check
- `tests/test_air.gd`: the key's tests (black keyed, dark navy not, fills kept)
- `addons/workshop/air_bench.gd`: the old bench (picture picker, before/after drag). A good starting point for L0.

The key: a pixel counts as line when it's both dark and grey (`line_lum` 0.05–0.25, `line_sat` 0.10–0.30, a smooth ramp between). It reads the drawing's **own** colour. Known weak spot: dark, grey fills (`#0d1238` came out about two-thirds keyed).

---

## L0: the Light bench (try it on real art first)

**Goal:** answer two questions on real paintings before anything else depends on them. Does the key separate lines from fills? Does the faux lighting look right in the Compatibility renderer?

**The work:**
- A **Light** section in the Workshop (`addons/workshop/`), based on the old Air bench: pick a picture (from `img/`), show it large.
- **View:** normal / line mask (the key as black and white) / light only.
- **Key thresholds** (`line_lum`, `line_sat`) as sliders, so it's quick to see where the key breaks on a picture.
- **Light step:** tint colour, brightness, saturation, shadow depth. Three presets (day, dusk, night) and a slider blending between them.
- **One draggable light** (position, colour, strength, radius) using a custom canvas shader `light()` (or the same maths in a bench shader if `light()` can't run there; say which in `NOTES.md`):
  - **Rim from the outline:** the picture's alpha edge facing the light gets a lit band (width setting).
  - **Rim from interior lines:** sample the key at a few nearby pixels; light the fill just inside lines that face the light (sample distance setting).
  - **Bands:** 1–3, with halftone dots at the band edges (dot size setting).
  - **Line treatment:** black / colour-hold / bleed.
- No game code changes; bench only.

**Tests:** the restored `line_key` twin (black keyed, dark navy not, white not, a fill at saturation 0.30 untouched); the light step at neutral leaves colours unchanged; light weighted by the key leaves a keyed pixel unchanged.

**Done when:** the bench runs on any picture in `img/`, and you can light 3–4 real pieces (including one with dark fills). **Stop for review.** Note in `NOTES.md` where the key struggled and what fixed it (thresholds, a painting rule, a painted mask).

---

## L1: the light step and presets in areas

**The work:**
- `fx/depth.gdshader`: a **light step** before the haze: multiply by the light tint, then brightness, saturation and shadow depth, weighted by (1 − line key). Order: light → haze. With neutral light the result equals today's look exactly.
- **The play layer** (depth 0) gets the light step too (today it gets no haze). Characters and pickups go through it as well, through whatever material path the play layer uses; say in `NOTES.md` what was needed.
- `AtmosphereDef`: a **Light** group (`light_tint`, `light_brightness`, `light_saturation`, `light_shadow`), the line key thresholds (area-level, like before), and a **sky gradient** (`sky_top`, `sky_horizon`) used by the backdrop's sky colour (`areas/pieces/backdrop.gd`). `blend()` carries the new fields.
- Presets: `content/atmospheres/day.tres`, `dusk.tres`, `night.tres`.
- Use the values the bench settled on in L0.

**Tests:** neutral light equals the old look at every depth; night darkens a fill but leaves a keyed black pixel unchanged; `blend()` halfway between day and night gives the halfway light values; the sky gradient reaches the backdrop.

**Done when:** one test area (`areas/town.tscn`) looks right under each preset in the editor and in game. **Stop for review.**

---

## L2: the clock and time settings

**The work:**
- **A world clock** (autoload, e.g. `WorldTime`): time of day 0–24, a speed (one full cycle every N real minutes, in `Tune`), saved and loaded with `Progress`.
- **Keyframes:** the look at time `t` is the blend of the two presets around it (dawn, day, dusk, night, each an `AtmosphereDef` at an hour). A static function, `look_at(t)`.
- **`Area.time`:** `live` (follows the clock as you play), `held` (the time when you entered; **the clock pauses while you're in it**), `fixed` (one preset, ignores the clock). Default `live`.
- **Glow:** a per-object setting that skips the light step (lamps, windows, bioluminescent things). Optional painted glow masks for objects where only part glows.
- **Time-driven strengths:** each keyframe carries a glow strength (lamps and windows brighten through dusk); effects can read the time (stars and fireflies later; one example now, such as a lamp glow).
- A debug key or Workshop control to scrub the time.

**Tests:** `look_at` at a keyframe equals that preset, halfway between two equals their blend, wraps past 24; `held` pauses the clock and resumes it at the same time on leaving; `fixed` ignores the clock; the clock survives save and load.

**Done when:** in a `live` area the look moves smoothly through the day; a `held` town keeps its arrival time and the clock hasn't moved when you leave. **Stop for review.**

---

## L1b: base, dusk and night overlays; gradient light, a low sun, coloured shadows

Order: **after L2 (done), before L3.** Decided 2026-11-24, after trying L0–L2.

**Why:** dusk looks foggy. Two causes: the light is one colour (`light_tint`) multiplied over everything, and most of the colour comes from the haze, which *mixes* toward `background` (hot pink at strength 60). Mixing lifts the darks and flattens contrast: fog. Real dusk is a gradient (dark purple at the top, pinks in the middle, orange toward the bottom), with warm lit sides against cool shadows. And day doesn't need its own preset at all: **day is the area's own atmosphere, as painted.**

### Decisions

- **Day = base.** An area's `atmosphere` is its daytime look, with neutral light. What you see in the editor at `time = fixed` is what day looks like in that area.
- **Dusk and night are overlays** that blend *on top of* the area's base, not full replacements for it. **The cycle: base → dusk → night → dawn → base.**
- **Dawn = dusk in reverse,** with the sun mirrored to the other side. It can get its own preset later if it should differ (cooler, pinker, misty); not now.
- **Shared by default:** one dusk and one night for the game. An area can override either (a desert's dusk, a Warp-touched night).
- **Light gradient by screen height** (`SCREEN_UV.y`), matching the sky, which is fixed to the screen. A per-area switch to world height (pinned to a horizon line) is for later, if tall overworld areas need it.
- **Colour comes mainly from light at dusk, not haze.** Overlays scale the area's haze strengths down.

### The work

- **Overlays, not full looks:**
  - `DayKey`: `atmosphere` null (or a new `base` flag) means **the area's own atmosphere**. Add `mirror_sun` (dawn uses dusk with the sun flipped) and `weight` (0–1, how much of the overlay at this key; default 1).
  - `DayCycleDef.look_at(t, base)`: blends the keys around `t` as now, where a base key is `base` itself and an overlay key is `base` blended toward the overlay by its weight. Replaces L2's "keep only the area's two strengths".
  - What an overlay carries (fields on `AtmosphereDef`, used when it's an overlay): the light (below), its haze colours with a **`haze_pull`** (0–1: how far it pulls the area's haze colours toward its own at full weight) and a **`haze_scale`** (multiplies the area's haze strengths; dusk about 0.5).
  - The cycle becomes: night 4:30 → dawn 6:00 (dusk, `mirror_sun`) → base 9:00 → base 16:00 → dusk 18:30 → night 21:00. Keep the hours in the cycle file as now.
  - **`content/atmospheres/day.tres` and `dawn.tres` go.** Nothing should reference them afterwards (check areas and tests). Deleting is off by default in this repo's shell: move them to `_archive/` if they can't be deleted, and say so in `NOTES.md`.
  - **Areas:** rail, town and wave currently have `dusk.tres` as their own atmosphere (uncommitted scene edits). Their base should be a day look: give each a base atmosphere (copy the area's previous one from git, or a neutral one) and say which in `NOTES.md`. Close each scene in the editor before editing its `.tscn` on disk.
- **Gradient light:**
  - `AtmosphereDef.light_gradient` (a `Gradient`, top of the screen to the bottom), multiplied like `light_tint` today. `light_tint` stays as an overall multiplier (white by default). Empty gradient: white.
  - **`light_from_sky`** (0–1): how much the gradient is built from the sky (`sky_top`, a middle colour, `sky_horizon`), so the land is lit by the sky above it. Add **`sky_middle`** (alpha 0: halfway between top and horizon).
  - **Haze as a gradient too:** an optional `background_gradient`; empty means `background` as now. Far layers take the colour at their height on screen.
  - **Blending gradients:** `AtmosphereDef.mix` samples both gradients at the same N points (16 is plenty) and lerps them into a new `Gradient`. The depth shader reads a small baked `GradientTexture1D` per look, rebuilt only when the look changes (the clock moves in steps, `TIME_STEP`).
  - Dusk: dark purple at the top, pinks in the middle, orange toward the bottom. Night: navy to slightly lighter navy. Tune in the Light bench (add the gradient there).
- **A low sun:**
  - `sun_direction` (degrees, the direction light travels), `sun_color`, `sun_strength` (0: no sun). `mirror_sun` on a key flips its x.
  - In the depth shader: **rims facing the sun** with `rim_outline` and `rim_lines` from `fx/light.gdshaderinc`, a constant direction, no falloff. The rim takes `sun_color`.
  - **Cost:** `rim_lines` reads neighbouring pixels. Measure it on rail with every layer lit; if it's heavy, add `sun_rims: play layer only / near layers / all` and say what you picked.
- **Coloured shadows:**
  - `light_shadow` deepens darks toward a **`shadow_color`** instead of black (alpha 0: black, as now). Dusk: a cool purple. Lines still skip it (line key).
- **Light bench:** gradient editor for the light and haze, `light_from_sky`, sun direction and colour (an arrow you drag), shadow colour, a "mirror sun" toggle, and the base / overlay / weight preview, so dusk can be tuned against a real base.

### Tests

- A base key returns the area's atmosphere unchanged (light neutral).
- An overlay at weight 0 equals base; at weight 1 its light replaces base's; `haze_pull` 0 keeps base's haze colours, 1 takes the overlay's; `haze_scale` 0.5 halves the strengths.
- `look_at` between base and dusk is the blend of the two; dawn equals dusk with the sun's x flipped.
- Gradient: sampled top / middle / bottom colours; `light_from_sky` 1 equals the sky's colours; `mix` of two gradients halfway equals the halfway colours at each sample point.
- `shadow_color` alpha 0 equals the old shadow step; a keyed line skips the shadow colour.
- Sun rim maths: a pixel on an edge facing the sun is lit, one facing away isn't; strength 0 changes nothing.
- No references to `day.tres` or `dawn.tres` remain.

### Done when

Rail at 19:00 reads as dusk (dark purple above, pink and orange lower down, warm rims on the sun side, purple shadows), not fog; rail at 7:00 looks like the same light from the other side; at noon each area looks exactly like its own atmosphere. **Stop for review.**

### Not in this (on purpose)

A separate dawn preset, world-height gradients, shadows cast by the sun (L3 builds terrain shadows for point lights; the sun can use them later).

---

## L3: light sources

**The work:**
- **`PointLight2D` lights** in areas with the custom `light()` from L0 (rims from outlines and interior lines, bands with halftone, line treatment per light). Light settings live on a small script on the light (rim width, bands, line treatment).
- Glow objects are the light's source and stay the brightest thing near it.
- **Terrain shadows:** `LightOccluder2D` built from the area's solid polygons (like `area.gd` builds collision), drawn hatched or in halftone, not flat dark.
- Watch the Compatibility renderer's per-object light limit; note the number in `NOTES.md`. Many small lights are DOT glows, not real lights.

**Tests:** the band and rim maths as static functions (a point facing the light inside the rim width is lit, one facing away isn't; band edges at the right distances); line treatment `black` leaves a keyed pixel unchanged.

**Done when:** a lamp in the town lights nearby forms with rims and bands, lines stay black (or take the chosen treatment), and terrain casts a hatched shadow. **Stop for review.**

---

## L4: the day and night town

**The work:**
- **`active_when`** on nodes: day / dusk / night, or an hour range. Works on NPCs, doors, enemies, effects and sounds. A `held` area switches them on entry; a `live` area fades them in and out at the window edges (NPCs walk off rather than vanish, where they can).
- **The town at night** (`areas/town.tscn`): shop doors locked, lit windows (glow), streets nearly empty, one night-only NPC, a few prowling enemies, the drone instead of the town music.
- **Rest** to skip time (an inn or camp object: skip to morning or to night).

**Tests:** a node's window at each time (inside, outside, wrapping past midnight); a held area's nodes follow its entry time.

**Done when:** entering the town by day and by night gives the two versions; resting switches between them. **Stop for review.**

---

## L5 (later): underground depth

For the underworld only. Not part of this round; listed so the earlier milestones leave room for it.

- **`Area.time = depth`:** looks set at heights, the current look blended by the player's (or camera's) height, easing toward its target.
- **The player's own light** (strongest in the dark), and **light zones** (a shape with a falloff) for crystal caverns (cool, rims and glints) and lava lakes (warm, light from below, red lines, heat haze, embers).

## Not in this (on purpose)

Generated normal maps (only if the line-key rims aren't enough), the star field and Moebius clouds (the distant layers come later), weather.
