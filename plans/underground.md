# Plan: the underground (depth-driven light and looks)

Order: **later**, not scheduled. Split out of `plans/complete/light.md` (it was L5 there) on 2026-11-26, so it can grow past lighting. The light plan's L0–L4 are done; this builds on them (the light step, day cycle overlays, `LampLight`). The ideas behind it are in the project doc "claude/effects brainstorm", section 5.

## Decisions so far

- **For the underworld only,** not the overworld (decided in the light plan, 2026-11-23 / 24).

## UG1: depth instead of time

- **`Area.time = depth`:** looks set at heights, the current look blended by the player's (or camera's) height, easing toward its target. (Today's `TimeMode` is live / held / fixed; this adds a fourth.)

## UG2: light in the dark

- **The player's own light,** strongest in the dark.
- **Light zones:** a shape with a falloff, for crystal caverns (cool, rims and glints) and lava lakes (warm, light from below, red lines, heat haze, embers).

## UG3 (to plan): lava falls and lava pools

Added 2026-11-26. Builds on `plans/waterfall.md` (its "Accounting for lava" section lists what that pass keeps open for this).

- **Lava falls:** a `Waterfall` with a lava `FallDef`: slow and thick, orange and yellow flat tones with dark crust patches drifting down, **self-lit** (skips the light), **heat haze** (refract) above and behind it, embers, smoke and glowing splashes at the bottom instead of foam and mist.
- **Lava pools:** a `Water` piece with a thick feel (like `goo.tres`: slow, heavy, little interaction), lava colours, the water shader's cel option, glowing, with heat haze above. Slow bubbles that swell and pop (with a little smoke).
- **Light:** both light their surroundings from below (UG2's light zones or a `LampLight` at the base): warm rims on the undersides of rocks and characters, red lines near the lava (colour-hold).
- **Hazard:** lava hurts (damage on entering the fall or the pool), through the hook the waterfall pass leaves.
- **Sound:** a low rumble and bubbling, by distance.

## Open: other elements

The underground may need more than light. Add them here as they come up, then break the plan into milestones before work starts.

## Not in this (on purpose)

Generated normal maps (only if the line-key rims aren't enough).
