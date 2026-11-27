# Plan: weather, starting with rain

Order: after `plans/complete/occlusion.md` (or alongside; nothing here needs it). Five milestones, RN1–RN5. Drafted 2026-11-26. The idea is in the project doc "claude/effects brainstorm", section 2 ("Sky and weather: Rain") and section 4 ("Wind per area"); this file is the part being built. **Clouds and lightning are not in this plan** (see "Later" at the bottom); RN1–RN3 leave hooks for them.

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or the other plans. **Stop for review after each milestone:** one `NOTES.md` entry and one git commit per milestone. Close `areas/rail.tscn` in the editor before editing it on disk.

**Why:** rain that behaves like real rain. It starts as a light drizzle, builds, and when it's heavy it comes in **sheets**: bands of denser rain sweeping across the area with the gusts. It leans with the area's wind, and because it reads the same `wind_at` as everything else, a gust that bends the smoke also bends the rain and thickens it. Ink-styled, lit and hazed like the rest of the area.

## What's already there (build on it)

- **Wind:** `Area` export group *Wind* (`wind_direction`, `wind_strength`, `gust_strength`, `gust_scale`, `gust_speed`), the static `Area.wind_at(p, t, …)`, `Area.wind()` / `Area.wind_from(w, p, t)`, and one clock, `Area.wind_clock()`. Gusts are patches of noise moving downwind.
- **Particles** (`plans/complete/particles.md`): `Fx` layers (`DRIP`, `SPLAT`, `CIRCLE`, collide and `on_land`, `EffectLayer.wind`, `lit`), **`AmbientEffect`** with `from_solids` and **`EmitShape`**'s edge facing filter (splashes only on edges facing up), `fx_budget.gd`.
- **Water:** `Water.disturb(x, width, strength)`, `surface_global(gx)`, `content/effects/splash*.tres`.
- **Light and air:** depth layers (`DepthLayer`, depth from the name), `Area.track_look(material, item)` (keeps a shader in its layer's light and haze), `AtmosphereDef` haze (`background` / `foreground` and their strengths), zones easing the air in.
- **Clock:** `WorldTime` (static, stepped by the area you're in, saved in `Progress`).
- **Sound:** `Sfx.play(id, at)`, `SoundDef`s in `content/sounds/`.
- **Workshop** (`tools/workshop`) with the Light bench; debug keys in `ui/debug_hud.gd`.
- **Hitch logger:** check the baseline before and after each milestone.

## How real rain behaves (what we're copying)

These are the rules the look follows. Numbers are starting points; px values assume roughly 60 px to a metre at the play layer, so tune by eye.

- **Drop size grows with intensity.** Drizzle is fine drops (under 0.5 mm); heavy rain has big ones (2–5 mm). So light rain is thin, faint and dense-looking-but-weak; heavy rain is thick, bright-edged streaks.
- **Big drops fall faster.** Drizzle falls about 2 m/s, heavy drops 7–9 m/s. Here: about **500 px/s** at light, **1400 px/s** at heavy.
- **Streak length is speed × "shutter".** The eye sees a drop as a streak about as long as it falls in 1/40 s. So drizzle draws as short dashes, heavy rain as long lines. Length comes from speed, not a separate knob (one `shutter` setting).
- **The slant comes from the wind against the fall speed:** angle = atan(wind across ÷ fall speed). Small drops are pushed more, so **in the same wind, drizzle slants more than a downpour**. The rain angle is not a setting; it falls out of the area's wind.
- **Sheets are gusts.** In heavy rain the wind carries curtains of denser rain. Here, where the gust noise is strong, rain is denser and leans further; where it's calm, thinner. They move downwind at `gust_speed` because they *are* the gusts.
- **Visibility drops with intensity.** Heavy rain greys out the distance: far layers get more haze; inside a sheet the haze is stronger still.
- **Two kinds of rain, two shapes over time:**
  - **Steady rain** (a grey day): ramps in over minutes, stays light to moderate, wobbles a little, ramps out slowly.
  - **A storm** (a shower): the wind picks up first (a gust front), a few big fat drops, then a fast build to a downpour with sheets, pulses of harder and softer rain, then a long tail of drizzle as it passes.
- **Real rain pulses.** Even at a steady level it gets harder and softer every minute or two. A slow noise on the intensity keeps it alive.

## Decisions (proposed 2026-11-26; confirm at the RN1 review)

- **One number drives the look: `rain` (0–1).** 0 is dry, ~0.15 drizzle, ~0.4 moderate, ~0.7 heavy, 1 the worst it gets. Everything (density, drop size, fall speed, opacity, splashes, haze, sheets) is a curve of it, as static functions. The timeline (RN3) only moves this number.
- **Weather is the world's, exposure is the area's.** A static `WorldWeather` like `WorldTime` holds the current weather (saved in `Progress`), so it's still raining when you fly from rail to the next area. Each area has `rain_exposure` (0–1): 1 outdoors, 0 for rooms and underground, in between for something sheltered. An area can also **override** (a fixed weather for a story beat, or always raining).
  - *Alternative:* weather per area only. Simpler, but it stops raining at every door.
- **Rain makes the wind.** While it rains, the area's wind gets stronger and gustier by the weather's `wind_boost` and `gust_boost` (a storm's gust front). This goes into `Area.wind_at`'s inputs (through `Area.wind()`), so grass, smoke, floaters and the water's chop all react to the storm together. An area with no wind of its own takes the storm's direction from the weather.
  - *Alternative:* rain only reads the wind, never changes it. Easier to reason about, less storm-like.
- **The rain is a shader, the splashes are particles** (as in the brainstorm). Drops are never simulated one by one.
- **Rain is drawn in three bands by depth:** far (behind the far depth layers, fine and faint, hazed), mid (behind the play layer), near (in front of the play layer, thick ink, few). Each band parallaxes like a depth layer at its depth, so rain doesn't slide with the camera.
- **Ink style:** streaks are ink lines with an optional paper-coloured edge (so rain reads on dark backgrounds too), no halftone by default (playtest note 2026-11-26: halftone is a tool, not a default). The sheet veil may use it; try both.

---

## RN1: the rain shader and the bench

**The work:**
- **`fx/rain.gdshader`:** streaks in a **sheared hash grid** in world space: the grid is sheared by the slant, each cell holds at most one drop with a random offset, phase, length and brightness, and the drop moves down the sheared column over time. Uniforms: `density` (share of cells with a drop), `fall_speed`, `shutter` (streak length = speed × shutter), `thickness`, `slant` (from the wind), `ink` / `edge` colours, `opacity`, `world_offset` and `parallax` (so it stays in the world), `seed` (so bands don't match).
  - Thickness tapers at both ends (a brushed dash, not a rectangle).
  - Variation per drop: length ±30%, speed ±15%, so it doesn't read as a grid.
- **`RainLook` (static, `game/rain_look.gd`):** `rain` (0–1) → the shader settings: density, fall speed, drop thickness, opacity, splash rate (for RN4), haze add (for RN3). Curves as exported values in a `WeatherDef` (`defs/weather_def.gd`) so they're tuned in the inspector, with the defaults from "How real rain behaves".
- **`Rain` node (`areas/pieces/rain.gd`, `@tool`):** a screen-covering quad that follows the camera, with the shader. One band for now (the play layer, depth 0). Settings: `intensity` (0–1, for testing until RN3), `def` (WeatherDef). Reads the area's wind once a frame for the slant: `slant = atan2(wind.x × drift_share(rain), fall_speed)`, with `drift_share` higher for small drops.
- **Workshop: a Rain bench** next to the Light bench: an intensity slider, the area's wind controls, a backdrop picker (light sky, dark sky, rail's art), and a readout of the settings `RainLook` gives at this intensity.
- **Debug builds:** two free keys in `ui/debug_hud.gd` step `rain` down and up by 0.1 (show the value on the HUD).
- **Rail:** place one `Rain` (intensity 0 by default; the keys turn it up).

**Tests (static):** density, size and fall speed grow with `rain`, and `rain` 0 gives density 0; streak length is fall speed × shutter; the slant is 0 with no wind, leans downwind, and is larger for drizzle than for heavy rain in the same wind; the shader's world offset makes a drop stay put in the world when the camera moves (the offset maths as a static function).

**Done when:** in rail, turning the rain up goes from a few short faint dashes to dense long streaks, falling faster and leaning with rail's wind, steeper in a downpour than in drizzle; flying around, the rain stays in the world (no sliding with the camera). The bench shows the same. Cost of the one band measured. **Stop for review.**

---

## RN2: depth bands, gusts and sheets

**The work:**
- **Three bands** (far, mid, near) by depth (start: -800, -150, +200; settings on the `Rain` node). Each parallaxes at its depth (the depth layers' scale maths), takes its layer's light and haze through `Area.track_look`, and has its own look multipliers: far is fine, faint, dense and hazed; near is thick, few, slightly blurred, darker ink.
  - The near band stays sparse so it never hides the player (a cap on its opacity).
- **The wind across the screen:** the shader needs the same gusts `wind_at` gives, not its own noise. Each frame, sample `Area.wind_from` along a row of points across the view (16–32 per band, at that band's depth) into a small 1D texture (wind x, wind y, gust factor). The shader reads it per column for the slant and the density. One source of truth, so the rain's gust and the smoke's gust are the same gust.
- **Sheets:** above `sheet_from` (default `rain` 0.55), density and slant are multiplied by the gust factor, scaled by `sheet_strength(rain)`: curtains of rain that move downwind. Plus a **veil**: a faint wash of the haze colour (or halftone, try both) where a sheet is, so a sheet reads as a wall of water, not just more lines.
- **A storm's wind (the "rain makes the wind" decision):** `Area.wind()` adds the weather's `wind_boost × rain` to the strength and `gust_boost × rain` to the gusts. With no area wind, the weather's direction is used. Make it one static function (`Area.wind_with_weather(settings, weather, rain)`) so it's testable, and so grass and cloth get it for free later.
- **Bench:** a band toggle each; a "gust passing" button (one strong gust moving through); sheet settings.

**Tests:** the sampled row matches `wind_at` at those points; with gusts 0 the row is flat; sheet strength is 0 below `sheet_from` and grows above it; the weather's wind boost is 0 when dry and adds up with `rain`; with no area wind the storm's direction is used; the near band's opacity never passes its cap.

**Done when:** in rail at heavy rain, sheets visibly sweep across downwind with the gusts, the far rain greys into the haze, the near band reads as close (bigger, faster parallax) without covering the player, and smoke and motes lean harder at the same moments the rain does. Cost of three bands measured. **Stop for review.**

---

## RN3: weather over time (light, build, heavy, ease off)

**The work:**
- **`WorldWeather` (static, like `WorldTime`):** the current weather (`WeatherDef`) and how far into it we are; stepped by the area you're in; saved in `Progress`. `rain()` gives the intensity now; `wind_boost()` etc. for RN2's wind.
- **The shape of a weather, in the `WeatherDef`:** phases in minutes (real time, not the day clock: a storm shouldn't take a whole in-game day): `onset`, `build`, `peak`, `ease`, `tail`, with a level each and an ease curve between them. Plus a slow **pulse** noise on top (amplitude and period), so even a steady rain gets harder and softer. All one static function: `WeatherDef.rain_at(def, t)`.
- **Two weathers to start (`content/weather/`):**
  - `steady-rain.tres`: 3 min onset to ~0.25, holds 0.2–0.4 with pulses for 8 min, 4 min ease out. No sheets.
  - `storm.tres`: wind boost leads by ~20 s (the gust front), then a few big drops (a short `big_drops` phase: low density, large size), 1 min build to ~0.8, peak 3 min with strong pulses and sheets, 2 min ease to ~0.2, 4 min drizzle tail.
  - (`big_drops` means RN1's curves need a size override per phase: phases may set `size_bias`.)
- **When it rains:** a `WeatherSchedule` (in `content/world.tres` or its own resource): dry spells of `dry_min`–`dry_max` minutes, then a weather picked by weight. Start with rain rare enough to feel like an event. Debug: a key to start the next weather now, and one to skip a phase.
- **Areas:** `rain_exposure` (0–1) and `weather_override` (none, a fixed WeatherDef, or dry) on `Area` (export group *Weather*, next to *Wind*). The rain an area shows is `WorldWeather.rain() × rain_exposure`. Set rooms (`lock_camera`) and town interiors to 0 by default in the template's notes.
- **The air:** heavy rain adds haze (`RainLook` haze add × rain): stronger background haze and a little less contrast, blended on top of the time of day's look the same way zones ease in. Also a `darkness` channel (0 for now) that later clouds will drive.
- **Bench:** scrub a weather's timeline with a slider, play it at 10× speed, see the `rain` curve drawn with a marker.

**Tests:** `rain_at` is 0 before the onset and after the tail; it reaches each phase's level at the end of the phase; the pulse never pushes it below 0 or above 1; the gust front's wind boost leads the rain; an area with exposure 0 shows no rain while the world is raining; an override wins over the world's weather; saving and loading keeps the weather and where it is in it; the schedule never starts a weather during a weather.

**Done when:** in rail at 10× (debug), a storm comes in: the wind picks up, a few fat drops, it builds, sheets sweep through, it pulses, eases off to drizzle and stops, and the haze follows it; a steady rain ramps in gently and never sheets; flying into a room it's dry, back out it's still raining at the right point. **Stop for review.**

---

## RN4: splashes, water and sound

**The work:**
- **Splashes on surfaces:** an `AmbientEffect` with `from_solids` and the edge facing filter (edges facing up), emitting `rain-splash.tres` at `RainLook` splash rate × the edge length in view. Near the camera only (the play layer and the near band's depth). Small: a 2–4 droplet crown and a short-lived flat ring (`SPLAT`). Heavy rain: bigger crowns, a faint mist along the edges (DOTs, `wind` 1).
- **Rain on water:** `Water` reads the area's rain: tiny `disturb` pokes at random x in view (rate and strength by `rain`), so the surface roughens in a downpour, plus small ring splashes. It should *not* make the jelly wobble worse (playtest note 2026-11-25): keep the pokes tiny and many; if it still reads as jelly, use the chop-as-a-look path from SW5 instead of real pokes.
- **Drips:** drips under overhangs (P3's drips, `from_solids`, edges facing down) turn on and up with rain and stay on a little after it stops (wet things keep dripping). A `wet` value in `WorldWeather` that rises with rain and dries over a few minutes.
- **Sound:** three loops crossfaded by `rain`: light patter, steady rain, heavy roar; louder in sheets (from the gust factor near the player). Muffled (low-pass) indoors where `rain_exposure` is between 0 and 1. If `Sfx` has no looping voices, add them (a `SoundDef.loop` flag and a volume you can set each frame). Placeholders are fine if the sounds aren't quick to make; say so.
- **Budget:** splashes and drips go through `fx_budget.gd`; the cap drops splashes first.

**Tests:** splash rate is 0 when dry and grows with `rain`; only edges facing up emit; `wet` rises while raining, falls after, and drips follow `wet` not `rain`; the loop volumes add up to a steady loudness across the crossfade; water pokes stay under the strength limit.

**Done when:** in rail during a storm, rocks and ledges fizz with splashes, the water surface goes rough without wobbling like jelly, ledges keep dripping a while after the rain stops, and the sound swells with sheets and fades into drizzle. Cost at peak measured. **Stop for review.**

---

## RN5: tuning and other "rains" (after playing RN1–RN4)

Left open on purpose, from what Chris finds. Likely:
- Feel: the curves in `RainLook`, the sheet strength, how often it rains, how long storms are.
- The near band: too much or too little? Rain on the player and mount (drops bouncing off, a wet sheen)?
- **The same shader, other settings** (the brainstorm's list): ash, snow (slow, big, wandering with the flow field), spores, Warp motes, and **Black Ink rain falling upward near a Warp leak**. Each a `WeatherDef` with its own `RainLook` curves (and a `fall_direction`).
- Gameplay hooks if wanted: rain putting out `on_fire`, sheets hiding you from enemies (lower sight range inside a sheet).

---

## Later (not this plan): clouds and lightning

RN1–RN3 leave hooks so these slot in without changing the rain:
- **Clouds:** the Moebius-style cloud shader from the brainstorm in the far layers and backdrop. The `WeatherDef` gets `cloud_cover` per phase (clouds arrive before the rain and leave after); clouds drive the `darkness` channel from RN3, which darkens the light step.
- **Lightning:** flashes in the background during a storm's peak: a short bright light step on the far layers and backdrop (and a silhouette flash of the near layers), a bolt drawn as ink strokes in the clouds, thunder delayed by distance. Rate from the weather's phase. The world bible's sky is an eclipsed, colour-cycling sky, so lightning may want to be strange (Warp-coloured, or lighting up the Seven Guns).
