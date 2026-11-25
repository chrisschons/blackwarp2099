# Plan: light and time of day (faux lighting, day/night cycle)

Order: after `plans/backdrop-atmosphere.md` (done). Five milestones (L0–L4), plus L5 later. Decided 2026-11-24. The ideas behind this are in the project doc "claude/effects brainstorm", section 5; this file is the part being built.

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or the other plans. **Stop for review after each milestone:** one `NOTES.md` entry and one git commit per milestone.

**Why:** areas should work as day, dusk and night from the same images, with light falling on the **colours, not the black lines**, and reading as light on forms, not a gradient laid over the art. Time passes gradually in the overworld; towns hold the time you arrived at.

## Decisions (2026-11-23 / 24)

- **One image per piece.** The art is layered in its source files, but there are no separate line and colour exports. Lines are told from fills by the **line key** (below).
- **Light skips the lines.** Light is weighted by (1 − line key). Lines get their own treatment per light: black (default), colour-hold, or light bleed.
- **Banded light, not smooth falloff:** 2–3 tones, halftone dots where one band meets the next.
- **The clock pauses in `held` areas (towns).** It resumes from the same time when you leave, so the look on the way out matches the way in.
- **Depth-driven looks (L5) are for the underworld only,** not the overworld.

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
