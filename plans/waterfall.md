# Plan: waterfalls (flat colour, cel shaded)

Order: after `plans/rain.md` RN4 if possible (it adds looping sounds and the `wet` value this can use), otherwise any time; it doesn't depend on the rest of the rain plan. Three milestones (WF1–WF3), plus WF1b (a revision after the WF1 review). Decided 2026-11-26.

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or the other plans. **Stop for review after each milestone:** one `NOTES.md` entry and one git commit per milestone. Close `areas/rail.tscn` in the editor before editing it on disk.

**Why:** waterfalls, in a **flat colour, cel shaded** style: a few hard-edged flat tones, streaks that rush down, a curling lip at the top, churning foam and mist where it lands, landing in rail's water. **Lava falls and lava pools** are coming later in the underground plan (`plans/underground.md`); this pass is built so they're a second look, not new code (see "Accounting for lava").

## What's already there (build on it)

- **Water** (`plans/complete/water.md`): the `Water` piece (`areas/pieces/water.gd`, `fx/water.gdshader`), `WaterFeelDef` with `content/water/calm.tres` and `goo.tres`, `disturb(x, width, strength)` (scaled by the feel's `interaction`), `surface_global(gx)`, splash effects (`content/effects/splash*.tres`).
- **Particles** (`plans/complete/particles.md`): `Fx` layers, `AmbientEffect` (loops an effect in place, in its layer's space), `EmitShape`, the group shader's **metaball** cut and **posterize**, `EffectLayer.wind`, `fx_budget.gd`.
- **Wind:** `Area.wind_from(w, p, t)` / `Area.wind_clock()`; rain's `Area.wind_with_weather`.
- **Light and air:** `Area.track_look(material, item)` (a shader with its layer's light and haze), the `glow` group (skips the light), `LampLight`.
- **Occlusion** (`plans/complete/occlusion.md`): `Occluder` with `Mode` NONE / OUTLINE / HALFTONE / BOTH / FADE, for art in front of the player.
- **Rain** (`plans/rain.md`): `fx/rain.gdshader` (streaks in world space; a good reference for the streak maths), `WorldWeather`, and (RN4) looping sounds and `wet`.

## Decisions (proposed 2026-11-26; confirm at the WF1 review)

- **Flat colour, cel shaded:** 2–4 flat tones with hard edges (a thin anti-aliased edge only), **no halftone, no smooth gradients.** Optional ink outline on the fall's outer edges.
- **One `Waterfall` piece + a look resource** (`FallDef`), like `Water` + `WaterFeelDef`. Water is one preset (`content/falls/water.tres`); lava will be another.
- **The fall is a shader, the foam and spray are particles** (like rain).
- **Takes the light:** the fall gets its layer's light and haze (`Area.track_look`), so it darkens at night like the rest. (Lava will be self-lit: see below.)
- **Landing:** into a `Water` piece if one is under it (rail's water), else onto the terrain.

---

## WF1: the fall

**The work:**
- **`Waterfall` piece** (`areas/pieces/waterfall.gd`, `@tool`): a lip (its position and `width`), a `length` (how far it falls; or to the water / terrain below, found at load), `spread` (how much wider it gets toward the bottom), `lip_push` (how far it arcs out before falling straight: a short parabola at the top), `look: FallDef`. Draws one quad (or a short strip, for the arc) with `fx/fall.gdshader`. Shows in the editor.
- **`FallDef`** (`defs/fall_def.gd`): the tones (`base`, `light`, `dark`, `foam` colours), `speed` (px/s at the lip) and `accel` (how fast it speeds up as it falls), streak sizes (width and length; length grows as it speeds up), `edge_wobble` (the sides waver), `lip_band` (a lighter curling band at the top), `outline` (ink on the sides, width; 0 off), `glow` (skip the light; off for water), `refract` (bend what's behind; off for water), and the effects for the bottom (WF2).
- **`fx/fall.gdshader`:**
  - **Streaks:** stretched noise (or a column hash like the rain's) scrolling down, cut by thresholds into the flat tones: mostly `base`, `light` streaks, a few `dark` ones. Hard edges.
  - **Speed down the fall:** the scroll accelerates with distance from the lip (phase from the falling-body maths: a position that grows with the square of time, so streaks near the bottom are longer and faster).
  - **Edges:** the sides waver with slow noise; the bottom breaks up into the foam (WF2 covers it).
  - **The lip:** a lighter band at the top, curling over, with a slight bulge where it leaves the edge.
  - **Light and haze** through `Area.track_look`; `glow` skips the light step.
  - Keep the maths that decides the tones as a GDScript twin (static), so it can be tested.
- **Content:** `content/falls/water.tres` (blue-green tones, white streaks, an ink outline to try on and off).
- **Rail:** one waterfall from a rock ledge into the water (pick a ledge near the start that's in view; say which in `NOTES.md`).

**Tests (static):** the tone function only ever returns the `FallDef`'s tones (no blends except at the thin edge); the fall's speed grows with distance from the lip by `accel`; the lip arc starts at the lip and ends `lip_push` out; a `FallDef` with `glow` skips the light step and one without doesn't.

**Done when:** rail has a flat, cel shaded waterfall: rushing streaks that speed up as they fall, a curling lip, wavering sides, darker at night; it doesn't slide or swim when the camera moves. **Stop for review.**

---

## WF1b: revision after the WF1 review (2026-11-26)

**Feedback:** a good start but not there yet. Wanted: **only white** falling bits to start (no light/dark streaks); the falling bits **blend and smear together** instead of reading as separate dashes in columns; the **base water transparent**; **white wobbly edges** on the sides.

**References:** Taiji's waterfall (taiji-game.com, "57: Don't go chasing waterfalls"): two copies of a foam texture scrolling at slightly different offsets and speeds, two faster see-through layers under them, the base fading to clear toward the top, white edge textures on the sides that pinch in at the top, two particle systems at the bottom. The godotshaders.com "Waterfall shader": three samples of one noise scrolling down in slightly different directions, averaged into one value; edge falloffs added to that value; a hard alpha cut on (noise + edge opacity); hard foam cuts. Both build **one field** and cut it, which is what makes the bits merge. Use that idea; keep our flow maths and flat look.

**The work:**
- **One foam field instead of streak columns.** 2–3 layers of value noise (`vnoise`/fbm from `fx_common`), each stretched tall and riding the flow (the existing `travel(y) − time`, so the stretch and speed still grow toward the bottom), with different offsets, slightly different speeds and a small sideways drift each (left, none, right), **averaged** into one value. White where it's past `foam_cut`, hard edge. Because it's one averaged field, neighbouring bits join and smear into long shapes. Drop the column hash (`streak_width`, `streak_fill`, the light/dark shares) or keep them only behind an off-by-default option; don't leave dead uniforms.
- **White wobbly edges.** An edge term added to the field: rises sharply within `edge_foam` px of each side (a pow or smoothstep falloff, like the godotshaders one), the sides wavering with the existing `edge_wobble` noise. So the sides are a ragged white border that joins the foam inside rather than a line drawn on. Thinner (pinched) near the lip, as in Taiji. The same at the **lip** (a white band that breaks up into the flow, replacing the light band + dark curl) and the **bottom** (the foam band thickens into solid white, ready for WF2's foam particles to sit on).
- **Transparent base.** Between the foam the water is `base` at `base_alpha` (water ~0.3–0.4), **fading to clear over `top_fade` px below the lip**. The foam stays opaque. The outer silhouette is cut from the field too (a hard alpha cut, the edge term making it ragged), not a straight anti-aliased line.
- **Optional under-layer:** one faster, fainter layer under the white (Taiji's underlayer): a second cut of a faster field at `under_alpha` in `light`, off for water at first (`under_alpha` 0), so it can be tried later without new code.
- **Ink:** `outline` 0 in `content/falls/water.tres` (neither reference has it); keep the option.
- **FallDef:** new `foam_cut`, `foam_layers` (2–3), `layer_drift`, `edge_foam`, `base_alpha`, `top_fade`, `under_alpha`; `light`/`dark` stay (the under-layer, lava). Lava still works: `base_alpha` 1, crust on, its own cut.
- **GDScript twin:** `FallDef.foam_field(samples, edge, y, bottom)` (the averaging and the edge term) and `tone_at` updated: foam / base (with its alpha) / ink / crust only.
- **Workshop:** the new settings show in the Falls section; tune rail's fall live and put the values that read best in `water.tres`.

**Tests:** the field is in 0..1 and rises toward the sides (and the lip and bottom); the tone function returns only foam, base, ink or crust; base alpha is `base_alpha` mid-fall and 0 at the lip with `top_fade`; foam is opaque; with `foam_layers` 1 it's a single noise (no averaging); the existing flow tests still pass.

**Done when:** rail's fall is a see-through sheet with only white foam that runs and smears together as it speeds up, white wobbly edges that join it, a white lip breaking into the flow and a solid white bottom band; no swimming; darker at night. **Stop for review** (more comments may follow before WF2).

**Effect on WF2:** the foam particles and the foam band on the water use the same white (`foam`) and should look like the fall's bottom band carrying on, with no seam. The pool's cel option should sit well under a see-through fall.

---

## WF2: where it lands (foam, mist, spray, the pool)

**The work:**
- **Foam at the bottom:** an `AmbientEffect` at the base: white particles (`DOT` or `WISP`) churning, merged by the group shader's **metaball** cut and **posterized to 2 flat tones** (no halftone), so the foam is one boiling flat shape. Lit like the fall.
- **Mist:** a few big, faint flat shapes (metaball cut, one tone, low opacity) rising and drifting with the wind (`EffectLayer.wind` 1). Thicker for bigger falls.
- **Spray:** droplets thrown out from the base (`DRIP`), falling back.
- **Landing in water:** if a `Water` piece is under the fall:
  - A **foam band** on the surface around the base that spreads out and fades (flat white patches drifting outward on `surface_global`).
  - **Gentle movement only:** the landing should not set the water wobbling (playtest note: the water was jelly-like). Use the water's **chop-as-a-look** path (added to the drawn height, not the springs) near the base, or tiny pokes within the feel's `interaction` and limits. Never a steady stream of real pushes.
- **The pool's look matches the fall:** the `Water` shader gets a **cel option** (flat bands with hard edges and no halftone fringe; today `band_edge` is the halftone share), so the water under a flat fall can be flat too. Rail's water can stay as it is or switch; try both and say which reads better.
- **Landing on terrain** (no water under it): splash particles along the top edge it hits (`from_solids`-style, edges facing up near the base) and a small foam shape.
- **`FallDef` effects:** `foam_effect`, `mist_effect`, `spray_effect`, `landing_effect`, so another look (lava) can swap them.
- **Budget:** the bottom's particles go through `fx_budget.gd`; sleep when off screen (`AmbientEffect.sleep_off_screen`).

**Tests:** the landing finds the water under the fall (and none when there isn't one); the landing never pushes the springs past the feel's limits (or doesn't push them at all with the chop path); the foam band's patches move outward and fade; the `Water` cel option gives only flat band colours; the `FallDef`'s effects are the ones played.

**Done when:** the waterfall lands in rail's water in a flat boiling foam, with mist drifting with the wind and spray falling back, a foam band spreading on the water, and the water staying calm. **Stop for review.**

---

## WF3: flying through it, size and sound

**The work:**
- **Through the fall:** the player (and enemies) flying through it **part the sheet**: the shader carves a gap around them that closes again over about half a second (the fall's own space; a few recent positions passed as uniforms), plus a burst of spray where they enter and leave. Shots through it: a small splash, the shot carries on.
- **In front of the player:** a waterfall on a front layer can hide the player; give the piece an `Occluder` (FADE or OUTLINE, per piece) so the player still reads behind it. Check how it looks with the gap too.
- **Wind:** the lower part of the sheet sways slightly with the area's wind (and leans more in a storm).
- **Sizes:** check a thin trickle (narrow, slow, no mist), a medium fall (rail's) and a big wide one (more mist, a louder roar). Add these as notes on how to set the piece, not as more presets unless they're needed.
- **Far waterfalls:** on back layers, the shader alone (no foam particles, mist as part of the shader), hazed by its layer, so distant falls are cheap.
- **Rain (optional):** if RN4's `wet` exists, falls run a little heavier (wider, faster) while it's wet.
- **Sound:** a looping roar by distance to the player (bigger falls louder, muffled under water or indoors). Use RN4's looping voices if they're in; else add a minimal loop (a `SoundDef.loop` flag and a volume set each frame). Placeholder sounds are fine; say so.

**Tests:** the gap is there where the player passed and gone after its close time; a far waterfall plays no particles; the roar's volume falls with distance and is 0 past its range; with `wet` up, the fall's width and speed rise (if done).

**Done when:** flying through the waterfall parts it with a burst of spray and it closes behind you; behind a front-layer fall you're still readable; distant falls sit in the haze for free; the roar swells as you get close. Cost measured with the hitch log. **Stop for review.**

---

## Accounting for lava (for `plans/underground.md`)

Lava falls and lava pools are planned later. Keep these open while building the waterfall, so lava is a new `FallDef` + `WaterFeelDef` + look, not new code:

- **Nothing water-only hard-coded** in `Waterfall` or `fall.gdshader`: tones, speeds, effects and options all come from `FallDef`. Lava: slow (`speed` low, `accel` low), thick streaks, orange/yellow tones with **dark crust patches** drifting down (add a `crust` tone and size to `FallDef` now, off for water, if it's simple; otherwise note it).
- **Self-lit:** `FallDef.glow` (skip the light step) must work for the whole piece, including the bottom effects. Lava will also **give off light** (an `UG2` light zone or a `LampLight` at the base); leave a hook (a `light` setting or a child light the piece can turn on) but don't build lava's light now.
- **Heat haze:** `FallDef.refract` should work (bend what's behind and above the fall, using the refract shader's idea) even though water leaves it off.
- **The bottom effects swap:** lava uses embers, smoke and glowing splashes instead of foam, mist and spray (`foam_effect` etc. are per look).
- **Pools:** a lava pool is a `Water` piece with a thick feel (`goo.tres`-like: slow, heavy, little interaction), lava colours, the **cel option** from WF2, a glow option on the water (skip the light) and its own refract above. Keep `Water` general enough for that (the water plan already asked for colours, feel and splashes per piece).
- **Hazard later:** lava will hurt. Keep a simple hook (a signal or a flag when something enters the fall or the pool) so damage can be added without changing these pieces; no damage now.

## Not in this (on purpose)

Lava itself (underground plan), damage, flowing streams along the ground, splash puddles on terrain, halftone looks (this pass is flat by design).
