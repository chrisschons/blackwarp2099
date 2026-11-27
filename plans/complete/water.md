# Plan: spring water along the bottom of rail

Order: after `plans/complete/particles.md` (P1–P5 done). Five milestones (SW1–SW4, then SW5 after playing them). Decided 2026-11-25. The idea is in the project doc "claude/effects brainstorm", section 3 ("Water surfaces: spring columns"); this file is the part being built. (SW, not W: W2–W4 are the wave room in `PLAN.md`.)

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or the other plans. **Stop for review after each milestone:** one `NOTES.md` entry and one git commit per milestone. Close `areas/rail.tscn` in the editor before editing it on disk.

**Why:** a body of water along the bottom of rail (7200 × 900, view 750) whose surface is a row of springs: things that enter it, leave it or move through it make waves that travel, bounce off the ends and die out, with splashes, a wake, bubbles and bobbing debris. Ink-styled, lit and hazed like the rest of the area.

## What's already there (build on it)

- **Particles** (`plans/complete/particles.md`): `Fx` and its layers (`STREAK`, `SHARD`, `DRIP`, `SPLAT`, `GLINT`, collisions and `on_land`, `EffectDef.lit`), **`AmbientEffect`** (loops an effect in place, in its layer's space; `sleep_off_screen`), **`EmitShape`** (`game/emit_shape.gd`: polygon inside / edge sampling, facing filter), `Aim.NORMAL` / `ALONG`.
- **Wind:** `Area` wind settings and the static `Area.wind_at(p, t, …)`.
- **Light:** the depth shader's look, `Area.track_look(material, item)` (keeps an item with its own shader in its layer's light and haze, from P5), `fx/refract.gdshader` (heat haze: bends what's behind).
- **Solids:** `area.solids`; `Bullets` tests shots against it.
- **Sound:** `Sfx.play(id, at)`, sounds as `SoundDef`s in `content/sounds/`.
- **Hitch logger:** check the baseline before and after each milestone.

## Decisions (proposed 2026-11-25; confirm at the SW1 review)

- **One `Water` piece** (`areas/pieces/water.gd`, `@tool`): a rectangle given by its surface line (left x, right x, surface y) and filled down past the bottom of the area. Rail gets one along its whole width.
- **Where in rail:** on the **play layer**, drawn **over** the player and the rocks it reaches (so what's in the water is seen through it, bent), with the surface low enough that the lowest rocks (`RockLand`, around y 730–780) stand in it. Start around **y 840** and adjust in the editor; say where it ended up in `NOTES.md`.
- **Shots stop at the surface** with a small splash (simple and readable). Bombs and heavies make big splashes.
- **The player can go in:** slowed (drag) and gently pushed back toward the surface; out of the water, normal flight. Enemies get the same drag unless they're marked as swimmers later.
- **Ends reflect:** waves bounce back off both ends of the water.

---

## SW1: the surface and the look

**The work:**
- **The springs:** columns every `spacing` px (default 8; 7200 px is 900 columns), each with a height offset and a velocity in `PackedFloat32Array`s. Each physics tick: a spring back to rest (`stiffness`), `damping`, then `spread` to the neighbours over a few passes (`passes`, default 4). Ends reflect. All of it as static functions on plain arrays, so it's testable.
- **Cheap when calm:** skip stepping when every column is near rest (and the wind chop is off), and only step a window around the camera plus a margin when the rest is calm. Measure: the hitch log baseline should stay where it was.
- **The look:**
  - The body as one filled polygon from the column heights down to below the area's bottom; an **ink line** along the surface (the area's outline width, like `AreaShape`).
  - **Darker with depth:** a gradient from the surface colour to a deep colour, cut into 2–3 bands with **halftone** dots between them (the shared halftone functions).
  - **Refraction:** the body bends what's behind it (`fx/refract.gdshader`'s idea, inside the water's own shader).
  - **Lit:** the water's shader gets its layer's look through `Area.track_look`, so it darkens and blues at night and takes the haze.
  - A thin **lighter band** just under the surface line (foam / the lit top of the water).
- **Settings on the piece:** surface (left, right, y), `spacing`, `stiffness`, `damping`, `spread`, `passes`, colours (surface, deep), band count, halftone size, refraction amount, `idle_wave` (a small travelling wobble so still water isn't dead flat).
- **In the editor:** the water draws at rest (no simulation), so it can be placed.
- **Rail:** place one along the bottom.

**Tests (static):** still water stays flat; a poke at one column spreads to its neighbours on the next steps; the total height energy shrinks over time with damping; a wave reaching an end comes back (reflects); the calm check is true only when every column is near rest; the surface height at an x between two columns is their blend (`height_at(x)`).

**Done when:** rail has water along the bottom: ink surface line, bands and halftone with depth, the rocks' bases seen bent through it, darker at night; poking it from a debug key (or the Workshop) makes waves that travel and bounce off the ends. **Stop for review.**

---

## SW2: things make waves (and splashes)

**The work:**
- **`Water.disturb(x, width, strength)`:** pushes the columns under `x` (a soft bump `width` wide). Everything below calls it.
- **Entering and leaving:** the player, enemies and heavy pickups crossing the surface push it by their vertical speed (down going in, up coming out) and play a **splash** scaled by that speed.
- **Moving through:** while in the water, a **wake**: small pushes behind them along the surface, scaled by speed.
- **Skimming:** flying fast just above the surface (within `skim_height`) leaves a **spray trail** and small pushes, like downwash from the mount. (This is likely the best moment in the water; tune it.)
- **Shots:** a shot crossing the surface stops with a small splash and a push (`Bullets`: test the surface like it tests solids). Bombs and blasts at or near the surface: a big push and a big splash.
- **Particles:** `Fx` particles with `collide` that hit the water (shards, drips, sparks) make a tiny splash and a tiny push; shards **sink** (slow, fade to ink) instead of bouncing; sparks die with a hiss (a tiny splash). The water is found like `solids` (the area knows its water).
- **Content (`content/effects/`):** `splash.tres` (droplets thrown up and out, `DRIP` / `CIRCLE`, gravity, landing back in the water; lit), `splash-ring.tres` (a flattened ring on the surface), `spray.tres` (the skim trail; wind 0.5), `wake.tres` (small, short). Splash size scales by `power`.
- **Sound:** a splash (big and small) and a skim loop, through `Sfx`. If making sounds isn't quick with the current tools, use placeholders and say so.

**Tests:** `disturb` pushes the column under `x` most and fades with distance; a crossing's push follows the vertical speed's sign and size; a shot below the surface after a step is stopped; a sinking shard ends below the surface and fades; the skim check is true within `skim_height` above the surface and false higher up or in the water.

**Done when:** flying into the water splashes and makes waves that travel off along the rail; skimming leaves a spray trail; shooting the water makes small splashes; a bomb makes a big one; debris sinks. **Stop for review.**

---

## SW3: being in the water

**The work:**
- **The player in the water:** `Tune.water_drag` (slows movement, e.g. 0.55 of normal speed) and `Tune.water_lift` (a gentle push back up toward the surface); boost still works but is damped. Out of the water: normal flight. Smooth the change at the surface (a few px of blend) so it doesn't feel like a wall.
- **Enemies:** the same drag (an `EnemyDef` flag `swims` for later, off by default: swimmers ignore it).
- **How it looks:** what's under the surface is already seen through the refracting body (SW1). Add a slight **tint** toward the deep colour for the player and enemies under water, and **bubbles** off the player while submerged (an effect on the player, rising and dying at the surface).
- **Sound:** a muffled mix while the camera's centre is under the surface (a low-pass on the music and SFX buses), if `Sfx` makes this simple; else note it for the feel pass.

**Tests:** in the water the player's top speed is `water_drag` of normal; above the blend zone it's normal; at rest under water the player drifts up; the blend at the surface is smooth (halfway in the blend zone gives halfway values).

**Done when:** diving in slows you and lifts you gently back up, you trail bubbles, enemies that follow you in slow down too, and coming out feels smooth. **Stop for review.**

---

## SW4: life on the water

**The work:**
- **Wind chop:** small pushes across the surface from `Area.wind_at` (stronger gusts, bigger chop), so the water and the smoke, motes and drips all move with the same wind.
- **Floating things:** a `Floater` piece (a sprite on the water): it bobs on `height_at(x)`, tilts with the surface slope, drifts with the waves and the wind, and pushes the water a little when something hits it. Place 3–4 bits of wreckage along rail.
- **Bubbles from below:** an `AmbientEffect` with a polygon under the surface, rising bubbles that pop at the surface (a tiny ring) — a few spots, not everywhere.
- **Drips meet the water:** the drips from P3 that fall into the water make tiny rings and pushes (they already `collide`; this is SW2's particle hook).
- **Night:** lamps near the water get a broken, rippling **reflection** streak on the surface (a glow strip under each `LampLight` within range, wobbling with the surface), if it's cheap; else note it for later.

**Tests:** a floater's height and tilt follow `height_at` and the slope; chop is 0 with no wind and grows with the gust strength; a bubble that reaches the surface pops (ring) and goes.

**Done when:** rail's water is never quite still (chop and gusts), wreckage bobs and rides the waves, bubbles rise in a few spots, drips ring the surface, and at night lamps shimmer on it. **Stop for review.**

---

## SW5: calmer, subtler water (and a goo setting for the jelly)

Order: after SW4 (done). Decided 2026-11-26, after playing SW1–SW4.

**Why:** it all works, but the water feels like **jelly** and moves far too much. Worst: **a floater starts bouncing and never stops, getting bigger and bigger.** The water should be **subtle and less interactive overall.** The jelly feel is still worth keeping as a setting for a thicker element later (goo, tar, Ink; see the playtest notes in `NOTES.md`).

### Why the floater runs away (from the code)

- **It feeds its own motion back into the water.** `Floater._physics_process` ends with: when `|vel.y| > 40`, `_water.disturb(…, vel.y * 0.003 * delta * 60)`, every frame. That pushes the water the same way the floater is moving, the surface it follows moves further, it bobs harder, pushes harder: a loop that grows without limit.
- **Its bob is underdamped:** `bob` 40 with `bob_damp` 3. Critical damping is `2 × sqrt(bob)` ≈ 12.6, so it overshoots and rings for a long time even on still water.
- **It follows the surface's height at every instant**, so every small wave shakes it.

### Why the water is jelly-like and busy

- **The defaults are very soft:** `stiffness` 0.006 and `damping` 0.003 (rail overrides them to 0.013 / 0.057 / spread 0.093). Low stiffness gives slow, big, rubbery waves; damping that low lets them ring a long time.
- **Wind chop pumps energy in:** `_chop` adds to the springs' **velocity** every step with a steady travelling sine, which keeps adding energy (and can build up) instead of just showing small waves.
- **Many things push, often:** crossings, wake every frame while moving, skim spray, shots, blasts, particles, drips, floaters. Each push is clamped (`MAX_PUSH`), but there's no overall limit and no overall scale.

### The work (potential edits; try in this order and stop when it feels right)

1. **Break the floater loop (the bug):**
   - Remove the continuous "bobbing hard rings the water" push. A floater only pushes the water once, when something **hits** it (`kick`), not from its own bobbing.
   - **Critically damp its bob** by default: `bob_damp` at least `2 × sqrt(bob)` (or express it as a damping ratio, 1.0 = no overshoot, and derive `bob_damp`).
   - **Follow a smoothed surface:** the average height under its width, eased over a short time (e.g. 0.15 s), not the instant height at one point.
   - **Cap it:** a maximum bob distance from the surface and a maximum vertical speed, so nothing can ever grow past them.
2. **Chop and idle waves are a look, not a force:** add them to the drawn height (like `idle_wave` already is, through `idle_at`), and never into the springs' velocity. Then wind can't build energy up. Keep chop small by default.
3. **Stiffer, better damped springs by default:** move the defaults toward rail's numbers or past them (e.g. `stiffness` 0.02–0.04, `damping` 0.05–0.1, `spread` 0.05–0.1, `passes` 1–2), so waves are smaller, quicker and die out within about a second. Tune in rail; write the final numbers in `NOTES.md`.
4. **One overall `interaction` scale** (0–1) on the `Water` piece, multiplying every push (crossings, wake, skim, shots, blasts, particles, drips, floaters). Default about **0.3** for water.
5. **Fewer, smaller pushes:** the wake every ~0.1 s instead of every frame; smaller `cross_push` and `blast_push` defaults; particles and drips only push for bigger hits (or not at all with a low `interaction`).
6. **Hard limits on the water itself:** clamp each column's height (`max_height`, e.g. 12 px for water) and velocity, so no combination of pushes can make the surface go wild.
7. **A feel resource, two presets:** move the spring and push settings into a small resource (e.g. `WaterFeelDef`: stiffness, damping, spread, passes, interaction, max height, chop, the push amounts) with two files:
   - `content/water/calm.tres`: subtle water (the new default; rail uses it).
   - `content/water/goo.tres`: today's jelly feel, kept for a thick element later.
   A `Water` piece picks one (`feel`); its own fields stay as overrides only if that's simple.
8. **The playtest bugs and asks from `NOTES.md`** (check each; fix if still open):
   - The player **splashes at the surface while far below it**: splashes and pushes only when crossing the surface or within a short distance of it (`skim_height` above, a small band below).
   - **Bombs sink with a bubble trail** after crossing the surface (with `shot_drag` / `sink_speed`) instead of stopping there.
   - **The player trails bubbles** under water (SW3 added bubbles; check they read as a trail).

### Tests

- **The runaway (regression):** a floater kicked once on still water comes back to rest: each bob is smaller than the last, and after a few seconds it's within 1 px of its rest height. With the old loop this test fails (it grows).
- A floater on still water stays put; its bob never exceeds the cap; a floater's own bobbing never calls `disturb`.
- After one poke, the water is calm again (the calm check) within about 1–2 s with `calm.tres`.
- Chop adds to the drawn height only: the springs' heights and velocities stay at 0 with wind on and nothing else pushing.
- `interaction` 0 makes no pushes; 0.5 halves them.
- No column ever passes `max_height`, whatever is pushed.
- Splashes: none from a body well below the surface; one when crossing.

### Done when

In rail the water is calm and subtle: small, quick waves when you cross it or shoot it, nothing wild; the floating ribcages bob gently and settle, never run away; wind just ripples it. Switching rail's water to `goo.tres` gives back the jelly. **Stop for review.**

---

## Not in this (on purpose)

Waterfalls (a later plan, which would land on this water), flowing streams, puddle reflections, metaball fluids and soft bodies, swimming enemies' own behaviour, water in other areas (the `Water` piece works anywhere, but only rail gets it now), a front-layer water strip (needs occlusion first).
