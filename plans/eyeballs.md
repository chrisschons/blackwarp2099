# Plan: eyeballs (creatures, decor and a boss eye)

Order: **EY1 → EY2 → EY3 → EY4 → EY5**. Five milestones. Drafted 2026-11-29 from a chat. Lore background: the Look in the project doc "claude/world bible" (giant eyes from the Warp, in containers, always looking; they never rush).

**Where:** everything is built and workshopped in a new area, **`areas/death_valley.tscn`** (make it in EY1 by duplicating `areas/_template.tscn`, or **New area** in the World tab; id `death_valley`). Every milestone's eyes, watchers and the boss go there.

**Not in this plan:** blinking or eyelids (decided 2026-11-29: no blinking), and decor eyes taking damage (later).

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or the other plans. **Stop for review after each milestone:** one `NOTES.md` entry and one git commit per milestone. Close any area you edit in the editor before changing its `.tscn` on disk.

**What Chris asked for:**
- An eyeball object with a **white**, an **iris** (Chris draws the retinas; the game colours them), a **pupil** that contracts, and a **white highlight dot**.
- The white is white, and it's also **a place for weird patterns or textures**.
- It **always looks towards the player when they're within range**.
- Used for **creatures and for decor**.
- A **boss eye with several blob retinas, each with its own pupil**. Each **damage threshold removes a retina**. On **death** (no retinas left) a **big X** appears (Chris supplies the SVG), and the eye **shakes and dissolves**.

## What's already there (build on it)

- **Enemy** (`game/enemy.gd`): its `EnemyDef` (`defs/enemy_def.gd`) has a `look` (drawn by `EnemyLooks`) or a `rig` scene drawn instead. The rig is fed every step: `rig.target = player.position`, `has_target`, `tell`, `heading`, and `rig.hit()` on a new flash. **The eye hooks in the same way, next to `rig`.**
- **Damage:** every hit goes through `Combat.damage_enemy()` (`game/combat.gd`): `e.hp -= dmg`, `e.flash`, `Events.hit`, then `_kill()` → `e.die()`. `die()` hides the enemy at once (or frees it), so a death animation must be **detached** from the enemy (see Decisions).
- **Thing** (`game/thing.gd`, `ThingDef`): things placed in rooms with a rig that looks at you. Decor eyes don't need a ThingDef (see Decisions).
- **Brains** (`defs/enemy_brain.gd`, `behaviours/enemies/`): `sight`, `think()`. `turret.gd` is the closest model for an eye that stands still and watches. `midboss.gd` + `content/enemies/midboss.tres` is the boss example (`mass` 0, `layer` -1, big `radius`).
- **Dissolve:** `fx/group_effect.gdshader` already has `use_dissolve`, `dissolve_scale`, `dissolve_edge`, `dissolve_color`, `dissolve_progress` (fbm eaten away with a bright rim), run on a `CanvasGroup` by `game/fx.gd`. **Reuse it for the death.**
- **Ink and sparks:** `combat.fx.ink(at, dir, color, n, size)`, `fx.sparks()`, `Fx.INK`.
- **Noise:** `fx/noise.gdshaderinc`, `fx/fx_common.gdshaderinc`. **Halftone:** `fx/halftone.gdshader` (the house print look).
- **Sound:** `Sfx.play(&"id", position)`.
- **Light:** `Area.track_look(material, item)` (pieces darken at night / underground).

## Decisions (proposed 2026-11-29; confirm at the EY1 review)

- **One `Eye` node, three hosts.** `game/eye.gd` (`@tool`, `class_name Eye`, `Node2D`) draws and animates one eyeball from an `EyeDef`. It works on its own (**placed straight into an area as decor**: it finds `Combat.current.player` itself), inside an **Enemy** (`EnemyDef.eye`, fed like the rig), and inside the **boss** (same node, several irises). No ThingDef needed for decor; a Thing can host one later if an eye needs a prompt or triggers.
- **Layers, back to front:** white (with its pattern) → irises → pupils → highlight → (on death) the X. The irises and pupils are **clipped to the white** (`clip_children` on the white), so an iris sliding to the edge disappears round the side instead of hanging off it.
- **Looking:** the iris centre moves toward the player, clamped to `look_reach` × (white radius − iris radius). Near the edge the iris **squashes** along the look direction (foreshortening) by `squash`, so the eye reads as a ball, not a disc with a sticker. It chases its target through a damped spring (`look_speed`), with a small random **twitch** (`saccade`) now and then so it looks alive. Out of range it drifts slowly back to centre, or wanders if `idle_wander` is on.
- **The highlight stays put** (top-left, fixed in the white's space) while the iris moves under it. That's what sells the wet ball.
- **Retina art (Chris's drawings):** **greyscale PNG, square, centred, transparent outside the iris, no pupil drawn** (the game draws the pupil so it can contract). Suggested 256 × 256 for normal eyes, 512 for the boss. Files in `img/eyes/`. The game colours them with a **two-colour ramp**: black → `iris_dark`, white → `iris_light` (so one drawing gives a blue eye, a sick yellow eye, a red one). An optional `iris_ramp: GradientTexture1D` overrides the two colours for 3+ tone irises. Until the drawings exist, a procedural placeholder iris (radial streaks from noise).
- **The pupil** is drawn in the iris shader as a dark disc of radius `pupil` (0–1 of the iris), so contracting is just a uniform. Its size is `pupil_base` × the product of a few pulls, then sprung (`pupil_speed`):
  - **player near:** contracts toward `pupil_focus` as you get closer (it's focusing on you);
  - **hit:** snaps small (`pupil_hit`), then relaxes;
  - **tell** (an eye winding up to attack): dilates wide, then snaps on the attack;
  - **dark:** bigger in dark areas, if the area's light level is easy to read (look at UG1's light zones in `plans/underground.md`; skip if not).
  - Optional slit pupils later (`pupil_shape`: round / slit), not in EY1.
- **The white's patterns** are a mode on the white's shader (EY2), not separate nodes.
- **Death is detached.** On death the enemy hands its `Eye` to an `EyeDeath` node (reparented to the area, like the old Unity `DetachParticles` note in the "evernote dump" doc), which plays X → shake → dissolve and frees itself. `Enemy.die()`, respawn and `once` stay exactly as they are.
- **Boss retinas:** the boss is one big `Eye` with an `irises: Array[EyeIris]` list (each: art, colours, offset from centre, size, its own pupil). Thresholds are **evenly spaced by default** (4 retinas → lose one at 75 %, 50 %, 25 %, the last at 0 = death), with an optional explicit `thresholds` list.

---

## EY1: the eye

**The work:**
- **`EyeDef`** (`defs/eye_def.gd`, Resource):
  - Body: `radius`, `white_color` (default white), `rim` (soft shading at the edge, 0–1), `outline` (ink outline width; 0 off).
  - Iris: `iris_texture` (null: placeholder), `iris_size` (0–1 of the white), `iris_dark`, `iris_light`, `iris_ramp`.
  - Pupil: `pupil_base`, `pupil_focus`, `pupil_hit`, `pupil_tell`, `pupil_speed`, `pupil_color` (default `Fx.INK`).
  - Highlight: `highlight_at` (vec2 in the white's space), `highlight_size`, a second smaller dot (`highlight2_size`; 0 off).
  - Look: `sight` (range), `look_reach`, `look_speed`, `squash`, `saccade` (how often and how far it twitches), `idle_wander`.
- **`fx/eye_white.gdshader`** and **`fx/eye_iris.gdshader`**: the white (circle, rim shading, outline) and the iris (texture through the ramp, squash, pupil disc with a soft inner edge, placeholder iris when no texture). Both take the light (`Area.track_look`) so eyes darken at night.
- **`game/eye.gd`** (`Eye`): builds the layers, runs look and pupil each step, `hit()`, `tell` and `target` like `Rig`, and shows its rest pose in the editor (looking a little left, so you can see the parts).
- **Static rules** (so they're testable): `Eye.look_offset(to_target: Vector2, white_r: float, iris_r: float, reach: float) -> Vector2`, `Eye.squash_of(offset_len: float, max_len: float, squash: float) -> float`, `Eye.pupil_size(def: EyeDef, dist: float, hit_k: float, tell: float) -> float`.
- **`areas/death_valley.tscn`** (new, from the template) and **`content/eyes/basic.tres`**, with a few eyes placed in it: small, medium, ship-sized.

**Tests:** the look offset never puts the iris outside the white; it's zero with the player out of range and no wander; squash is 1 at the centre and `1 − squash` at the edge; the pupil gets smaller as the player gets closer and is smallest just after a hit; with no art the iris still draws.

**Done when:** eyes in Death Valley follow you around smoothly, roll toward the edge as you pass, twitch now and then, the pupil tightens as you come close, the highlight stays put. **Stop for review** (and check the art format above before Chris draws).

---

## EY2: the white's patterns

**The work:** `EyeDef` gains a **pattern** group, applied in `fx/eye_white.gdshader`:
- `pattern_mode`: **none**, **texture** (any image, tinted by `pattern_color`, `pattern_scale`, `pattern_scroll`, `pattern_spin`), **veins** (procedural branching red lines from the rim inward, `veins_amount`), **halftone** (the house dot print over the white, shaded by the rim), **noise** (slow fbm swirl, like marbled paper).
- `pattern_space`: **eye** (the pattern rides the ball and **bends round it**: sampled through a sphere mapping so it slides across the curve as the eye turns), **world** (fixed to the world, so the eye is a window onto it), or **screen** (fixed to the screen, like the tear's inside in `plans/oil-and-tears.md`).
- `pattern_follows_look`: the pattern shifts a little with the iris, so it feels painted on the ball.
- Two or three looks in `content/eyes/` (bloodshot, printed, starfield window) to compare.

**Tests:** with `pattern_mode` none the white is exactly `white_color` (plus rim); world-space patterns give the same colour at the same world point whatever the eye's position.

**Done when:** the white can be plain, veiny, printed, or a window onto something weird, and the eye-space ones read as wrapped round a ball. **Stop for review.**

---

## EY3: eye creatures and decor

**The work:**
- **`EnemyDef.eye: EyeDef`**: when set, `Enemy` makes an `Eye` child (like `rig`) and feeds it each step: `target`, `tell`, `hit()` on a new flash. `EnemyLooks` isn't drawn when it has an eye. Its `radius` comes from the def as usual (keep the eye's `radius` and the enemy's in step, or derive one from the other; pick and say which).
- **`behaviours/enemies/watcher.gd`** (`WatcherBrain`): floats slowly at home, turns to look, and **never rushes** (the Look). Options: `drift` (slow bob), `stare_shoot` (after watching you for `stare` seconds it winds up a `tell` and fires one shot from the pupil), `vanish` (fades out and back in somewhere near home when hit hard; later).
- **Contact:** a watcher is harmless to touch by default (`touch_damage` 0); only the stare shot hurts.
- **Decor:** `Eye` placed straight into an area (no enemy): looks at you, no hits, no health. A `shy` option: it **shrinks the pupil to a pinprick and looks away** if you stay too close for too long (cheap personality). Put a handful in Death Valley.
- **Content:** `content/enemies/watcher.tres` (enemy) and decor eyes, both in Death Valley.
- **Sounds:** a soft wet `eye_look` when it first notices you, `eye_hit`. Add to the sound defs the same way as the others; placeholders are fine.

**Tests:** an enemy with an eye gets an `Eye` child and no rig; the watcher's stare timer resets when you leave its sight.

**Done when:** watchers float in a room, stare, and shoot you if you hang about; decor eyes follow you across an area. **Stop for review.**

---

## EY4: death (the X, the shake, the dissolve)

**The work:**
- **Chris's X SVG** goes in `img/eyes/x.svg` (import it big enough to stay crisp at boss size; note the import scale in `NOTES.md`). Until then a placeholder X drawn with two thick ink lines.
- **`game/eye_death.gd`** (`EyeDeath`, Node2D): given an `Eye`, reparents it to the area (keeping its global position) and plays, over about 1.2 s (all in `EyeDef`'s **Death** group):
  1. **X:** the irises vanish (pupils snap shut first, 0.05 s), the X pops in over the white (scale 1.4 → 1.0, ease out), tinted `x_color` (default `Fx.INK`).
  2. **Shake:** a hard jitter that grows (`death_shake` px, `death_shake_time`), with a small camera shake (`combat.add_shake`).
  3. **Dissolve:** the eye's layers sit in a `CanvasGroup` with `fx/group_effect.gdshader`'s dissolve (`dissolve_progress` 0 → 1 over `dissolve_time`, rim colour `dissolve_color`), plus an ink burst at the end. Then it frees itself.
- **`Enemy.die()`:** if it has an eye, hand it to `EyeDeath` first (a fresh `Eye` is made again on `_spawn()` if it respawns). Drops, `Events.kill`, respawn and `once` are unchanged.
- **Decor eyes** don't take damage (later, not in this plan).

**Tests:** after death the enemy itself behaves exactly as before (hidden or freed, respawns on time); `EyeDeath` frees itself after its total time.

**Done when:** killing a watcher pops a big X on it, it shakes hard and burns away, and it comes back on its respawn as normal. **Stop for review.**

---

## EY5: the boss eye

**The work:**
- **`EyeIris`** (Resource): `texture` (a blob retina; Chris draws these), `iris_dark`/`iris_light`, `at` (offset in the white's space, 0–1), `size`, `pupil_base`, its own small `look_reach` (each one also looks at you, a little out of step: `lag`).
- **`EyeDef.irises: Array[EyeIris]`**: empty = one iris from the main fields (EY1). Several = the boss look; each gets its own iris + pupil layer, all clipped to one white.
- **Thresholds:** `EyeDef.thresholds: PackedFloat32Array` (fractions of hp; empty = evenly spaced from the iris count). Static `Eye.irises_left(hp_frac: float, count: int, thresholds: PackedFloat32Array) -> int`.
- **Losing a retina:** when `Enemy` sees fewer irises left than shown, the `Eye` **pops one off** (`pop_iris()`): the pupil snaps shut, the blob tears out (a short stretch toward the outside), then flies off as a spinning piece with gravity and fades, with an ink burst, a big hit-stop and shake, and `eye_pop` sound. The ones left **shuffle to fill the gap** (spring to new spots, `respread` on) and their pupils go wide for a moment (shock). Order: the def's list order (so Chris decides which goes first).
- **`behaviours/enemies/eye_boss.gd`** (`EyeBossBrain`): stays big and slow (`mass` 0). Each retina left is an attacker: every `every` seconds one retina (in turn) tells and fires from its pupil. **Fewer retinas → faster and angrier** (`every` × `rage` per retina lost). The last retina could do something special (a sweeping stare beam); leave it as a note unless it's quick.
- **Death:** the X and dissolve from EY4, bigger and longer (`death_*` on the boss def), with a big ink burst.
- **Content:** `content/eyes/boss.tres`, `content/enemies/eye_boss.tres` (hp like the midboss's 400, `layer` -1, `relic_chance` 1), placed in Death Valley.

**Tests:** `irises_left` with even spacing (4 irises: 1.0 → 4, 0.74 → 3, 0.49 → 2, 0.24 → 1, 0 → 0); explicit thresholds are honoured; a big single hit that crosses two thresholds pops two retinas, one after the other, not both at once.

**Done when:** a boss eye with several blob retinas watches you, each one shoots, they pop off one by one as you hurt it, it gets angrier, and the last hit gives the X, the shake and the dissolve. **Stop for review.**

---

## Art Chris supplies

| File | What | When |
|---|---|---|
| `img/eyes/iris_*.png` | Greyscale retinas, square, centred, transparent outside, **no pupil**. 256 px (512 for the boss) | Any time; placeholders until then |
| `img/eyes/blob_*.png` | Blob retinas for the boss (odd shapes, same rules) | Before EY5 |
| `img/eyes/x.svg` | The death X | Before EY4 (placeholder until then) |
| `img/eyes/pattern_*.png` | Optional textures for the white | EY2 or later |

## Open questions

- Where do watchers and the boss live in the world after Death Valley? (Fits the Look: a mini-boss in armour, a recurring watcher.)
