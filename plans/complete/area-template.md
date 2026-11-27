# Plan: the area template and five test areas

Order: `plans/complete/reset.md` → `plans/complete/atmosphere.md` → **area template**. Needs both done. Decided 2026-11-22.

**Before you start:** read `AGENTS.md` (coding rules) and this file. You don't need `PLAN.md` or the other plans for this task. Stop at each **Stop for Chris**, write one `NOTES.md` entry and make one git commit per step.


**Why:** a fresh start with one template on the new system and five small areas, **each testing one core thing**. Decided by Chris 2026-11-22.

## T1. The area template (half a day)

- `areas/_template.tscn`: an `Area` with starter layers on the A naming: `-1000 backdrop`, `-600`, `-300`, `-100`, `0 play`, `200`, `600`, a default atmosphere, one entrance, and the play kit as now.
- **`lock_camera: bool`** on `Area` (default off): on, the camera stays fixed on the area's centre at its zoom and doesn't follow; the area is one screen (`size` = the view). This is what makes a **room**. Document in the template (a comment on the root) how to make a room: turn on `lock_camera`, delete the layers you don't need (a room usually keeps `-300`, `0 play`, `200`).
- New areas are made by duplicating the template (say so in `AGENTS.md`); add a "New area" button to the World editor if it's quick.

## T2. The five test areas (one day). Stop for Chris after each, or all at once if he prefers.

All in `areas/`, all from the template, placeholder shapes only (Chris's art comes after). Linked on the World map so you can travel between them.
- **`rail`:** long horizontal travel along the rail. Tests parallax over distance and all the layers at once. Several screens wide, low height.
- **`upper_atmosphere`:** open sky, few or no solids, strong background colour. Tests flying in open space and the atmosphere at its strongest.
- **`wave`:** a combat arena. Tests the kit in a fight; uses milestone W's spawner once it exists (until then, the playground's enemy placing).
- **`town`:** NPCs and talking, with a dense foreground. Tests NPCs, talking and foreground layers over the play layer.
- **`room`:** an interior made from the template with `lock_camera` on, entered from `town` and left back to it. Tests a single-screen room and entering and leaving.
- **Done when:** you can start in `rail`, travel to each area, enter and leave the room, and save and load in any of them.

