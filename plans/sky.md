# Plan: sky over the ocean (clouds, the sun and two moons, a better night, stars, shooting stars)

Order: after `plans/oil-and-tears.md` (or alongside; nothing here needs it). Seven milestones, SK1–SK7. Drafted 2026-11-27; sun and moons added the same day. The ideas are in the project doc "claude/effects brainstorm" (section 2, "Sky and weather"; section 5, "The sky"); `plans/rain.md` ("Later: clouds and lightning") left hooks for clouds. **All of it is built and tried in `areas/biome_ocean.tscn`.**

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or the other plans. **Stop for review after each milestone:** one `NOTES.md` entry and one git commit per milestone. **Close `areas/biome_ocean.tscn` in the editor before editing it on disk.**

**Why:** the ocean biome is mostly sky. It has no backdrop picture, only the `-1000 sky` gradient, so the sky itself has to carry the area: clouds that read as big drifting shapes by day and lit undersides at dusk, a sun that sets into the sea, and a night that's more than a navy fill: two moons going down, stars that come out as the light goes, a few shooting stars, clouds turning to silhouettes against them.

## What's already there (build on it)

- **`areas/biome_ocean.tscn`:** size 2600 × 1400, `time` live (default), an empty `AtmosphereDef`, the `-1000 sky` Backdrop (colour only, no texture), empty depth layers `-1000 backdrop`, `-600`, `-300`, `-100`, `200`, `600`, two solid strips (ceiling and floor). No wind set.
- **`areas/pieces/backdrop.gd`:** the sky is a 3-stop vertical `GradientTexture2D` (`sky_top`, `sky_middle`, `sky_horizon` from the area's look), screen-fixed, drawn with the area's tint material; an optional picture over it.
- **The cycle (`content/day_cycle.tres`, `DayCycleDef.look_at`):** night 4:30 → dawn 6:00 (dusk, `mirror_sun`) → base 9:00 → base 16:00 → dusk 18:30 → night 21:00. Base is the area's own atmosphere; dusk and night are overlays. `AtmosphereDef.LIGHT_FIELDS` lists what blends.
- **Sun:** `sun_direction`, `sun_color`, `sun_strength`, `sun_rim` on `AtmosphereDef`; `rim_outline` / `rim_lines` in `fx/light.gdshaderinc`.
- **Stars:** `fx/stars.gdshaderinc` `star_field()` (3 hashed layers, twinkle, cool to pink), used by `fx/space.gdshaderinc` (water, falls) and the tear. Screen-fixed.
- **Clock:** `WorldTime` (static) keeps only the hour, in `Progress.hour`. There's no day count yet (SK3 adds one for the moons).
- **Weather:** `RainLook.darkness` and `WeatherDef.darkness_max` (the `darkness` channel clouds were meant to drive), `Area.wind_at` for wind and gusts.
- **Benches:** `addons/workshop/` (light, rain, fall, water benches to copy the pattern from).

## Decisions (proposed 2026-11-27; confirm at the SK1 review)

- **Cloud shape: flat bottoms, big flat masses, thin trailing edges, no perfect curves.** A cloud is a **generated polygon**, not a union of circles: a flat (or nearly flat) base line, a top built from coarse noise samples joined by **straight segments** (faceted, so it never reads as a bubble outline), a blunt head on the upwind side and a long tapering **tail** downwind that thins to a few pixels and can split into 1–3 strands. Bigger clouds can be **stacked tiers**: 2–3 flat slabs offset sideways, each with its own flat base (shelves).
- **Polygons in depth layers, so the atmosphere comes free.** Clouds live in the existing depth layers (`-1000 backdrop`, `-600`, `-300`), so they parallax, take the haze by depth and the light step like any art. No separate cloud colours per time of day except a rim and an underside (below).
- **Shading in 2–3 bands, ending on ink.** A cloud shader on the polygon: a flat **underside band** (shadow by day, lit warm at dusk), the **body**, a **lit top**; halftone dots where bands meet; a **rim** on the edges facing the sun (or the night light). Ink outline as a setting (`none / thin / heavy`), default **thin** on near clouds and **none** on far ones (far reads as haze).
- **An ordinary sky to start (decided 2026-11-27).** Real-looking sun, moon and stars. The world bible's eclipsed, colour-cycling sky is under review; stranger skies can come later as presets.
- **We look west, so the sun and moons only set (decided 2026-11-27).** The view faces the sunset. The sun, the Moon and the small moon each come into view high in the sky, descend, and **set** below the horizon. They rise behind the viewer, so rising is never drawn. In the morning the sky in front is the one *away* from the sunrise: dawn light comes from behind (dawn's mirrored sun stays as it is), and no sun is drawn until it comes over the top in the afternoon.
- **Two moons (decided 2026-11-27):** **the Moon** (our real one: its size, its grey, its maria, its phases) and **a smaller moon with a chunk taken out of it** (a bite from its edge with a broken, faceted wall inside; a few small fragments trailing nearby as an option).
- **The moons light the night.** Night rims (clouds, art) come from the brighter moon in the sky, cool and faint; clouds crossing a moon get a bright edge (a silver lining). With no moon up, night has no rim.
- **Sun, moons and stars belong to the sky, not the layers.** The Backdrop draws them over its gradient (screen-fixed, at infinity), so clouds in the layers pass in front of them.
- **Stars come from the look.** A new `stars` strength (0–1) on `AtmosphereDef` that `look_at` blends: base 0, dusk about 0.15 (the first few, high up), night 1. They **fade in from the top of the sky down** as the strength rises, and stay fainter near the horizon.
- **Shooting stars are events, not a constant.** Scheduled by a static function (rate × the current `stars` strength, so none by day), at most 2 at once, drawn in the same backdrop shader.
- **Testable as static functions:** the cloud outline (`CloudShape.outline`), where a body is in the sky at an hour (`SkyBody.place`), the Moon's phase on a day, the band at a height, the star strength at a screen height, the shooting-star schedule and a streak's position over its life.

### Open questions for Chris (defaults in brackets)

1. **Ink outline on clouds, sun and moons?** [Default: thin on near clouds, none on far clouds; a thin ink outline on both moons, none on the sun (it glows).]
2. **Moon phases:** follow a day count, or fixed? [Default: they follow the day count (SK3), one lunar month every 8 in-game days, so a player sees the phases change; a setting can hold a phase for a set piece.]
3. **Where the small moon's bite came from** (story, not code): an impact, mining, a war? It doesn't change the build, only whether fragments trail it.

---

## SK1: the cloud shape, the Cloud piece and a Sky bench

**Goal:** clouds that look right standing still, before anything moves.

**The work:**
- **`defs/cloud_def.gd` (`CloudDef`):** `width` (min/max), `height` (share of width; low, 0.08–0.25), `facet` (px between top samples, 24–80: bigger is chunkier), `lumps` (noise strength on the top), `flat_base` (0–1: 1 is ruler-flat, lower adds a slight wobble and the odd step), `head` (how blunt the upwind end is), `tail` (share of width the tail takes), `tail_thin` (px at the very end), `strands` (1–3, the tail splitting), `tiers` (1–3 stacked slabs) and `tier_offset`. Presets in `content/clouds/`: **`bank.tres`** (long, flat, two tiers), **`streak.tres`** (thin, mostly tail: a cirrus-like smear), **`heap.tres`** (taller, three tiers, short tail).
- **`CloudShape.outline(def, seed, wind_side) -> PackedVector2Array`** (static): the base line, the faceted top (value noise sampled every `facet` px, 2 octaves, straight segments, an envelope that rises fast at the head and falls slowly into the tail), the tail strands as thin wedges. `wind_side` (-1 / 1) puts the tail downwind. Also returns the per-vertex height above the base for the shader (as UV or vertex colour).
- **`areas/pieces/cloud.gd` (`Cloud`, `@tool`):** a `Polygon2D` piece with a `def`, a `seed`, `scale` and a "reroll" button in the inspector. Rebuilds its polygon when they change; visible in the editor.
- **`fx/cloud.gdshader`:** the bands by height above the base (`under` height and colour, `body`, `top`), halftone dots at the band edges (size setting), the rim on edges facing `sun_vector()` with `rim_outline`, the ink outline setting. Includes the depth shader's light and haze so a cloud matches its layer (say in `NOTES.md` whether it reuses `fx/depth.gdshader` with a cloud branch or a separate shader including its pieces).
- **Sky bench (`addons/workshop/sky_bench.gd`):** a sky gradient behind a few clouds; pick a `CloudDef`, edit it live, reroll seeds, flip the wind side, drag the sun direction. (SK3 adds the sun and moons, SK5 the stars.)

**Tests:** the base of an outline is flat to within `flat_base`'s wobble; no top point lies below the base; consecutive top points are `facet` apart (straight segments, no curve sampling); the tail ends within `tail_thin` of a point; `wind_side` mirrors the outline; the same seed gives the same outline; `tiers` 2 gives two flat bases.

**Done when:** in the bench the three presets read as flat-bottomed, chunky-topped clouds with thin trailing edges, and none looks like a ring of circles. Place a few by hand in `biome_ocean` (`-600`, `-300`) and check they haze correctly at noon. **Stop for review.**

---

## SK2: a drifting cloud field

**The work:**
- **`areas/pieces/cloud_field.gd` (`CloudField`):** fills a depth layer with clouds: a list of `CloudDef`s with weights, `count` (or `cover` 0–1), a height band in the area (`y_min`, `y_max`), and a seed. Spawns `Cloud`s, spaced so they don't stack up (minimum gap).
- **Drift:** each cloud moves with `Area.wind_at` at its height × a per-layer factor (far slower), plus a small per-cloud speed variation. Clouds that leave the area (plus a margin of the widest cloud) **wrap** to the other side with a new seed, so the sky never repeats exactly.
- **Slow change:** while drifting, a cloud's noise offset creeps (a few % of its height per minute), and its tail lengthens with wind strength, so clouds slowly reshape rather than sliding as stamps.
- **`biome_ocean`:** set its wind (start: direction 0°, a gentle 40 px/s, light gusts) and add three fields:
  - `-1000 backdrop`: many `streak`s and a few `bank`s, small and pale, high up.
  - `-600`: `bank`s and the odd `heap`, mid-height.
  - `-300`: 2–4 big `bank` / `heap` clouds, low, the ones the player flies past.
- Performance: note the frame cost of ~40 clouds in `NOTES.md` (polygons are cheap; the shader is the cost).

**Tests:** wrapping keeps the count constant; a wrapped cloud is placed off-screen upwind; drift speed scales with the layer factor and the wind; `cover` 0 spawns none; the minimum gap holds at spawn.

**Done when:** the ocean at noon has a sky with depth: high streaks barely moving, mid banks drifting, a couple of big low clouds sliding past, no visible pop or repeat. **Stop for review.**

---

## SK3: the sun and two moons (setting only)

**Goal:** the bodies in the sky, where they are at any hour, and the light they give, before clouds are lit by them (SK4).

**The work:**
- **A day count:** `Progress.day` (int, saved), bumped when `WorldTime` wraps past 24 (and by resting). `WorldTime.day()`. The moons' phases and set times read it.
- **`defs/sky_body_def.gd` (`SkyBodyDef`):** `size` (px at view 540), `color`, `glow` (halo colour and size), `appear_hour` and `set_hour` (when it comes over the top of the screen and when it touches the horizon), `path_x` (screen x at the top and at the horizon: a slanted descent, not straight down), `drift_per_day` (hours its times move each day; the Moon sets about 50 minutes later each day), `phase_days` (0: no phases) and `light` (strength and colour it gives the look while up). Content in `content/sky/`: **`sun.tres`**, **`moon.tres`**, **`small_moon.tres`**.
- **`SkyBody.place(def, hour, day) -> {visible, uv, t}`** (static): where on the screen the body is; `t` is the share of its path (0 at the top, 1 at the horizon, past 1 set and hidden), wrapping past midnight. Outside `appear_hour`–`set_hour` (plus that day's drift) it isn't drawn. **No rising:** the path only ever goes down.
- **A horizon on the Backdrop:** `horizon` (screen height, 0–1; start 0.78 for the ocean). Bodies set *behind* it: clipped below it, not faded.
- **The sun:** a flat disc, no outline, a halo in 2–3 bands with halftone at the band edges. As it gets low it turns from pale yellow to orange to red, **squashes a little** (wider than tall) in the last few degrees, and its halo widens along the horizon. Start: appears 13:00, sets 18:45 (just after the dusk key, so dusk's glow follows the disc down).
- **The Moon:** our moon. A grey disc with the **maria** as 2–3 flat darker shapes (a small baked texture or shapes in the shader; recognisable as our moon's face), a thin ink outline (question 1), a cool halo. **Phase** from the day: the terminator as a soft ellipse, the dark side faintly lit (earthshine) and darker than the sky so stars don't show through it. Low on the horizon it warms toward amber. Start: appears 20:30, sets 05:00, `drift_per_day` about +0.8 h, which pushes it into daytime for part of the month (a pale day moon, faded by the sky's brightness, is fine and real).
- **The small moon:** about a third of the Moon's size, paler and a little warmer, its own faster phase cycle. **A chunk taken out:** a bite from its edge (a big circle subtracted, the cut's edge faceted with 4–6 straight segments so it reads as broken rock, not a clean scoop), the inside wall a darker band facing away from the light. The bite's angle is fixed (it doesn't spin in view). Option: 3–5 tiny **fragments** trailing it along its path. Start: appears 22:00, sets 03:00, faster down the sky than the Moon.
- **Light from the bodies:** while a body is up, its position sets the look's rim direction (`sun_direction` points from the body's screen position toward the middle of the screen, so things are backlit from the west) and adds its `light`. The sun drives the day and dusk rims; at night the brighter moon above the horizon drives a cool, faint rim (both up: the Moon wins, scaled by phase). Applied **after** `look_at`, so the cycle's keys still set the overall light and the bodies only aim it. A setting `bodies_aim_light` (on by default) turns it off per area.
- **For the stars (SK5):** `SkyBody` exposes the moons' screen positions and brightness so the star pass can thin out around them.
- **Sky bench:** the three bodies on, time and day sliders, the horizon line, a phase override.

**Tests:** `place` at `appear_hour` is at the top, at `set_hour` at the horizon, halfway between them halfway down; hidden before appearing and after setting; it never moves up as the hour goes on (no rising); it wraps past midnight (the Moon at 02:00); `drift_per_day` moves the times on by that much per day; phase 0 and 0.5 are new and full; `Progress.day` survives save and load and goes up once per wrap; the rim direction points from the body toward the screen centre; with no body up at night, the rim strength is 0.

**Done when:** scrubbing `biome_ocean` from 13:00 to 06:00, the sun comes down, reddens, squashes and sets into the horizon line at dusk; later the Moon and the small moon (bite showing) come down through the night and set; changing the day changes the Moon's phase and when it sets. **Stop for review.**

---

## SK4: clouds through the day

**The work:**
- **Underside and rim by time:** new fields on `AtmosphereDef` (added to `LIGHT_FIELDS` so `look_at` blends them): `cloud_under` (colour multiplied into the underside band; base: a cool grey shadow, dusk: hot pink to orange, night: deep navy) and `cloud_rim` (strength of the rim; uses `sun_color`). Dusk's low sun lights the **undersides** (real sunset clouds glow from below), so at dusk the underside band can be brighter than the top.
- **Lit by the bodies (SK3):** rims face the sun or the brighter moon, wherever it is in the sky. **Silver linings:** a cloud in front of or near a body gets a bright edge (rim strength rises with closeness to the body's screen position) and covers the disc; the halo shows around it.
- **Night clouds:** dark silhouettes against the stars, a faint cool rim from the moon that's up (none when no moon is up). Far clouds at night go almost to the sky colour, so they read as patches where stars are missing.
- **Dawn:** dusk mirrored as now; the undersides light from the other side.
- **Weather hook (small):** `WeatherDef.cloud_cover` per phase (clouds arrive before the rain and leave after); `CloudField` takes `max(its own cover, the weather's)`. The `darkness` channel stays driven by rain for now; clouds driving it is noted for later, not built.
- **Bench:** a time slider so a cloud can be checked at dawn, noon, dusk and night.

**Tests:** the silver-lining rim is 0 far from any body and strongest at it; `cloud_under` at a base key is the area's own value; halfway between base and dusk is the blend; the underside band ignores `cloud_under` when its alpha is 0; `cloud_cover` 0 from the weather doesn't remove the field's own clouds.

**Done when:** scrubbing `biome_ocean` from 16:00 to 23:00, clouds go from grey-bottomed to glowing pink and orange underneath as the sun sets behind them, then to dark shapes with faint moonlit rims, with a silver lining when one crosses the Moon. **Stop for review.**

---

## SK5: the night sky (stars)

**The work:**
- **Stars in the Backdrop:** a star pass drawn over the sky gradient and under the picture (an internal `ColorRect` with `fx/sky.gdshader`, or folded into the fill's material; say which). Reuses `star_field()` from `fx/stars.gdshaderinc`, extended with:
  - **A few bright stars** (about 1 in 40) with a small 4-point glint, in the style of the sequin glints.
  - **Halftone dot stars** as an option for the faintest layer (dots on a grid, size by brightness) so it matches the print look.
  - **Colour:** mostly cool white, some warm, a rare pink; the existing `cool` / `pink` pair plus a `warm`.
- **Strength:** `AtmosphereDef.stars` (0–1, blended). Night 1, dusk 0.15, base 0. **`AtmosphereDef.star_fade`**: how far down the sky they reach at full strength (the horizon stays clearer). As the strength rises, stars appear **from the top down** (a screen-height threshold that lowers with strength) and brightest first.
- **Moonlight:** stars thin out around a moon that's up (fewer within a few moon-widths, scaled by its phase), and the whole field dims a little at full moon.
- **Motion:** they wheel very slowly with the hour (`WorldTime.hour()` offsets the field, a few screen widths across a whole night), plus a tiny parallax with the camera. Twinkle as now.
- **The rest of night (`content/atmospheres/night.tres`):** a darker zenith (`sky_top`), a faint **horizon glow** (a new `sky_glow` colour and `sky_glow_height`, a thin band above `sky_horizon`, for the ocean's horizon), and tune the light so the ocean's foreground silhouettes read against the stars. Check the other areas still look right at night (rail, town).
- **A faint band of stars (optional, if time):** a diagonal band of denser dot stars and haze (a Milky Way-like streak), off by default; a setting on night.
- **Sky bench:** stars on, strength and fade sliders, time slider.

**Tests:** `stars` 0 leaves the sky pixels unchanged; star strength next to a full moon is lower than far from it, and unchanged with no moon up; the star strength at a screen height is 0 below the fade line and rises toward the top; the threshold at strength 1 equals `star_fade`; `look_at` at 21:00 gives night's `stars`, at noon 0; the horizon glow at alpha 0 changes nothing.

**Done when:** at 20:00 in `biome_ocean` the first stars are out high up, by 22:00 the sky is full, clouds cover them where they pass, and the horizon has a faint glow. **Stop for review.**

---

## SK6: shooting stars

**The work:**
- **`ShootingStars` (static logic, `game/shooting_stars.gd`):** `next_after(t, rate, seed)` gives the time of the next one (random gaps, mean `1 / rate`); `streak_at(event, age)` gives head position, tail length and brightness over its life (a quick rise, a long glide, a flare and a fade at the end). `rate` (per minute) × the current `stars` strength, so none by day and few at dusk. Start point in the upper sky, angle mostly downward diagonal (random side, within `angle_range`), length and speed by a size roll.
- **Drawing:** in the sky shader as uniform arrays (up to 2 at once: start, direction, age, size): a bright head, a tapering tail that fades toward its end, a short-lived **ink-coloured smoke trace** left behind on the bigger ones (ends on ink, per the style rules). Hidden behind clouds for free.
- **A rare fireball** (about 1 in 15): longer, slower, warmer, breaks into 2–3 fragments near the end.
- **Settings** on the night look or the Backdrop: `meteor_rate`, `fireball_chance`. Debug key / bench button: spawn one now.
- Sound: none for now (note it as a later idea: a faint fizz for fireballs only).

**Tests:** `next_after` with rate 0 never fires; with strength 0 (day) none fire; over a long run the mean gap is close to `1 / rate`; never more than 2 at once; `streak_at` is invisible before age 0 and after its life; the head moves along its direction.

**Done when:** a night in `biome_ocean` has a shooting star every so often (start: a few a minute), the odd fireball, none at noon. **Stop for review.**

---

## SK7: tuning the ocean and other skies

**The work:**
- **`biome_ocean`'s own base atmosphere:** a bright, open ocean day (sky gradient, haze toward a pale sea blue) so the cycle has a real base here. Tune dusk and night against it.
- **Cycle check:** scrub a full day; fix any pop (stars, cloud rims, underside colour, the rim switching from the sun to a moon) at the keys. Run a full lunar month at high speed to check the Moon's set times and phases.
- **Water (optional):** if the ocean gets a `Water` node, turn on its `space_from` stars at night so the sea reflects them (the stars already exist there), and add a **glitter path** on the water below a low sun or moon.
- **Presets for other areas:** a `CloudField` preset per sky type (open ocean, overcast, clear night), so other outdoor areas can drop one in.
- **Performance:** measure the full sky at night (clouds + two moons + stars + a meteor) against `plans/performance.md`'s budget; note it.

**Done when:** `biome_ocean` holds up through a full live day with no pops, and two other outdoor areas take a cloud field preset without changes. **Stop for review.**

---

## Not in this (on purpose)

Clouds driving the weather's `darkness`, lightning, fog banks and cloud layers to fly through (the `upper_atmosphere` idea), the Seven Guns drawn in the sky (waits on the world bible review), rising bodies (they rise behind us), eclipses or the moons crossing each other, flying *into* clouds (they're scenery only), sound.
