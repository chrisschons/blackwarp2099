# Plan: particles (sparks, debris, scenery emitters, wind, dust and smoke)

Order: after `plans/complete/light.md` (L0–L4 done). Five milestones (P1–P5). Decided 2026-11-25. The ideas behind this are in the project doc "claude/effects brainstorm", sections 1 and 4, and its test order steps 1–5; this file is the part being built.

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or the other plans. **Stop for review after each milestone:** one `NOTES.md` entry and one git commit per milestone.

**Why:** effects today are combat effects: they all draw on the play layer, in one `Fx` node that's in the `glow` group (so they skip the light). Scenery needs particles that live *in* the world's layers (parallax, haze, day and night light), plus better sparks and debris for combat, polygon-shaped emitters, and wind.

## What's already there (build on it, don't rebuild it)

- **`Fx`** (`game/fx.gd`) plays `EffectDef`s (`defs/effect_def.gd`) made of `EffectLayer`s (`defs/effect_layer.gd`). Particles are dictionaries stepped in `_step_group` and drawn in `_draw_group` / `_draw_particle` with the `DOT` texture (textured quads batch; `draw_circle` per particle cost ~50 ms with a few hundred). Caps: 700 over, 900 under.
- **Emitters already have:** bursts and rates (also by host speed), from point / circle / line / box, aim, speed / life / size with random parts and `power` scaling, `grow`, `drag`, `gravity`, `drift`, `jitter`, a flow field, alpha and size curves, a colour `Gradient`, particles `CIRCLE` / `DRIP` (stretched along velocity) / `SPLAT` / `SPRITE` (with `turn` along or `spin`), `ghosts`, `outline`.
- **Effect shaders:** an effect can draw inside one CanvasGroup running `fx/group_effect.gdshader` (stages: displace, **metaball** (blur + threshold), fog, bleed, dissolve, **halftone**, posterize, outline). Nested CanvasGroups don't work in this renderer.
- **The Workshop's Effects** section and effect lab (`addons/workshop/effect_lab.gd`, `fx_preview.gd`, `effect_timeline.gd`): preview and edit effects.
- **Area solids:** `area.solids` (`game/solids.gd`: `has_point_fast`, `push_out`) for collisions; the area's solid polygons are collected in `area.gd`.
- **Light:** `AtmosphereDef` looks, the depth shader (`fx/depth.gdshader`, light step + haze), the play layer's material, the `glow` group (skips the light), `ActiveWhen` (time windows on nodes).
- **Hitch logger:** `HitchLog` (`game/hitch_log.gd`) writes `reports/hitches.log` with a baseline every 5 s. Use it before and after each milestone.

## Decisions (2026-11-25)

- **Combat sparks and embers glow** (skip the light, like now). **Dust, debris, smoke and drips are lit** (they take the light and haze of the layer they're in). An `EffectDef.lit` flag says which.
- **Scenery effects draw in their own layer,** in that layer's space, so parallax, haze and light apply. The play-layer `Fx` stays for combat.
- **Procedural first:** shard textures and glints are made in code at startup, like `DOT`. Painted masks only where something looks too clean (not in this plan).
- **Style:** ink edges, halftone and posterized tones; end on ink, not on fading to nothing.
- **Particles and environment come before speed lines** (those stay TBD, not in this plan).

---

## P1: sparks that look like sparks (and no first-hit hitch)

**The work:**
- **Warm the effect shaders at load** (the same idea as the afterimage fix): `group_effect.gdshader` and `refract.gdshader` are drawn once, nearly invisible, when an area loads, so the first effect with its own shader doesn't compile mid-fight. The hitch log showed first-time `fx` entries; check they're gone.
- **A `STREAK` particle:** a tapered stroke along the velocity, length = speed × `streak` (a new setting, in seconds of travel) with a minimum of the particle's size, width = size. As it slows it shrinks toward a dot. Draw it so it still batches: a stretched, rotated textured quad (a small tapered streak texture made at startup, like `DOT`), not `draw_colored_polygon` per particle. Measure with many sparks (the F2 stress test idea: a key that plays 500 sparks).
- **An ink underlay:** with `outline` > 0 a streak gets a slightly longer, wider dark streak drawn under it (the hot core over ink), so sparks read on bright skies.
- **Collisions with terrain** (any particle kind): `collide` (on/off), `bounce` (0–1, how much speed is kept off the surface), `friction` (0–1, along it), `bounces` (how many before it dies or rests). Use `area.solids`: a point test along the step, the surface normal from the solid's nearest edge (add a `Solids.normal_at(p)` if there isn't one). Cheap: only for layers with `collide` on.
- **Embers:** a second layer in the spark effects: few, long-lived, small, on the flow field, slowly fading to ink. No new code if the existing settings do it; say in `NOTES.md` if they don't.
- **Content:** rework `content/effects/sparks.tres` and `spark-spray.tres`: streaks, white → yellow → orange → ink (`colors`), ink underlay on, one or two bounces, embers. Keep their current callers working.
- **Effect lab:** a ground line in the preview (on/off) so bounces can be tuned there.

**Tests (static functions):** streak length from speed (and its minimum); a bounce off a flat floor (normal up) keeps `bounce` of the vertical speed and `1 − friction` of the horizontal; a particle that's used up its `bounces` stops; `collide` off ignores solids.

**Done when:** sparks in the playground streak, bounce off the floor and leave a few embers, readable against a bright sky; 500 at once don't drop the frame (baseline in the hitch log); no first-hit hitch. **Stop for review.**

---

## P2: dirt and debris

**The work:**
- **A `SHARD` particle:** 4–6 jagged polygon textures baked at startup (like `DOT`; random 4–6 point outlines, white, ink-edged), one picked per particle, spinning (`turn = SPIN`), tinted by `colors`.
- **Settling:** with `collide` on, a particle slower than `rest_speed` on a surface stops, lies there for `rest_time`, then fades (to ink first, then out).
- **Landing effects:** `on_land` (an `EffectDef`) plays where a particle first hits a surface (a small ink splat, a dust puff). Limit it (`on_land_max` per effect) so a big burst doesn't spawn hundreds.
- **`EffectDef.lit`:** lit effects draw in a new **lit** node under `Fx` that uses the play layer's material (`Area._play_mat`: the light step) instead of the glow path. Default off, so existing effects don't change.
- **Content:**
  - `debris.tres`: shards with gravity, spin, bounce and settle, lit, a few landing splats.
  - `dust-puff.tres`: DOTs that grow and fade through the **halftone** stage (the way `halftone-explosion.tres` uses it), lit.
- **Hook them up** in at least two places: a blast that touches terrain (where `Bullets` blows against solids) plays debris + dust there; heavies' hits on terrain if that's simple. Say in `NOTES.md` what's hooked.

**Tests:** a slow particle on a surface comes to rest and fades after `rest_time`; `on_land` fires once per particle and no more than `on_land_max` per effect; a lit effect draws under the lit node, an unlit one doesn't; the shard textures exist and differ.

**Done when:** a bomb against a wall throws shards that bounce, settle and fade, with dust puffs and splats, and at night they're dimmed like the terrain while the sparks still glow. **Stop for review.**

---

## P3: scenery emitters and polygon shapes

**The work:**
- **`AmbientEffect`** (`areas/pieces/ambient_effect.gd`): a piece you place anywhere in an area (in a depth layer, the play layer or on a rig part) that **loops an `EffectDef` in place.** It steps and draws its own particles **in its own space**, so it moves, scales and parallaxes with its parent, and takes its layer's material (haze, light). Reuse `Fx`'s stepping and drawing (move them into functions both can call; don't copy them). Settings: the effect, `playing`, a cap, `sleep_off_screen` (stop stepping when its rect is off screen, with a margin; on by default). Works with `ActiveWhen` (time windows) as is.
- **Polygon emitters:** a new `From.POLYGON`:
  - The shape is a `Polygon2D` child of the AmbientEffect (or a node it names), in the emitter's space.
  - **Inside:** triangulate once (`Geometry2D.triangulate_polygon`), pick a triangle weighted by area, a uniform point in it.
  - **Edges** (`from_edge` on): pick an edge weighted by length, a point along it. Optional **facing filter**: `edge_facing` (a direction) and `edge_tolerance` (degrees), so only edges facing up (rain splashes), down (drips) or outward are used.
  - **Aim from the edge:** a new `Aim.NORMAL` (out of the edge) and `Aim.ALONG` (along it).
- **Area solids as the shape:** `from_solids` (on the AmbientEffect): use the area's solid polygons in view (with the facing filter) instead of a child polygon. Drips under every overhang, dust off every top edge.
- **A `GLINT` particle:** a 4-point star (two crossed tapered streaks, baked at startup), for sequins and crystal glints; size pulses in and out over its life.
- **Content:**
  - `drips.tres`: from down-facing edges, a short hang (slow start), then gravity, `DRIP` particles, `on_land` a tiny splat. Lit.
  - `sequin-glints.tres`: `GLINT`s inside a polygon, a few at a time. Glows.
  - A test area or a corner of rail: drips under one overhang (from solids), and an NPC with a sequin polygon on a rig part (`npc.gd`).

**Tests:** polygon sampling is uniform (many samples in an L-shaped polygon fall in each triangle in proportion to its area); edge sampling is weighted by length; the facing filter keeps only edges within the tolerance; `Aim.NORMAL` points out of the polygon; an AmbientEffect off screen doesn't step; its particles are in its parent's space (move the parent, they move).

**Done when:** drips fall from the overhang in rail and parallax with their layer (and dim at night); the NPC's dress glints as she moves; off-screen emitters cost nothing (baseline in the hitch log). **Stop for review.**

---

## P4: wind

**The work:**
- **Wind per area:** on the `Area` (an export group **Wind**): `wind_direction` (degrees), `wind_strength` (px/s), `gust_strength` (0–1), `gust_scale` (how big a gust is in the world), `gust_speed`. A static `wind_at(p, t)`: the base wind plus gusts from noise over position and time, so a gust visibly travels across the area.
- **Effects read it:** `EffectLayer.wind` (0–1, how much the wind moves this layer's particles: 0 for sparks and shards, 0.3 for drips, 1 for dust and smoke), added like `drift`. Scenery and combat effects both.
- **For later systems:** `wind_at` is what grass, cloth and vines will read (other plans). Keep it a plain static function.
- **Effect lab:** a wind arrow and strength in the preview.
- **Content:** dust motes in a sunbeam (an AmbientEffect in rail, tiny DOTs on the flow field, `wind` 1, by day only with `ActiveWhen`), so gusts are visible.

**Tests:** `wind_at` with gusts 0 is the base wind everywhere; with gusts, nearby points get similar values and far ones differ; a layer with `wind` 0 ignores it; `wind` 1 adds the full wind to the velocity.

**Done when:** in rail, motes and drips lean with the wind, and a gust moves through them visibly. **Stop for review.**

---

## P5: dust clouds and a smoke column

**The work:**
- **The group shader takes the layer's look:** an AmbientEffect whose effect uses the CanvasGroup (metaball, halftone, posterize) can't also use its layer's material (a CanvasGroup's material replaces it, and they don't nest). So `group_effect.gdshader` gets the light step and haze too (include `fx/light.gdshaderinc` and the depth shader's look uniforms), and the AmbientEffect feeds it its layer's look (as the area does for masked items). Lit off: as now.
- **A sine path:** `wave_amplitude` (px, growing with the particle's age by `wave_grow`), `wave_frequency`, so puffs sway sideways as they rise.
- **Content:**
  - `smoke-column.tres`: DOTs rising with a sine path, growing, merged by the **metaball** stage into one hard-edged shape, **posterized** to 2–3 tones with a halftone shade, `wind` 1 (it leans), a curl where it breaks up at the top (the flow field getting stronger with age, if a curve can drive it; else say so). Lit.
  - `dust-cloud.tres`: a swirl of DOTs merged by the metaball stage into one boiling ink shape, posterized. Lit. Played by a heavy landing or a big blast against terrain (with P2's debris).
  - Place a smoke column in rail (from a chimney or a wreck) as an AmbientEffect on a depth layer.

**Tests:** the wave offset at age 0 is 0 and grows with `wave_grow`; the group shader's look uniforms are set from the layer's look (a lit look reaches the group material); a smoke column's particles lean with the wind.

**Done when:** a smoke column in rail rises in one inky shape, sways, leans with the wind, sits in its layer's haze, and darkens at night; a big blast against terrain throws a dust cloud with the debris. **Stop for review.**

---

## Not in this (on purpose)

Shader-only scenery (rain, the smoke-column shader, star field, fog, waterfalls), occlusion (outline and halftone when behind objects), the verlet core (vines, cloth, ropes), grass, water and fluids, speed lines, painted masks. Those are later plans; P4's `wind_at` is the piece they share with this one.
