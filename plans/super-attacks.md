# Super attacks: replacing Surge

One press fires one big attack, made from **every summon you carry** (summons = the specials). Swap a summon and the super changes, so there is a reason to take on one more dungeon. Primaries and heavies don't affect it. Dungeons, boss drops and the replace screen have their own plan (chained dungeon runs).

## Rules

Three weapons and three summons. A copy of one you hold stacks in its slot; a 4th replaces one, and its whole stack goes. Rules count **copies, not slots** (`SuperRecipe.of`):

1. **Base:** the type with the most copies. On a tie, the one picked up first.
2. **Size:** copies of that type. 1 → size 1, 2 or 3 → size 2, 4 or more → size 3.
3. **Layers:** every other type held.
4. **Power:** the summon level, which is all copies added up. +10% damage for each level above 1.

| You hold | Super | Level |
|---|---|---|
| 1 bomb | Bombing run, size 1 | 1 |
| 2 bombs, 1 drill | Carpet bombing, size 2; each bomb drills in, then blows | 3 |
| 2 drills, 1 bomb | Two giant drills, leaving explosions behind them | 3 |
| 2 Bombs, 2 Ink bombs, 1 drill | One enormous bomb, size 3, that drills in first (SA4; size 2 until then) | 5 |

The bomb super drops the bombs you hold, taking turns; a bigger stack gets more turns.

| Type | As the base | As a layer |
|---|---|---|
| Bomb (11) | Bombs rain across the screen | Hits explode |
| Drill (2) | A giant drill crosses the screen | Hits dig in and grind first |
| Missile (2) | A swarm fills the screen | Shots home in |
| Tentacle | Tentacles erupt from the nearest ground | Hits grab and hold |
| Shard | Rings of shards dart outward | Hits split into shards |
| Quake | Blasts run along the ground both ways | Hits send a run of blasts along the ground |

**Charge:** the summon level is also how far you can charge, up to 7. Reaching your limit counts as a full charge, and still takes about a second. `Tune.charge_extra` raises every limit if the start feels flat; `Tune.charge_from_copies` off goes back to 7 for everyone.

**The meter** fills as Surge's did, but not from the super's own hits and kills. The pink star fills it instead of firing. It can't fire in a peaceful room.

## Milestones

Each ends with Chris playing it.

- **SA1, is mixing fun?** Bombs and drills, sizes 1 and 2, both layers, the shared charge level. `Tune.super_attacks` off brings Surge back. *Built, to review.* Done when 2 bombs + 1 drill and 2 drills + 1 bomb feel like different attacks, and you can tell what each summon added.
- **SA2, the hunt.** Boss choices, the label with the super you'd have, the replace screen, saving on quit. Built with the dungeon runs. Done when you can chain dungeons until you get a super you picked in advance, and the wait feels worth it.
- **SA3, Surge out.** Remove the 6 second window, the ×3 fire rate, the Surge numbers of Spread, Gatling and Chainsaw, relics setting off relics, the Surge end sound and music loop. Keep the meter, the key and a short ink flip (`Occlusion` reads `Surge._look`). The Workshop and playground buttons become "Fire super". Done when nothing says Surge.
- **SA4, the other four types,** one at a time, then size 3 for all six (`SuperRecipe.BUILT`, `SIZE_BUILT`). Until then those types make no super themselves but count toward the level; with no bomb or drill held, R still does Surge.

Later, if it earns it: secret supers for exact sets, a list of supers found, the sideways waterfall as a super.

## Open

1. Quitting: save the loadout? (recommended: yes)
2. Do Flare and Black hole stay summons? (recommended: yes)
3. Do primaries stay out of it? (recommended: yes, for the first version)

## Risks

- **Clutter.** If two layers on a full-screen attack are unreadable, drop to one layer first. Ink clouds and black holes already come from only every 5th bomb of that sort, as one from each buried the screen.
- **Frame rate.** Not measured yet: no GPU where SA1 was built. Record it on the Mac with a size 2 super in a full wave.
