# Shootervania: coordinator handoff

Written 2026-12-23 from the state of the local checkout. For the coordinator of the new **Shootervania** project, and any thread it starts. This is a snapshot: once the project is running, `docs/STATUS.md` (step 5 below) replaces it.

## Goal

Carry on the Godot 4.7 build of The Black Warp, a 2D side-view shooter with connected areas, as a project called Shootervania. One coordinator plans, briefs and reviews; threads build one milestone each; Chris plays every milestone and decides.

## Before any thread starts

**Work from `main`.** It is GitHub's default branch and has everything from the Mac as of 2026-12-23. `master` is an old build from 2026-11-21; don't use it.

| | State |
|---|---|
| Repo | `github.com/chrisschons/blackwarp2099` (public) |
| Current branch | `main` (`world-editor-tools`, checked out on the Mac, was level with it on 2026-12-23) |
| On the Mac | `~/Dev/godot-game-project` |
| Left out of git on purpose | `tools/_chk.gd`, `tools/playground/testing1.tscn` and `tools/playground/color_rect.gd` (scratch, only on the Mac) |

Do these in order.

1. ~~Commit and push the open work.~~ Done 2026-12-23.
2. **Run the full test suite** (command in `AGENTS.md`) and record the result as the baseline. Only the ink line, tentacle, rain and world editor suites were run before the push.
3. ~~Bring `main` up to date and make it GitHub's default branch.~~ Done 2026-12-23.
4. **Fix what's stale in the docs:**
   - `../theblackwarp` no longer exists. The old PixiJS build is now at `../zzztheblackwarp`. `AGENTS.md`, `PLAN.md`, `tools/json_import.gd` and `tools/effect_import.gd` still use the old path. It exists only on the Mac, so cloud threads can't read it.
   - `PLAN.md` lists L (legendary weapons) and MW (music weapon sounds) as open. `NOTES.md` records L1–L6, MW1 and MW2 as built.
   - `AGENTS.md` calls this a "time-boxed Godot test". The gate table in `PLAN.md` was never filled in, though work has gone far past it.
5. **Add the coordinator's files:** `docs/STATUS.md` (where things stand, what's in flight, what waits for Chris) and `docs/BACKLOG.md` (ordered tasks, with dependencies). Keep `plans/` for specs.

## How the project runs

**Coordinator**
- Starts each session with `docs/STATUS.md` and `docs/BACKLOG.md`, then only the plan it needs.
- Turns Chris's ideas into a plan in `plans/`, split into milestones that can each be played.
- Briefs threads, reviews their work against the plan, and keeps the review queue short.
- Is the only writer of `PLAN.md`, `NOTES.md`, `docs/STATUS.md` and `docs/BACKLOG.md`. Every task used to append to `NOTES.md`, which would conflict between parallel threads.
- Doesn't settle questions of feel or look, and doesn't merge a milestone Chris hasn't played unless Chris says so.

**Threads**
- One milestone, one branch (`task/<plan>-<milestone>`), one PR.
- Read `AGENTS.md` and the one plan named in the brief. Leave the `NOTES.md` entry (what changed, what to try, what's next) in the PR text.
- Run the tests that cover the change, and say what could only be judged by eye.

**Chris** plays each milestone on the Mac, answers design questions and draws the art.

**Running in parallel**
- Never give two threads the same `.tscn`. Scene files merge badly.
- Treat these as shared, one thread at a time: `content/world.tres`, `project.godot`, `areas/area.gd`, `game/play.tscn`, `game/fx.gd`, `game/solids.gd`, `areas/_template.tscn`.
- Good to run side by side: a new piece with its own bench scene, a weapon, an enemy, a sound pass.
- Start with two threads at most. Chris's play time is the limit, not build time.

**Local or cloud**
- Cloud suits rules, tests, defs, tools and docs. It needs Godot 4.7 installed, and a fresh clone needs one `--headless --import` run because `.godot/` is ignored.
- Use the Mac for anything judged by eye or by frame rate, and for music: the WAV sources are ignored by git.

### Thread brief

```
Milestone:     <plan file and milestone id>
Goal:          <what Chris will be able to play or see>
Read:          AGENTS.md, <plan>, <files>
May change:    <exact files or folders>
Leave alone:   <neighbours, and files other threads hold>
Done when:     <checks from the plan, and which tests>
Chris tries:   <scene to open, keys to press>
```

## Where the game stands

- **Built:** flight and combat, weapons and specials, heavies, five legendaries, relics, statuses, enemies, rigs, saving, travel between areas, the World and Workshop editor tabs, sound and music.
- **World and looks:** light and time of day, weather, water and waterfalls, oil, tears, terrain and occlusion, sky, planet core, eyeball creatures and a boss eye.
- `PLAN.md`'s first table has the status of each plan. `NOTES.md` is over 3,000 lines, so search it by heading.

## Backlog to start from

This order is a suggestion. Chris sets the real one.

1. **Setup:** the five steps above.
2. **Chris's review queue**, before more is built: planet core PC6–PC9, `planet-core-2` against the original and the arena, eyeballs EY1–EY5, the tentacle demo, the salt, line and effect studies. Each ends in keep, change or drop.
3. **Performance** (`plans/performance.md`): a steady 120 FPS. Max FPS is capped at 60 in `project.godot` until then.
4. **Painted clouds** (`plans/cloud-art.md`): CA2–CA4. More clouds need Chris's drawings.
5. **Rain tuning** (`plans/rain.md`): RN5, then clouds and lightning.
6. **Lava falls and pools** (`plans/underground.md`): UG3, still to be planned.
7. **Wave room W2–W4 and MW3** (`PLAN.md`): no `NOTES.md` entries found under those names. Check the code before starting.
8. **Known bug:** `show_hud` off does nothing in areas that use `game/play.tscn`, because `ui/hud.gd` expects the Area to be Combat's direct parent.
9. **Ideas not planned yet** (`WIPnotes.md`): more biomes, peaceful, hazardous and combat spaces, drifting NPCs, faction music, confirm in menus on a gamepad.
10. **Beast upgrade: shield bounce** (Chris, 2026-12-29; not planned, don't build yet). Enemy bullets bounce off your shield. **Open, Chris to decide:** how reflected bullets get buffed, by regular relics (burn) or by relics just for the Beast? *Claude's suggestion, not agreed:* regular relics such as burn carry over to reflected bullets, so existing builds just work; Beast relics change the bounce itself (splitting, homing, bouncing back harder).

## Decisions that stand

- Godot 4.7, 2D only, Compatibility renderer, so a web build stays possible.
- Typed GDScript. Scenes and resources stay as text.
- An "area" is a level and a "room" is a small interior. New areas are copies of `areas/_template.tscn`.
- Test the maths with gdUnit4; Chris judges the pictures.
- One milestone at a time, one commit each, then stop for Chris.

## Gotchas

- Close a scene in the Godot editor before changing its `.tscn` on disk. The editor has saved an old copy over a newer file before.
- Agents slip into Godot 3 APIs. `AGENTS.md` lists the usual ones; check for them in review.
- Do visual tests in `areas/rail.tscn`, which has scenery on every layer.
- `Exit` names, area ids and `content/world.tres` depend on each other. Use the World tab to rename or connect areas.

## Questions for Chris

1. Does Shootervania keep this repo and its history (recommended), or start a new one? Everything above assumes it stays.
2. Shootervania is the name of the Claude project. Should the game take it too? `project.godot` still says "Godot Game Project".
3. Is the move to Godot settled? If so, close the gate in `PLAN.md` and tag the old build `pixi-final`.
4. May the coordinator merge code-only work (tests, tools, docs) without a play check?

## Read first

1. `AGENTS.md`
2. `PLAN.md`, the first table only
3. The last 100 lines of `NOTES.md`
4. `WIPnotes.md`
5. `godot-transition.md`, sections 3 and 4 (architecture and terms)

## Opening message for the coordinator

> You are the coordinator for Shootervania. Read `HANDOFF.md`, then the files under "Read first". Don't start any threads yet. Check each step of "Before any thread starts" against the repo, tell me which are still open, and ask me the questions for Chris. Then draft `docs/STATUS.md` and `docs/BACKLOG.md` for me to approve.
