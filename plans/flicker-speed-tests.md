# Plan: flicker, speed and failing tests

Status: **planned 2026-12-30, nothing changed yet.** Starts when Chris says go. Order: FS1 → FS4, one commit each, stop for review after each.

**Before you start:** read `AGENTS.md` and this file. `plans/performance.md` holds the older 120 FPS notes; FS3 replaces its "The work" list.

## What was found (measured on Chris's Mac, M1, Godot 4.7.2)

**Stray shots.** Bullets are already pooled: every shot is a row in shared arrays (`game/bullets.gd`), drawn by one MultiMesh. The pool and the engine's physics interpolation clash. When a shot ends, the last shot takes its row, and enemy shots use two or three draw slots each, so the slots after them shift too. The engine then blends each slot from the old shot's place to the new one's, and a dot shows in between.

Real drawn frames, everything but the shots hidden; "stray" = a dot over 45 px from any live shot:

| Case | Interpolation on (now) | Off for the shots |
|---|---|---|
| Basic shots only, 6 s | 17 of 310 frames, 18 dots | 0 of 311 |
| Basic shots + 30 enemy shots, 6 s | 42 of 310 frames, 212 dots | 0 of 310 |

**Flickering enemies.** The same blending, on enemies that jump. A phantom's new place is blended with its old one, so for a frame it is drawn solid somewhere in between. In 12 s with a batch of phantoms: 3 frames with 9 misplaced phantoms (over 60 px off), none with interpolation off.

**Warp wyrm.** It jumps up to 2,184 px in one tick between going in and coming out, while its holes and flames are still drawn. Its holes, body and dashed path are also drawn relative to a head that is being blended, so they can shake by up to about 10 px a frame during a sweep (1,150 px/s at 120 ticks). This comes from the code and the measured jumps; it was not captured on screen.

**Other enemies that jump over 40 px in a tick** (every kind in the enemy test, 14 s each, so rare jumps may be missing): burrower (1,106), reaper (693) and its guardian (724), gemini (214), darter eye (119), swarmer eye (108), bone dragon pieces (79), idol hands (76), conductor (42).

**`Redraw.once` is not the cause:** the strays go away with it still in place.

**Speed: the processor is fine at 60 FPS.** `tools/perf_bench`, 16.7 ms is the limit:

| Fight | A frame at 60 FPS |
|---|---|
| 10 phantoms | 2.0 ms |
| Warp wyrm | 1.7 ms |
| About 70 enemies, 4 blasts a second | 6.0 ms |
| Supers, Surge, quake and bomb | 5.9 ms |
| About 130 enemies and 40 breakables, 30 blasts a second | 14.1 ms |

**Speed: the graphics side is the limit** at the Mac's full 2560 × 1600, uncapped:

| Area | FPS |
|---|---|
| town | 36 |
| rail | 62 |
| planet core | 68 |
| ocean | 90 |
| enemy test | 151 |
| dungeon arena | 174 |

- **town:** three particle emitters cost most of it. About 30-35 ms a frame with them, 7 without. Hiding the seven lamps also brings it to 10, so it is probably big overlapping particles being lit by every lamp.
- **rail:** the `0 play` layer costs about 8.5 of 18 ms. The water and waterfalls in it, which read the screen back, are the likely part (not separated yet).
- The full-screen halftone costs little.

**In real play since the 2026-12-27 fix** (`reports/hitches.log`): about 2 hours in the enemy test, 1,778 frames over 25 ms (about 14 a minute), 131 over 50 ms. In four out of five the physics was cheap. 547 had a smoke puff in them, which makes it the first thing to check; a third had nothing noted.

**The Mac's screen is 60 Hz**, so 120 FPS can't show on it.

## FS1: shots and flicker

- Turn engine interpolation off for the shots' MultiMesh. Place each shot between its own last two ticks in `_fill_multimesh`, so fast shots stay smooth and no slot can blend with another's.
- One function on `Enemy` for jumping (moves it and resets its interpolation), used by the phantom, warp wyrm, burrower, reapers, gemini and on respawn. Check the eyes, idol, bone dragon and conductor, whose jumps may be plain speed.
- Enemies that draw things fixed in the world (the wyrm's holes, path and body): no blending on the node, so nothing shakes against the terrain.
- Tests: a removed shot never moves another's drawn place; an enemy that jumps isn't drawn in between. Repeat the captures above: 0 strays wanted.

**Play:** enemy test, phantoms and the warp wyrm, holding Fast.

## FS2: failing tests

The full run is 883 tests, 8 failing.

| Test | Why | Fix |
|---|---|---|
| `test_world`: area loads | **Real bug.** `particle_land.tscn` has the id `untitled-area-1`, so anything saved for it goes under the wrong name | Set the id to `particle-land` |
| `test_world`: way back | `planet-core` and `planet-core-2` lead to skyway, but skyway only leads to `planet-core-arena` | Chris decides (below) |
| `test_light`: town night | The inn's rest spot (`Rest_inn`) left `town.tscn` on 2026-11-26 | Chris decides (below) |
| `test_demo_bench`: Spread kills the row | One 30 hp dummy takes 8.5 s, the test allows 4 | Give the test longer; note Spread for the balance pass |
| `test_waves`: starter wave | The wave is now endless and starts after 5 s; the test has the old settings | Update the test |
| `test_terrain_piece`: float rock | Its collision shape now sits under `Base` | Update the test |
| `test_effect_timeline`: lengths | `smoke-rain.tres` in `content/effects` is a rain response, not an effect | Skip other types; check the Workshop's list does too |
| `test_afterimage`: warm-up | 0.004 against 0.004, rounding | Allow for rounding |

Then the whole suite passes, and any new failure is news.

## FS3: speed

- **Goal: a steady 60 FPS at full resolution everywhere,** with at least 25% to spare (12.5 ms a frame or less).
- town: fewer, smaller or unlit particles, keeping the look. Then rail's water and waterfalls, then planet core.
- Slow frames in fights: start with the smoke puff, and make the log say more where nothing was noted.
- Add the area speed test to `tools/perf_bench`, so it can be run again. Numbers before and after go in `NOTES.md`.

**Play:** town and rail in fullscreen, then a full arena.

## FS4: 120 FPS (only if wanted)

Needs a 120 Hz screen. The heaviest fight would have to drop from about 10.8 ms to under 8.3, and rail would have to double. Leave the cap at 60 until then.

## For Chris

1. Does a 120 Hz screen matter to you now? Recommended: no, aim for a steady 60 first and skip FS4.
2. Was the town inn's rest spot removed on purpose? Recommended: put it back.
3. Should skyway lead to planet core again, or only to the arena? Recommended: only the arena, with the test allowing those one-way exits.
