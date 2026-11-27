# Plan: wispy swirls around an object (Taken first, Spirit second)

Order: after `plans/complete/particles.md` (done); independent of `plans/complete/water.md` (SW4 can come before or after). Two milestones (WS1, WS2). Decided 2026-11-26.

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or the other plans. **Stop for review after each milestone:** one `NOTES.md` entry and one git commit per milestone.

**Why:** wispy swirls coming off an object, like Destiny's Taken enemies (WS1) and Smash Bros' spirit sprites (WS2). They live in **world space**: an object standing still wears them; a moving one leaves them streaming behind for a moment, not long.

**The wider goal of this pass:** try effects that **don't use halftone** and **aren't plain circle dots.** Halftone stays a tool, not a default: not everything needs it. Brush-like effects come next (a later plan); keep the new pieces general enough to reuse there (shaped particle textures, ribbons with their own look).

## What's already there (build on it)

- **`Fx`** (`game/fx.gd`) with a **host**: an effect played with `host` follows it, but its particles stay where they were born (world space). That already gives the trailing.
- **Emitters:** edge emitting with `Aim.NORMAL` (`EmitShape`, `game/emit_shape.gd`), the flow field (curl-like drift), `drift`, `drag`, `rate_by_speed` (more while the host moves), `size_over` / `alpha_over` curves, `colors` gradients, `STREAK` (a tapered stroke along the velocity), `EffectDef.lit`.
- **Ribbons** (`EffectLayer.Kind.RIBBON`, `_draw_ribbon`): a tapering trail behind a host, with `width_over` and `alpha_over`.
- **The group shader** (`fx/group_effect.gdshader`): **metaball** (blur, then a hard cut) with an **outline** just outside the cut, **posterize**. Halftone is a separate stage: leave it off here.
- **The Workshop's effect lab** (`addons/workshop/effect_lab.gd`, `fx_preview.gd`): the preview host can circle (`host_speed`), there's a ground line and a wind arrow.

## Decisions (2026-11-26)

- **No halftone in either effect.** Shapes come from the metaball cut, shaped particle textures and ribbons, not dots.
- **Taken (WS1):** dark, almost black wisps (the Ink) with a bright rim. Fits the world: a quiet tell for Warp-touched things. Not lit by the area's light (it's its own thing); test lit too and note which reads better.
- **Spirit (WS2):** bright, saturated flame tongues with a lighter core, **added** (additive blending), glowing (unlit).
- **Short:** wisps live roughly 0.3–0.6 s. Moving leaves a short wake, not a long trail.

---

## WS1: the Taken effect

**The work:**
- **The outline as the emit shape, from the sprite:** a way to emit from an object's silhouette without drawing a polygon: trace the sprite's (or rig part's) opaque area into polygons at load (`BitMap.create_from_image_alpha` + `BitMap.opaque_to_polygons`, with a small grow and simplify), cached per texture. An effect played on a host with a sprite (or rig) can use it as its `EmitShape` (edges, `Aim.NORMAL`). Name the option clearly (e.g. `from_host_outline`). If a rig with many parts makes this heavy, trace the rig's parts once and merge, or let a rig give one hand-drawn outline polygon; say which in `NOTES.md`.
- **A `WISP` particle:** a soft-ended, slightly curved flame/teardrop shape baked at startup (like `DOT`, `SHARD` and `GLINT`), drawn stretched along the velocity (reuse the `STREAK` drawing path so it still batches), with its own taper. Not a circle and not a hard streak.
- **The look, through the group shader (no halftone):** wisps drawn dark, merged by the **metaball** stage into continuous tendrils; the **outline** stage as the bright rim (colour per effect: a cold white or a sickly Warp colour); optional **posterize** to 2 tones. If the rim needs to be inside the shape (a glow on the edge of the ink) rather than outside, add that as an outline option.
- **Motion:** emitted from the outline outward, then the flow field curls them, a little upward drift, drag, almost no inherited host velocity (so a moving host leaves them behind), `rate_by_speed` so they thicken while moving. Size grows a little then shrinks; ends on ink.
- **Content:** `content/effects/taken.tres` (looping, on a host).
- **Effect lab:**
  - A **sprite in the preview** to wear the effect (pick one of the enemy or NPC sprites), so the outline emitting can be seen.
  - **Drag the host with the mouse** (in addition to circling), to judge the trailing by hand.
- **Try it in game:** a debug way to put `taken.tres` on an enemy (e.g. an `EnemyDef` field `aura: EffectDef`, or a playground click item); one Taken drifter in the playground.

**Tests:** the traced outline of a test texture (a filled square with a transparent border) is close to that square; edge samples from it face outward; a host-played effect's particles don't move when the host moves (world space); with `rate_by_speed` more are emitted while the host moves than at rest; a `WISP` particle is drawn through the batched path (no per-particle polygons).

**Done when:** in the lab and on an enemy in the playground, dark tendrils with a bright rim curl off the silhouette at rest and stream out behind briefly when it moves, with no halftone and no visible dots. Note the cost (hitch log baseline with a few Taken enemies on screen). **Stop for review.**

---

## WS2: the Spirit effect

**The work:**
- **Additive blending per effect:** an `EffectDef` (or layer) `blend` setting: mix (default) or add. Added effects draw in their own node (or group) with `blend_add`, so they don't change the others.
- **Ribbon tongues:** a new ribbon option: the ribbon trails behind a **moving point near the host**, not the host itself: N points (`tongues`) that circle the outline (or a radius) with noise in their speed and distance, each dragging a ribbon. Ribbon points stay in the world, so moving the host streams the tongues behind it. Settings: `tongues`, `orbit_radius` (or the traced outline), `orbit_speed`, `orbit_noise`, and the ribbon's existing `width_over`, `alpha_over`, `life`.
- **Ribbon looks:** a colour along the ribbon (head to tail, from `colors`) and a **lighter core** (a second, thinner ribbon drawn over each one, or a core colour in the same draw). Check the ribbon's per-segment polygons stay cheap with a few tongues on several hosts; if not, batch them into one polygon per ribbon.
- **Wisps too:** a few `WISP` particles added (blend add) between the tongues, rising, so it flickers like a flame.
- **Content:** `content/effects/spirit.tres` (looping, on a host): saturated colour fading to white at the core, unlit, additive.
- **Try it:** on an NPC or a pickup in the playground (and in the lab with a sprite).

**Tests:** a tongue's point stays within `orbit_radius` (plus the noise) of the host; the ribbon behind it is made of points left in the world (moving the host doesn't move them); additive effects draw with `blend_add` and others don't; the core is drawn over the ribbon and narrower.

**Done when:** a bright, flickering spirit wears the object at rest and streams flame tongues behind it when it moves, additive and glowing, with no halftone and no visible dots. **Stop for review.**

---

## Not in this (on purpose)

Brush-like effects (next plan: painted or procedural brush stroke textures, dry-brush edges; the `WISP` texture and ribbon looks here are a start), an aura shader hugging the silhouette (only if particles and ribbons aren't enough), gameplay for Taken or spirit things (which enemies, what it means).
