# Notes

## Milestone 0: setup (2026-11-19)

**What changed**

- `git init`; existing `.gitignore` kept.
- Cursor: installed `geequlim.godot-tools` (v2.7.1).
- Godot Editor Settings → Text Editor → External (set by hand in the editor): Use External Editor on, exec path `/Applications/Cursor.app/Contents/MacOS/Cursor`, flags `{project} --goto {file}:{line}:{col}`.
- Project settings: renderer switched to **Compatibility** (was Forward+); base size 1280×720; stretch `canvas_items` unchanged; input map added (move, `boost`, `flip`, `primary`, `special`, `pause`); main scene set to `scenes/test_room.tscn`.
- Empty `scenes/test_room.tscn` (a single `Node2D`) and the target folders from PLAN.md.
- `AGENTS.md` with the coding rules.

**Renderer change:** nothing to compare yet (the room is empty). Re-check when the halftone shader lands in milestone 5.

**What to try**

1. Godot: Project → Reload Current Project, then open `test_room.tscn` and press F6.
2. In Cursor, open this folder with Godot still running (the language server is on port 6005). Add a typo to any `.gd` file, run it, and click the error in Godot's debugger: it should open Cursor at that line.

**Next:** milestone 1, flight and camera.

## Milestone 1: flight and camera (2026-11-19)

**What changed**

- `game/tune.gd`, autoloaded as `Tune`: every number from `tuning.js` with the same defaults, in snake_case and grouped (`flip_cooldown`, `look_ahead`, `follow_x`, `primaries_max`, `charge_time`…). Edit them live while the game runs: Scene dock → **Remote** → `Tune`.
- `game/player.gd` (`CharacterBody2D`, floating motion): speed 380, boost ×1.5, accel 0 = instant. Facing follows the mouse once you click a mouse button; J/K/F switch back to keys, where F flips with a 0.33 s cooldown and a 0.25 s queue. Same as the JS, including that a second F within ~0.08 s of a flip is lost (the queue runs out before the cooldown does). The boost flame from the beast rig shows while Shift is held.
- `game/camera.gd`: chases a guide point (player + 80 × facing), easing 0.03 per 60 fps frame converted to time (the same `ease()` as `camera.js`), zoom = view height 540 → zoom 1.33 at 720 high. Guide and view stay inside the room. Lerped by hand, not `position_smoothing`, so the numbers mean the same as in JS.
- `game/room.gd` (`Room`): room `size` (2400×1400) and `view` (540). The player and camera clamp to it.
- `scenes/test_room.tscn`: seven solid shapes, a `Parallax2D` layer of hills (scroll 0.6) and the rider sprite at the JS rig's scale (0.18 of the full-size art) and pivot.
- Physics runs at **120 Hz with physics interpolation on**, to match the JS fixed 120 Hz step.

**Not ported:** gamepad, dash, `slow`/`speedUp`, zoom zones. The `parallax` tune isn't wired up (the Parallax2D uses a fixed 0.6).

**What to try**

1. F6 in `test_room.tscn` next to the PixiJS build. Fly, boost, flip with F, then click and move the mouse around the rider.
2. If it feels off, tune live in Remote → `Tune` and tell me which numbers moved.

**Next:** milestone 2, definitions as Resources.

## Milestone 2: definitions as Resources (2026-11-19)

**What changed**

- `defs/projectile_def.gd` (`ProjectileDef`): one class for bullets, bombs and bomblets. Groups: Look (`look` points or a circle, `color`), Flight (`speed`, `jitter`, `lift`, `gravity`, `life`, `life_random`), Hit (`damage`, `radius`, `knock`, `pierce`, `inflicts`), Fuse (`fuse`, `bounces`), Blast (`blast_radius`, `blast_damage`). Every number at 0 means off, so a bullet simply leaves the bomb groups at 0.
- `defs/weapon_def.gd` (`WeaponDef`): `name`, `desc`, `color`, `slot`, `cooldown`, `proc`; Fire (`on_fire: Array[ProjectileDef]`, `from`, `inherit`). Charge and Volley groups show only when `slot` is Special.
- `defs/full_charge_def.gd` (`FullChargeDef`): what a full-charge release changes. For now: split each projectile into `split_count` × `split_into`, flying out at `split_speed` over `split_arc`. This is the data version of "a full charge splits each bomb", for milestone 4.
- `defs/enemy_def.gd` (`EnemyDef`): Body (`hp`, `radius`, `mass`, `touch_damage`, `respawn`) and `brain` (Still, Hover, Swarm). Only the chosen brain's settings show (Hover: `hover_size`, `hover_rate`, `hover_pull`; Swarm: `speed`, `sight`, `seek_push`, `jitter`, `apart`, `apart_push`, `speed_max`).
- `tools/import_json.gd` (EditorScript; open it, File → Run) calls `tools/json_import.gd`, which wrote `content/weapons/{crystals,bomb}.tres`, `content/projectiles/{crystals,bomb,bomb_cluster}.tres` and `content/enemies/{dummy,drifter,swarmer}.tres`. Projectiles are their own files, linked from the weapons.

**Import choices**

- Crystals: `fire.every` 0.085 → `cooldown`.
- Bomb: `fire.tap`/`per`/`max`/`cooldown` → `charge_tap` 0.15, `charge_every` 0.2, `charges_max` 7, `cooldown` 0.55. `fire.rate` (0.4) is dropped: the JSON note says only `cooldown` counts. `bomb.charge.every` → `volley_every` 0.07; `throw.farther`/`higher` → `volley_farther`/`volley_higher`.
- `bounces` 2 comes from the JS tune default (`bombBounce`), not the JSON. `Tune.bomb_bounce` now duplicates it; decide in milestone 4 which one wins.
- The cluster bomblet: its blast is the bomb's × the cluster's `size` 0.5 (radius 55, damage 4). It keeps the bomb's gravity.
- Hover `rate` is radians per second (`sin(t * rate)`), so `hover_rate` is too.
- Swarmer's `goHome` step is left out of the data; it will be part of the Swarm brain's code.

**What to try**

1. Open `content/weapons/crystals.tres` and `bomb.tres` in the inspector. Switch `slot` and watch Charge/Volley come and go. Open the three enemies and switch `brain`.
2. Tell me any names or groups that read badly. That's the point of this milestone.

**Next:** milestone 3, bullets, Crystals, three enemies, hit feel.

## Milestone 3: bullets, Crystals, three enemies, hit feel (2026-11-19)

**What changed**

- `game/bullets.gd` (`Bullets`): every projectile in one node, as packed arrays. Walls use a 4 px grid of solid cells baked from the room's shapes (`Solids.bake`), so a wall test is one lookup. Enemies go into a 64 px spatial hash each step, so a bullet only checks enemies near it. Plain shots draw through one `MultiMeshInstance2D` as the JS stretched dot. Shots with a `look` polygon draw in `_draw`.
- `game/primary_slot.gd` (`PrimarySlot`, under the Player): holds `weapons: Array[WeaponDef]` (Crystals for now) and fires the first `Tune.primaries_max` of them together while `primary` is held, each on its own cooldown. Fires from `from`, keeps `inherit` of the player's velocity (Crystals: 14 ahead, 0.3, like the JS `gun()`), muzzle sparks.
- `game/enemy.gd` (`Enemy`, `@tool` so it draws in the editor): Still (dummy), Hover (drifter's figure-eight) and Swarm (seek when within `sight`, else go home; jitter; keep `apart`; cap at `speed × speed_max`; touch damage and bounce off). Respawns at its placed position after `respawn`. Drawn like the JS looks: egg with rings, diamond, dot with buzzing wings; health bar once hurt.
- `game/combat.gd` (`Combat`, first in the room so it ticks first): `damage_enemy` (white flash 0.07 s, knockback `knock / mass`, or a wobble for mass 0, ink spray), kills (two ink bursts, shake 5), `hurt_player` (knocked 26, shake 9, a second of blinking invulnerability), hitstop. Shake and hitstop use the `Tune.shake` / `Tune.hitstop` multipliers.
- `game/fx.gd` (`Fx`): ink spray and sparks from `ink.json` / `sparks.json`. Keeps running during hitstop.
- Hitstop freezes the player, enemies and bullets (the JS also freezes the player); the camera and effects keep going.
- `ProjectileDef` gained `shake` and `hitstop` (Hit group), both 0. The JS Crystals have neither, so nothing hitstops yet. Try `hitstop` 0.03 on `content/projectiles/crystals.tres` to feel it.
- Debug readout top-left: FPS, bullets, enemies, bullet step and draw time. **F2** fires 2,000 bullets.
- `test_room.tscn`: 2 dummies, 2 drifters, a pack of 8 swarmers up by the stalactite.

**Stress test:** 2,000 bullets at **95–117 fps** on a 120 Hz display (bullet step about 2.5 ms per 120 Hz tick). My first version (one `draw_circle` per bullet, every polygon tested per bullet) ran 8 ms step + 8 ms draw and fell to single-digit fps, because physics then runs several steps per frame to catch up. The grid, the hash and the MultiMesh fixed that.

**Not ported:** player health and death (hits only knock and blink), status effects, `proc`/relics, the grab and throw, enemy rigs. Swarmers use the player's position directly; the JS also has a "confused" state.

**What to try**

1. In Godot, reload the scene from disk (see below), then F6. Shoot the dummies (they wobble), the drifters (they get knocked off their path), then fly up right into the swarm.
2. Press F2 and watch the readout.
3. Change `content/projectiles/crystals.tres` (speed, jitter, knock), save, F6 again.

**Heads-up:** the Godot editor saved its open copy of `test_room.tscn` over mine once while I worked. If the scene looks like milestone 1 (no enemies), close its tab without saving and reopen it.

**Next:** milestone 4, the special slot and the Bomb.

## Milestone 4: special slot and the Bomb (2026-11-19)

**What changed**

- `game/special_slot.gd` (`SpecialSlot`, under the Player, holds `weapons: Array[WeaponDef]`, the Bomb for now). It owns one charge, 0 to 1. Hold `special`: after `Tune.charge_tap` (0.15 s) it fills over `Tune.charge_time` (1 s). Let go: every special off cooldown fires `round(charge × charges_max)` charges (at least 1) as a volley `volley_every` (0.07 s) apart, then waits its `cooldown` (0.55 s). At full charge each projectile carries the weapon's `full_charge`. Charging slows you to `Tune.charge_slow` (0.5). The orb ring round the player shows the charge (7 at full), or one orb per ready special. The readout has a charge bar too.
- Throws are lobs like the JS: `speed × (1 + spread × volley_farther)` forward, `lift + spread × volley_higher` up, plus `inherit` of your velocity; spread runs -0.5 → 0.5 across a volley.
- `Bullets`: shots with `bounces` bounce off walls (one axis at a time, like the JS: ×-0.5 sideways, ×-0.45 up and down and ×0.8 sideways); a shot with a blast blows when its life ends, when it touches an enemy, or at the first wall contact after its bounces run out. If it carries a `FullChargeDef`, it splits as it blows into `split_count` × `split_into`, fanned upward over `split_arc`. Bombs draw with a blinking core.
- `Combat.explode`: damage and knock (300) fall off to half at the edge; ring, ink, shake `radius / 16`. `Fx.ring` is the JS blast ring.

**This works differently from the plan's wording, as in the JS.** The JS doesn't add "a charge every 0.2 s": the slot's charge fills in 1 s and the bomb count is `round(charge × 7)`, so one more bomb every ~0.14 s. `fire.per` (0.2), `fire.tap` and `fire.rate` aren't read by the JS, so I took them out of the defs.

**Definition changes**

- `WeaponDef`: removed `charge_tap` and `charge_every` (the slot owns the charge). `charges_max` now comes from `bomb.charge.max`.
- `ProjectileDef`: removed `fuse` (it was the same as `life`: the Bomb's life is 2.2 s, and it blows when life ends). `bounces` moved into Flight. Bomblets bounce twice too, like the JS.
- `Tune`: removed `bomb_bounce` (the defs' `bounces` wins); added `charge_tap` and `charge_slow`.

**How "full charge splits" felt as data:** good. There's no `if bomb` anywhere: the special slot hands the weapon's `full_charge` to each projectile, and `Bullets` splits anything carrying one when it blows. It's one small `FullChargeDef` resource in the inspector. The JS needed a bomb-type JSON file plus `detonate()` code reading it. One thing is hard-coded: `SpecialSlot` assumes every special is lobbed (the volley's farther/higher spread). A second special that fires straight would need a "pattern" on `WeaponDef`; that's the next design question if Godot wins.

**Checked:** a tap throws 1 bomb; a 0.5 s hold → charge 0.35 → 2 bombs; a full charge → 7 bombs, then 5 bomblets each (25 shots at the peak). A bomb on the dummy takes it from 30 to 22.8 (8 × the falloff); shake 6.9 (= 110 / 16). Charging halves your speed (190).

**What to try**

1. F6. Tap K, hold K about half a second, hold K for more than 1 s and let go next to the dummies and the swarm.
2. Try `Tune.charge_time`, the Bomb's `charges_max` / `volley_*`, and `full_charge.split_*` in `content/weapons/bomb.tres`.

**Next:** milestone 5, halftone and one programmatic effect.

## Milestone 5: halftone and one programmatic effect (2026-11-19)

**What changed**

- `fx/halftone.gdshader`: the JS `halftone` filter, same maths (45° dot grid, dot size from darkness `(1 - luma) × 0.6`, edge ±0.06, strength 0.55, size 7). A `canvas_item` shader reading `hint_screen_texture`, on a full-screen `ColorRect` in the `Halftone` CanvasLayer (layer 1). The HUD moved to layer 2, so it stays sharp. Uniforms: `size`, `strength`, `angle`.
- **One difference:** `size` is measured in pixels of a 720-high view, not the canvas's own pixels, so the dots look the same at any window size and on a Retina screen. Set `size` higher if they read smaller than in PixiJS.
- **The extra effect: a gradient backdrop with a halftone gradient** (`fx/halftone_gradient.gdshader`, on the room's `Backdrop`). A vertical colour gradient, with dots in world space (they scroll with the room) growing from `dot_min` at `from` to `dot_max` at `to`. Uniforms: `top_color`, `bottom_color`, `dot_color`, `size`, `angle`, `dot_min`, `dot_max`, `from`, `to`.
- **F3** turns the halftone layer on and off, for comparing.

**Renderer (from milestone 0):** both shaders work in Compatibility; `hint_screen_texture` is fine there. 120 fps with halftone on and off.

**Time for the extra effect:** well under the two-hour budget: one short shader file and a material on an existing node, with every setting live in the inspector. The world-space dots needed a varying from `vertex()` (`MODEL_MATRIX × VERTEX`); that was the only Godot-specific thing to know.

**To look at:** the backdrop dots and the halftone grid are both at 45°, so they can interfere into a cross-hatch. Try the backdrop's `angle` at 0 or 15, or a bigger `size`. The colours are placeholders.

**What to try**

1. F6, then F3 to compare on and off. Select `Halftone/Dots` and change `size` and `strength` on its material while the game runs (with the Remote tree, or in the editor, then F6).
2. Select `Backdrop` and play with the gradient's uniforms in the editor: it updates live in the 2D view.

**Next:** milestone 6, the weapon playground.

## Milestone 6: weapon playground (2026-11-19)

**What changed**

- `scenes/playground.tscn` + `tools/playground.gd` (`Playground`, a `Room`): a grid (`tools/grid.gd`, drawn, visible in the editor), the player pinned in the middle (`Player.fixed`; F still flips), auto-firing. The exported `weapon: WeaponDef` is the one it starts with; drop any weapon `.tres` there.
- **Overlay** (top-left): the weapon's name and file; a Weapon dropdown listing every `.tres` in `content/weapons/`; Auto-fire; Release (Tap / Half / Full charge, shown for specials); Trajectory; Click places (every `.tres` in `content/enemies/`) and Clear enemies; a status line. Clicking anywhere off the overlay places the chosen enemy there.
- **Live edits:** twice a second it checks the modified time of the weapon's file **and every projectile file it links to** (Crystals' speed lives in `content/projectiles/crystals.tres`, not the weapon file). When one changes, it reloads the weapon with `CACHE_MODE_REPLACE_DEEP` and puts it back in its slot, without stopping. The status line says what reloaded and when.
- **Trajectory preview (the stretch goal):** `tools/trajectory.gd` draws each projectile's path, with gravity (faint), plus the jitter cone for straight shots; for specials, the middle throw of a volley. It ignores walls and bounces.
- Small hooks in the game code: `Player.fixed`, `PrimarySlot.auto_fire`, `SpecialSlot.auto_charge`.

**Checked:** placed enemies by clicking; changed Crystals' speed and jitter in the `.tres` on disk while it ran, and the playground picked it up **83 ms** later (it checks every 0.5 s, so up to ~0.5 s) and kept firing with the new numbers; switched to the Bomb at full charge.

**How long it took:** short. The playground is one ~200-line script plus two small drawing scripts; the overlay is built in code with plain containers. It reused the room, combat, bullets and slots unchanged except for three small flags. Two bugs on the way: the trajectory never got the player, and `get_global_mouse_position()` reads the OS cursor rather than the click (now the click's own position). Compared with a Studio panel: no layout code to speak of, no saving and loading code (the inspector and `.tres` do it), and no separate preview renderer (it's the game).

**What to try (the milestone's "done when")**

1. Open `scenes/playground.tscn`, press F6 (the editor's embedded Game view is fine).
2. In the FileSystem dock, open `content/projectiles/crystals.tres`. Change `speed` or `jitter`, then save (Cmd+S). Within about a second the stream changes and the status line says "Reloaded crystals.tres".
3. Pick Bomb in the dropdown and try the three Release options; click to drop dummies and swarmers in its path.

**Known quirks:** Godot prints "2 resources still in use" for `room.gd`/`solids.gd` when the playground quits; it's only at exit and harmless. The mouse buttons are still `primary`/`special`, so with Auto-fire off, clicking also fires.

**Next:** milestone 7, rig check.

## Milestone 7: rig check (2026-11-19)

**What changed**

- `rigs/pon_rig.tscn` (the `rigs/` folder from `godot-transition.md`): a `Skeleton2D` with six `Bone2D`s (Body → Neck → Head → Jaw, Body → Tail1 → Tail2). Parts mix kinds: the body is a `Polygon2D` blob on the Body bone, the head is `img/pon.png` on Head, the lips are `img/lips.png` on Jaw, and the **tail is a `Polygon2D` skinned to Tail1 and Tail2** with weights, so it bends smoothly between them.
- A 2 s idle loop in `AnimationPlayer` (autoplay): the body bobs, the neck and head sway, the jaw chomps twice, the tail swishes.
- **Layering:** the body and tail have `z_index` -1 (behind the player), the lips +1 (in front). That's the "boss engulfs the player" check.
- `scenes/rig_check.tscn`: the rig plus a flyable player starting under the lips. F6 and fly through it.

**Did it fight the editor?** No. Everything is plain nodes in a text `.tscn`; it loaded and animated first time. Two things to know:

- `z_index` -1 also puts a part behind a backdrop at 0, so the body vanished at first. The rule from here: **backgrounds at -10 or lower**, the play layer at 0, "behind the player" at -1, "in front" at +1. (The test room's backdrop is still at 0; fix it when a rig goes in there.)
- The skinned tail's weights were written as data here. Doing it by hand is the Polygon2D editor's UV/Bones tab (paint weights per bone); worth five minutes trying, since that's where rig work gets fiddly.

**What to try**

1. Open `rigs/pon_rig.tscn`: select the bones and rotate them in the 2D view; open the Animation panel and scrub the idle.
2. Select `Tail`, open the Polygon2D editor (UV button in the toolbar) → Bones, and paint a weight.
3. Open `scenes/rig_check.tscn`, F6, fly through the creature.

**Next:** milestone 8, laptop and Cursor review (that one is yours: editor layout, feature profile, distraction-free, 30 minutes in the playground, and the Cursor notes).

## T1.1: tidy into the transition folders (2026-11-19)

Started on Chris's go-ahead before milestone 8 and the gate (`PLAN.md`) are answered. Freezing `../theblackwarp` waits for the gate.

**What changed**

- Moved with `git mv` (history kept) into `godot-transition.md` section 3's folders:
  - `scenes/test_room.tscn` → `rooms/test_room.tscn` (still the main scene); `game/room.gd` → `rooms/room.gd`
  - `scenes/playground.tscn` and its scripts (`playground.gd`, `grid.gd`, `trajectory.gd`) → `tools/playground/`
  - `scenes/rig_check.tscn` → `rigs/rig_check.tscn`
  - `game/debug_hud.gd` → `ui/debug_hud.gd`
  - `scenes/` is gone. Every `res://` path in `project.godot` and the scenes was rewritten.
- Section 4 rules applied to the defs:
  - no `desc` on `WeaponDef` or `EnemyDef` (removed from the `.tres` files too)
  - weapon colour lives on projectiles: `WeaponDef.color` is gone; the muzzle sparks and orb ring use `WeaponDef.main_color()` (its first projectile's colour). The importer puts the JSON colour on the projectiles only.
- `AGENTS.md`: the new folder list, the main scene, the close-before-editing rule, and that the freeze waits for the gate.

**Checked:** all three scenes load clean headless; the combat drive (Crystals on the dummy, the swarm, 2,000-bullet stress at 84–107 fps), the Bomb drive (tap 1, half 2, full 7 → 26 at the peak) and the playground's live reload (149 ms) behave as before.

**What to try:** open the project in Godot. The FileSystem dock should show `rooms/`, `rigs/`, `ui/`, `tools/playground/`; F5 runs the test room, and `tools/playground/playground.tscn` runs with F6.

**Next:** T1.2, the `Events`, `Run` and `Progress` autoloads (save and load to `user://`).

## T1.2: Events, Run and Progress autoloads (2026-11-19)

**What changed**

- **`Events`** (`game/events.gd`): the signal bus. `hit(source, target, info)`, `kill(source, target)`, `full_charge(slot)`, `boost_start` fire now; `heavy` (T1.3), `surge_start` and `surge_end` (T2) are declared for later.
- **`HitSource`** (`game/hit_source.gd`): who did a hit: the weapon, its `proc` and a `from_relic` flag. Every shot carries one (`Bullets` keeps it per shot, bomblets inherit their bomb's), blasts pass it on, and `Combat.damage_enemy` sends it with `Events.hit` / `Events.kill`. A full-charge special's proc is ×1.5 (the JS `FULL_PROC`). This is what T2's relics hook into.
- **`Run`** (`game/run.gd`): the run's loadout (`primaries`, `specials`, `heavy`), `relics` (id → count until `RelicDef` exists), `surge`, `ink`, `scrap`. `begin()`, `end()`. The slots now fire `Run.primaries` / `Run.specials`; their own `weapons` only seed the first run. The playground's slots have `from_run` off and keep using their own.
- **`Progress`** (`game/progress.gd`): `level`, `ink`, `scrap`, `unlocked_weapons` (starts with crystals and bomb), `unlocked_relics`, `keyholes`. Saved as versioned JSON to `user://progress.json` (on macOS: `~/Library/Application Support/Godot/app_userdata/Godot Game Project/`). Loads on start, saves on quit. A missing file means a new player; a broken one is reported and ignored.

**Checked:** in the test room `Run` picked up Crystals and Bomb from the slots; 29 `hit`s, a `kill`, one `full_charge` and two `boost_start`s came through, with sources "Crystals 0.5" and "Bomb 1.5" (full charge). `Progress` saved, reset, loaded back equal; a broken file and a missing file were handled. `Run.end()` cleared the loadout.

**What to try:** nothing new to see in play. In the Remote tree while the game runs, the `Events`, `Run` and `Progress` autoloads are there to inspect.

**Next:** T1.3, the player: health, death and retry, the heavy (punch with bullet reflection), gamepad input, zoom zones.

## T1.3: health, death, the punch, gamepad, zoom zones (2026-11-19)

**What changed**

- **Health:** the player has `Tune.hp_base` (5, the JS `BASE_HP`) health. Enemy touches hurt for their `touch_damage`, enemy shots for their damage; each hit still knocks back, shakes and gives a second of blinking invulnerability (`combat.js hurtPlayer`). `Tune.god` turns damage off for testing. The readout shows hp.
- **Death** (`ui/death_screen.gd`, in the test room): the game pauses, the screen fades (the placeholder for Pon's pull-back), then **Retry** (ends the run, reloads the room) or **Return** (ends the run, goes to the main scene; the same room for now). Both save `Progress`. `Events.player_died` is new. **Deliberate difference:** the JS sent you back to the room's entrance at full health; the transition plan says death ends the run.
- **The punch** (`HeavyDef` + `game/heavy_slot.gd`, from `punch.json` and `behaviours/heavies.js` punch/block/reflect): tap `heavy` (L, M, middle mouse, pad ✕/A) to lunge 14, hit everything in a 120 × ±45 box in front for 4.5 (knock 520, shake 5, hitstop 0.06), and reflect enemy shots within 110. Hold past 0.22 s to **block**: half speed, and enemy shots within 46 bounce back for 1. Reflected shots turn teal, fly at 720 for 1.2 s and hurt enemies. `Run.heavy` is now a `HeavyDef`; `content/heavies/punch.tres` is imported (`JsonImport.import_heavies()`). `Events.heavy` fires on each strike.
- **Enemy shots:** `Bullets.add(..., enemy = true)` makes a shot that hurts the player (radius × 0.7 + the player's, like the JS) and ignores enemies; `Bullets.reflect()` flips them. Shots now keep their own colour and knock, so a reflected one can change. (Enemies that fire come in T3; for now enemy shots only come from tests.)
- **Gamepad** (the JS pad layout): left stick and d-pad move, R2 boost, L2 flip, □/X primary, ○/B special, ✕/A heavy. Any pad button or stick switches facing to flip mode, like the keys.
- **Zoom zones** (`rooms/pieces/zoom_zone.gd`, `ZoomZone`): a rectangle with a `view`; inside it the camera eases to that view and drops the look-ahead (`game.js updateZoomZones`). Drawn only in the editor. The test room has one round the swarm (view 810, the old "big space").

**Checked:** the punch took the dummy from 30 to 25.5 with hitstop and a lunge; a punch reflected an incoming enemy shot, and so did a block (blocking speed 190); an unblocked shot cost 1 hp; at 0 hp the death screen showed and paused, and Retry reloaded with a fresh run (Punch back in `Run.heavy`) and full health; in the swarm zone the camera eased to view 808 of 810; a stick push moved the player at 380.

**What to try**

1. F5. Punch the dummies (L), hold L to block. Fly up into the swarm: the camera zooms out.
2. Let the swarm kill you, then Retry.
3. Plug in a pad.

**Next:** T1.4, ink as experience (droplets fly to you; levels give health and damage) and scrap.

## T1.4: ink as experience, scrap (2026-11-19)

**What changed**

- **Drops** (`game/pickups.gd`, `Pickups`: one node, packed arrays): a kill bursts out the enemy's `ink` and `scrap` (new Drops group on `EnemyDef`: dummy 2 ink, drifter 4 ink + 1 scrap, swarmer 1 ink, from the entity files). After 0.35 s they're pulled in, harder the closer (ink within 300, scrap within 180); ink also creeps toward you from anywhere and never fades; scrap fades after 14 s. Same numbers as `progress.js`. `Combat` makes the `Pickups` node itself if the room has none, so rooms don't need one placed.
- **Levels:** the JS had ink levelling switched off (`INK_LEVELS = false`); here it's on, with the old notes' curves: ink to next level `12 × 1.6^(level−1)`, max health `hp_base × 1.15^(level−1)`, damage `× 1.13^(level−1)`. A level heals you fully, shakes 4 and shows a "LEVEL n" banner (`ui/banner.gd`). All player damage (shots, blasts, the punch, reflected shots) goes through `Combat.damage_scale()` = `Tune.damage × the level's`.
- **Where it's kept:** level, ink toward the next level and scrap go straight into `Progress` (they persist, and survive death); `Run.ink` / `Run.scrap` count what this run picked up. **Choice for Chris:** levels and scrap are permanent right away. If scrap should be lost on death, or only banked at the end of a run, that's a small change.
- **Deliberate difference:** ink drops have a faint light rim; plain black didn't show on the dark rooms.
- Readout: level, ink / next, scrap. **F4** resets progress (level 1, nothing collected) and saves.

**Checked** (with `Progress` pointed at a scratch file): the dummy's 2 ink came to the player and counted; enough ink for a level → level 2, max hp 5 → 6 and healed from 2 to 6, damage ×1.13, banner "LEVEL 2"; the drifter dropped 4 ink + 1 scrap and both were collected.

**Heads-up:** the T1.3 death test called Retry, which saves `Progress` to your real `user://progress.json` (level 1, nothing collected, so harmless). Tests now save to a scratch file.

**What to try:** F5, kill things and watch the ink stream in; the level banner shows at 12 ink. F4 to start over.

**Next:** T1.5, the HUD (health, the charge meter, the Surge meter, ink and level) to replace the debug readout for play.

## T1.5: the HUD (2026-11-19)

**What changed**

- **`Hud`** (autoload, `ui/hud.gd`), top-left like the JS (`drawHud`, `drawLoadoutHud`, `drawProgressHud`): health diamonds; LV, the ink bar toward the next level, SCRAP; PRIMARY, SPECIAL (dimmed while cooling, with seven charge pips that fill as you hold K), HEAVY; the SURGE bar (empty until T2). It shows in any room that has a player, unless the room's new `show_hud` is off (the playground turns it off). Being an autoload, rooms don't need a HUD placed, which matters for the 22 rooms in T5. The level banner lives in it too.
- **`DeathScreen`** is an autoload now, for the same reason; its node is gone from the test room. It resets itself after Retry or Return.
- **The debug readout** (FPS, bullets, stress test) is for development: bottom-left, hidden at start, **F1** shows it. F2, F3 and F4 work while it's hidden.
- `Player.primary` joins `special` and `heavy`.

**Checked:** in the test room the HUD showed 3 of 5 health, LV 1 with 7 of 12 ink, scrap 4, the loadout, and four charge pips while holding K; at 0 health the death screen came up over it and paused; Retry brought back full health and cleared the screen; the playground has no HUD.

**What to try:** F5 and play. F1 for the readout.

**Next:** T1.6, the first tests (gdUnit4) for the charge rules. That adds the gdUnit4 plugin under `addons/`, so I'll ask before installing it.

## T1.6: first tests (gdUnit4); T1 done (2026-11-19)

**What changed**

- **gdUnit4 v6.2.3** (1 Nov 2026, the release with a Godot 4.7 fix) in `addons/gdUnit4`, enabled in `project.godot`. Installed with Chris's approval; it's third-party code (MIT, by Mike Schulze), committed as downloaded. Its HTML/XML reports go to `reports/` (git-ignored).
- **The charge rules are static functions** on `SpecialSlot` (`charge_step`, `charges_for`, `is_full`); the slot calls them, and the tests call the same code without a scene.
- **`tests/test_charge_rules.gd`**, 8 tests: a tap gives 1 charge; holding 0.15 + 0.5 s gives charge 0.5 → 3 or 4 bombs; a full hold gives 1.0 → 7 and counts as full; the charge never passes 1; just short of full gives 7 bombs but isn't full (no split); no charge while cooling; `charge_time` from Tune; at least 1 charge.
- **How to run:** the GdUnit panel in the editor, or the command in `AGENTS.md` (`addons/gdUnit4/runtest.sh --headless --ignoreHeadlessMode -a res://tests`).

**Checked:** 8 of 8 pass (20 ms). The Bomb drive still gives 1 / 2 / 7 bombs and half speed while charging.

**T1 "done when":** a room plays with dying and retrying (T1.3, T1.5), levelling (T1.4) and reflecting shots (T1.3); **a save survives a restart:** a run levelled to 3 with 5 scrap and closed its window; a fresh run started at level 3 with 5 scrap. (Chris's real save was backed up and restored around that check.)

**T1 summary for Chris to play:** folders tidied; Events/Run/Progress; health, death, Retry/Return; the punch, block and reflect; gamepad; zoom zones; ink, scrap and levels; the HUD; tests. Things to decide: whether scrap should survive death (now it does), and the T0 gate (milestone 8) is still open.

**Next:** T2, the combat kit: the other 7 primaries first (Spread, Helix, Shotgun, Gatling, Boomerang, Blades, Chainsaw).

## T1 fix: screen shake cap (2026-11-19)

**Problem (Chris):** screen shake stacks and makes the game unplayable. Every source added to it with no limit (kills 5, blasts `radius / 16`, getting hit 9, a level 4, punch hits, reflects). A full-charge Bomb into the swarm with Crystals firing measured a **peak of ~156 world units** (over a quarter of the screen), above 5 for most of the fight. The JS added up the same way.

**Fix:** every shake now goes through `Combat.add_shake(amount)`, which scales by `Tune.shake` and caps at the new **`Tune.shake_max` (10 world units)**. It still decays 40 per second, so the biggest burst settles in about a quarter of a second. Same test: peak 10.

**What to try:** play the swarm with full-charge bombs. If it's still too much, lower `shake_max` (or `shake`) live in Remote → Tune and tell me the number to keep.

## T2.1: the other seven primaries (2026-11-19)

**What changed**

- **New def fields** (all 0 / off by default):
  - `WeaponDef`: `count`, `pattern` (fan or scatter) and `arc`; `limit` (most of its shots out at once); `uses_bullet_speed`; Feel group: `kick`, `fire_shake`, `muzzle_sparks`; `behaviour` (its own code).
  - `ProjectileDef`: `speed_random`, `wave` (weaves side to side; flips across a group, so two shots weave round each other), `returns_after` (boomerang), `spin` (its look turns as it flies).
- **Behaviours** (`defs/weapon_behaviour.gd`, `behaviours/weapons/`): a weapon can carry a `WeaponBehaviour` resource with its own fields and tick / draw / speed code; the primary slot runs it instead of the plain cooldown loop, and gives it a canvas to draw on. Three so far:
  - `GatlingBehaviour` (`guns.js` gatling): spins up over 0.9 s, shots come 0.155 s faster at full spin and go wilder, slows you while winding up, pushes you back at full fire.
  - `BladesBehaviour` (`melee.js` blades): long blades from under you (35% from above), spinning forward; each hits an enemy once, cuts enemy shots. `inflicts: [bleed]` is imported but does nothing until statuses (T2.3).
  - `ChainsawBehaviour` (`melee.js` chainsaw): a bar in front while held; chews what touches it every 0.06 s, holds it on the bar, eats enemy shots, slows you (0.7, 0.4 while chewing) and pushes back.
- **The seven primaries**, imported to `content/weapons/` (and their projectiles): **Spread** (5-way fan), **Helix** (twin weaving shots), **Shotgun** (8 scattered pellets, short life, kick 5, shake 2), **Gatling**, **Boomerang** (spinning crescent, out and back, 2 at once, pierces), **Blades**, **Chainsaw**. Proc: Spread 0.2, Shotgun 0.3, Crystals 0.5, Chainsaw 1.5, the rest 1.
- **Importer:** reads `launch` (forward / scatter, limit, base + random speed and life, `wave` and `boomerang` motions, the blade look), `kick` / `shake` / `sparks`, and the three behaviours' params. New **`tools/import.tscn`** runs it headless with the autoloads (`godot --headless --path . res://tools/import.tscn -- spread helix`); `--script` mode can't, because the defs now reach code that uses autoloads.
- `Bullets`: weave, boomerang return, spinning looks, `count_from(source)` (for `limit`), `cut_enemy_shots()`. `Player.fixed` now holds its spot against kick and recoil (the playground).

**Deliberate differences**

- **Boomerang:** the JS cleared its hit list every frame on the way back, so it could hit the same enemy 120 times a second. Here it hits each enemy once going out and once coming back.
- **The blade look:** the JS crescent's outline crossed itself (a circle cut out at −0.35r pokes past the edge), which Godot can't fill. Rebuilt as a clean crescent of the same size.

**Checked** (playground, 2 s each into three dummies): Crystals 22 damage, Spread 39, Helix 30, Shotgun 41.6, Gatling 23 (spinning up), Boomerang 45 (2 out at once), Blades 55, Chainsaw 28 on a dummy on the bar. Four primaries carried at once (Crystals + Spread + Shotgun + Boomerang) all fire and show on the HUD.

**Frame time:** the 2,000-bullet stress: bullet step ~3.0 ms (was ~2.8 before the new per-shot features), about 100 fps in the test room. With four primaries firing on top of the stress burst: 46–69 fps. Normal play is well above 60; the extremes are worth a look before T2 ends (halftone, or a lower physics rate for bullets).

**What to try:** open the playground (`tools/playground/playground.tscn`, F6) and go through the Weapon list; tune any of them in the inspector (behaviours are inside the weapon's `behaviour`) and save to see it live. To carry several in the test room, set the PrimarySlot's `weapons`.

**Next:** T2.2, the specials (Charge shards, Homing missiles, Gjallarhorn, Drill spears, Quake, Tentacles) and the 10 bomb types.

## T2.2a: the six specials (2026-11-19)

**What changed**

- **New projectile features** (`ProjectileDef`, `Bullets`), all 0 / off by default:
  - **Homing** (`home_rate`, `home_after`, `curl` + `curl_random`, sides alternating across a group).
  - **Dart** (`dart_after`, `dart_speed`, `dart_drag`): hangs, slowing, then flies straight at the nearest enemy.
  - **Stick** (`stick_time`, `stick_grind`, `stick_wall_time`): hits for its `damage`, sticks in at the angle it went in, grinds every 0.1 s, then pops (its blast); or sticks in a wall, then pops.
  - **Split** (`split_into`, `split_count` (0 = the release's charges), `split_speed`, `split_arc` (6.28 = ring), `split_jitter`).
  - **Ground run** (`ground_run: GroundRunDef`): a run of explosions crawling along the terrain outline from where it blew (`Solids.nearest_edge` / `crawl`), longer per charge; with no surface near, along at its own height to the next wall.
  - Per-shot `radius` / `damage` / `knock` overrides (for per-charge growth); the look scales with the radius.
  - On contact, a shot with damage now deals it and then blows if it has a blast (the Gjallarhorn's shards need both); damage 0 (the Bomb, the rocket) still just blows.
- **New special options** (`WeaponDef`): `throw` (lob / forward), `charges_as` (a volley, or one throw carrying the charges), `volley_flatter`, `kick_per_charge`, `shake_per_charge`.
- **Special behaviours** (`SpecialBehaviour`: release, plus tick and draw for what keeps going): `ShardsBehaviour`, `MissilesBehaviour`, `TentaclesBehaviour`.
- `Combat.after()` (timed events, held during hitstop) and `Combat.ground_run()`.
- **The specials** (imported to `content/weapons/`, mapped by hand in `JsonImport._special`):
  - **Charge shards:** a leaning ring of shards (one per charge) that darts at enemies; bigger and harder per charge.
  - **Homing missiles:** a zig-zag volley upward (3 + 2 per charge), then homing.
  - **Gjallarhorn:** a rocket straight ahead; blows (85, 7) into one homing shard per charge, each with its own small blast. Kick and shake grow per charge.
  - **Drill spears:** a volley of javelins (one per charge), lobbed; they stick in enemies (2 + grinding) or walls, then pop (75, 7).
  - **Quake:** a lobbed bomb (70, 5) that sets off a run of blasts along the ground: 10 steps, ×(1 + 0.6 per charge), 44 → 80 radius.
  - **Tentacles:** 2 to 6 lashes at the nearest enemies, longer and harder with charge.

**Simplified, for later**

- No smoke puffs or tails (the Gjallarhorn's and its shards'). That's T4's effects.
- `inflicts: [burn]` (Gjallarhorn) does nothing until statuses (T2.3).
- Drill spears pop with one blast (75, 7) whether stuck or not; the JS used a smaller one (52.5, 4.2) when the life ran out in flight.
- Missiles always fan round straight up; the JS turned the fan away from nearby terrain.
- The ground run crawls round one shape; the JS also hopped onto the next shape where two meet. The JS's upward "lift" on its blasts isn't in.

**Checked** (playground, 3 s into three dummies, tap → full): Bomb 57 → 111, Shards 7.5 → 95, Missiles 18 → 75, Gjallarhorn 31 → 64 (7 shards at full), Drill spears 34 → 94, Tentacles 56 → 92. Quake in the test room: the full-charge run crawled along the mound's outline (52 steps queued).

**What to try:** the playground's Weapon list now has all 15; set Release to Tap / Half / Full. In the test room, put one in the SpecialSlot's `weapons` (or several: one release fires them all).

**Next:** T2.2b, the 10 bomb types as specials.

## T2.2b: the 10 bomb types as specials (2026-11-19)

**What changed**

- **All 10 bomb types** (decision 3) are specials, `content/weapons/bomb_<type>.tres`: the Bomb's throw, charge, bounces, fuse and full-charge cluster, in the type's colour, plus its blow. Their projectile files are `content/projectiles/bombtype_*.tres` (`bomb_cluster.tres` is still the plain Bomb's bomblet). Pickable in the playground; nothing offers them in a run yet.
  - **Mine:** passes through enemies, settles after 0.9 s (or its bounces), arms after 0.3 s, then blows when an enemy comes within 65 (life 15 s).
  - **Black hole:** a hole that pulls enemies (with mass) and enemy shots in for 1.4 s, grinds what's at its heart (5/s), then pops (120, 5).
  - **Cluster:** splits into 5 bomblets (half blasts).
  - **Ink:** an ink blob (120) for 4 s that inks what's in it (the ink status, T2.3).
  - **Chain:** lightning to the nearest enemy within 320, hopping 4 more times (230 reach, ×0.8 each), shocking them (T2.3).
  - **Flak:** a ring of 10 pellets.
  - **Missiles:** 8 homing shards fanned upward (the JS sent them as a zig-zag volley; here all at once).
  - **Laser:** beams at the 3 nearest enemies within 600 (left and right if none), stopped by walls.
  - **Quake:** blows on first contact; a ground run of blasts; charging makes the run longer instead of a volley.
  - **Flare:** the same, but each step is a column of fire out of the surface (130 tall), burning what's in it once.
- **`OnBlowDef`** (chain, beams, hole, ink, mine; only the chosen kind's settings show) and **`GroundRunDef`** columns. **`Zones`** (`game/zones.gd`, made by `Combat` like `Pickups`): holes, ink blobs, mines, fire columns, plus lightning bolts and laser rays. `Combat.chain_from`, `laser_line`, `on_blow`, `apply_status` (a stub until T2.3).
- Importer: `JsonImport.import_bomb_types()`; `tools/import.tscn -- bomb_types`.

**Checked:** in the playground, all ten at tap and full into three dummies dealt 66–139 damage in 3 s (the Mine only once something comes near: in the test room a settled mine blew on a dummy for 7). The Flare's columns stand out of the mound's slope along its normal.

**Next:** T2.3, statuses.

## T2.3: statuses (2026-11-19)

**What changed**

- **`StatusDef`** (`defs/status_def.gd`; all 8 imported to `content/statuses/`; `StatusDef.find(id)`): `time`, `max_stacks`; Damage over time (`dps` per stack, four ticks a second; `moving_multiplier` above `moving_above` for bleed; `spread_within` for burn); Effects (`freezes` + `freeze_guard`, `takes`, `slow`, `leaves_reach` / `leaves_life`, `arc_reach` / `arc_share` / `arc_cooldown`, `confuses`); Look (`tint`).
- **On enemies** (`Enemy.add_status`, `has_status`; port of `effects/status.js`): statuses tick in real time; damage over time is _status damage_ (`Events.hit` says `status: true`, so relics will ignore it, and it doesn't arc); ice freezes it (its time stops) and can't refreeze during the guard; ink slows everything about it and leaves an ink blob when it dies; weak multiplies the damage it takes; a hit on a shocked enemy arcs half on to one nearby (a bolt); confused swarmers stop chasing and can't hurt you. Markers drawn as in the JS (ink spatters and drip, ice block, crackles, poison bubbles, flames, chevron, stars) plus new bleed drops, and the enemy is tinted.
- **Shots put their `inflicts` on** what they hit (the Gjallarhorn and its shards burn); the Blades bleed. The Ink bomb's blob inks; the Chain bomb shocks.

**Checked** (playground): poison ×3 dealt 2.4 in a second (3 × 0.8); bleed 0.6 on a still dummy, 1.5 on a moving drifter (×3 while moving); burn spread to the next dummy; ice held a drifter still (0.4 px), and couldn't refreeze straight after thawing; weak: a 2-damage hit did 3; shock: a 4 hit arced 2 on; ink left a blob on death; the Blades made enemies bleed.

**Next:** T2.4, relics.

## T2.4: relics (2026-11-19)

**What changed**

- **`RelicDef`** (`defs/relic_def.gd`; all 22 imported to `content/relics/`, their projectiles to `content/projectiles/relic_*.tres`; `RelicDef.find(id)`): `name`, `caption` (the dry one-liner), `color`; `trigger` (none = a stat relic; on hit, kill, shoot, full charge, boost, heavy, Surge; timer, ready, enemy near, always) with its When settings (`chance`, `cooldown`, `every`, `first`, `needs_within`, `retry`, `within`); the Stat group (`fire_rate`, `damage`, `bullet_speed`, `charge_speed`, `move_speed`, per copy); the Stack group (`stack_chance`, `stack_count`, `stack_damage`, `stack_mode` linear or diminishing); and an `action`: status, shoot (a ProjectileDef with a pattern: ring, ring at the target, forward fan, forward at the target, lobbed at the target), chain, wave, mine, orbit, ricochet, tentacle. Only the chosen trigger's and action's settings show.
- **`RelicRunner`** (`game/relic_runner.gd`, made by `Combat`): runs `Run.relics` (id → copies). Hit and kill triggers come from `Events`; a hit trigger's chance is × the hit's proc (Spread 0.2 … Chainsaw 1.5, full-charge specials ×1.5). A relic's own hits carry `HitSource.from_relic`, so they can't set off relics (**no proc chains**) unless `Run.surging` (T2.5). Status damage never triggers relics. Draws the Orbit's orbs, Howl's rings and the Tentacle's lash.
- **Stat relics** fold in through `Run.stat(key)`: `Combat.fire_rate()`, `bullet_speed()`, `charge_time()`, `damage_scale()` and the player's speed now read them (everything that read `Tune.fire_rate` etc. goes through these).
- **New bits:** `Bullets` ricochet (the Ricochet relic: the player's own shots bounce off walls at full speed twice and can hit again); `ProjectileDef.hop` (the teeth bounce up off what they bite); ink zones can hurt (`dps`: the ink spitter's puddle); a shot's `on_blow` now happens without a blast too; mines can be tagged and capped (`mine_most`).
- **HUD:** a RELICS row (with ×n for copies).

**Simplified, for later:** the Seeker drills don't dig through walls (the JS's `dig`); bees, globs and teeth use plain shapes, not their JS drawings (T4 looks); the ink spitter's puddle is a round ink zone, not the JS's tilted puddle.

**Checked** (playground, each relic alone for 3 s with Crystals): Coffee mug + Honed plating ×2 + Stuck gauge + Humming capacitor + Lucky dice → fire rate ×1.1, damage ×1.16, shot speed ×1.12, charge time ×0.87, speed +6%. Every trigger relic fired and hit (Tentacle 6 hits, Zap 10 with shock, Orbit 8, Flak burst 2 on kills, Mines 4, Bees 7, Seeker drills 7, Ink spitter 15, Teeth 18, Howl 6); the six status relics put their status on; Ricochet gave the shots 2 ricochets.

**Next:** T2.5, Surge.

## T2.5: Surge (2026-11-19)

Never built in the JS; built from `docs/design/attacks.md` (Surge) and `docs/kit/plan.md` (milestone 4).

**What changed**

- **`Surge`** (`game/surge.gd`, made by `Combat`): the meter (`Run.surge`) fills from kills (`Tune.surge_fill_kill` 0.05), ink drops (0.01) and hits from within 120 (0.004), × the `surge_fill` relic stat; nothing fills it while surging. At full, **`surge` (R, pad △/Y: a placeholder, the kit plan leaves the key to Chris)** starts it: `Tune.surge_time` (6 s) × the `surge_time` relic stat, the meter draining, then a **hard stop** and an empty meter. `Events.surge_start` / `surge_end`.
- **While surging** (`Run.surging`):
  - primaries fire their own surge numbers (`WeaponDef` Surge group: `surge_cooldown`, `surge_count`, `surge_arc`) or `Tune.surge_fire_rate` (×3) faster; Spread has the kit plan's example (every 0.03 s, 11 shots, a 1.6 rad fan);
  - the Gatling is at full spin at once; the Chainsaw's bar is 2.5× longer (`surge_length`);
  - every special release is a full charge, and specials cool down ×3 faster;
  - **the no-proc-chain rule is lifted** (a relic's own hits can set off relics).
- **The look:** `fx/surge.gdshader` on its own layer (over the world and the halftone, under the HUD): a palette flip to ink-on-paper (lights and darks swapped, the hottest colours kept as a pink accent) with an ink wash creeping in from the edges; fades in and out in a quarter second.
- **Surge pickup:** a pink star; a kill drops one with `Tune.surge_drop` (1%); collecting it starts a Surge at once.
- **Relics:** `ON_SURGE_END` joins `ON_SURGE`; stat keys `surge_time`, `surge_fill`. (None of the 22 use them yet.)
- **HUD:** the SURGE bar fills; it flashes with "R" when ready and shows "SURGE!" while running. Canvas layers are now: halftone 1, Surge 3, HUD 4, death screen 5. **F7** (dev) fills the meter.

**Checked** (test room): 3 s in the swarm filled the meter to 0.53; R started it; Crystals' gap went from 0.085 to 0.028 s, Spread poured out its 11-shot fan; a hard stop with an empty meter; a relic's own hits counted while surging (10); a surge pickup started one.

**For Chris:** pick the Surge key (R and △ for now), and the fill rates and length are in Tune → Surge.

**Next:** T2.6, playground upgrades.

## T2.6: playground upgrades (2026-11-19)

**What changed** (`tools/playground/playground.gd`)

- **Loadout panel** (right): checkboxes for every primary and every special (any number; the first `Tune.primaries_max` / `specials_max` fire), and every relic with a copies box (0–9, hover for its caption). The left panel's Weapon dropdown is still the quick pick (that weapon alone in its slot).
- **Click:** places the chosen enemy, or puts the chosen status on the enemy under the cursor ("Status: Burning" and so on, all 8).
- **Surge now** button.
- Live reload follows every weapon in the loadout (and the projectiles they link to).
- Trajectory lines were already in (milestone 6).
- The overlay sits on layer 4, above the Surge wash.

**Checked:** ticking Spread, Helix and Charge shards gave Crystals + Spread + Helix in the primary slot and Charge shards in the special slot, watching their 8 files; relics Orbit ×2 and Bees ×1 ran; a status click set a dummy burning; Surge now started a Surge.

**Next:** T2.7, the tests for the maths.

## T2.7: tests for the kit's maths; T2 done (2026-11-19)

**What changed**

- The rules are static functions the game itself calls: `RelicRunner.can_trigger` (no proc chains, status damage never, Surge lifts it) and `trigger_chance` (chance + copies, × proc); `RelicDef.damage_multiplier`, `count_bonus`, `sum_stat` (`Run.stat` uses it); `StatusDef.tick_damage` (the Enemy uses it).
- **`tests/test_kit_rules.gd`**, 9 tests: copies linear and diminishing (1, 1.75, 2.3125); per-copy growth (damage ×2 and +4 count at 3 copies; diminishing ×1.875); trigger chance × proc (Bees: 0.12, 0.024 for a Spread hit, 0.18 with a second copy, capped at 1); **the proc ratio** (same seed, 20,000 rolls: a proc-0.2 hit sets a relic off a fifth as often as a proc-1 hit, ±0.02); **no proc chains** (a relic's own hit can't, unless surging; status damage never); the five stat relics add up (fire rate 0.1, damage 0.16 with two Platings, shot speed 0.12, charge speed 0.15, speed 0.06); **bleed while moving** (0.15 a tick still, 0.45 moving, ×stacks; under 40 px/s counts as still); poison ignores moving.
- With T1.6's charge tests: **17 tests, all passing** (`addons/gdUnit4/runtest.sh --headless --ignoreHeadlessMode -a res://tests`).

**Not done:** the plan's "recorded runs" (a seeded fixed-step run per weapon into a dummy, comparing damage and hits) are left for later; the game's randomness isn't seeded yet.

**Frame time at the end of T2:** the 2,000-bullet stress: bullet step ~3.1 ms, frames 10–12 ms (~85–95 fps) with halftone on; worst dip in the combat drive 69 fps.

**T2 summary for Chris to play:** all 8 primaries, all 7 specials, the 10 bomb types as specials, the 8 statuses, the 22 relics (stat and trigger, stacking, proc, no chains), Surge, and the playground's loadout panel. The plan's "done when": every primary with every special, and a few relic stacks, play at least as well as PixiJS; **two runs feel different** (design doc phase 3 check). Both are play checks only Chris can make.

**Open for Chris:**

- The Surge key (R and △ for now), and its fill rates and length (Tune → Surge).
- Which bomb types stay specials, become Supers or get cut (decision 3).
- Whether scrap should survive death (it does now).
- The T0 gate (milestone 8) is still open.

**Next:** T3, enemies.

## T3.1: brains as behaviour scripts; chaser, darter, orbiter, turret (2026-11-19)

**What changed**

- **`EnemyDef`** reshaped: `look` (how it's drawn), Body (`hp`, `radius`, `mass`, `respawn`, `layer`: behind / with / in front of the player), Contact (`touch_damage`, `bite` + `bite_reach`, `bounce`), Drops (`ink`, `scrap`, `relic_chance`), and **`brain: EnemyBrain`** in place of the old brain enum and its fields.
- **`EnemyBrain`** (`defs/enemy_brain.gd`): `speed`, `sight`, `think()`, `moves_itself()`, `touched()`. **`Motions`** (`game/motions.gd`, port of `motions.js`): seek, go home, keep distance, circle, wander, jitter, separate, cap, brake.
- **Brains** (`behaviours/enemies/`): `HoverBrain` (drifter), `SwarmBrain` (swarmer), **`ChaserBrain`** (chases and bites; wanders when confused), **`DarterBrain`** (stalk at 230 → aim 0.45 s with a flash and a dashed line → dash at 760 → rest; touching you sends it to rest), **`OrbiterBrain`** (circles at 180, fires every 2.2 s × 0.8–1.2 with a warning), **`TurretBrain`** (aims, fires every 1.7 s with a warning while you're within 720).
- **`Enemy`**: brains think; generic contact (touch, or bite with reach) then bounce off at `bounce` × speed; `shoot()` (enemy shots through `Bullets`, which the punch reflects); `state`, `tell`, `aim`, `fire`; `summon`; body `parts` that can be hit (for the crawler; `Bullets` hashes and tests them).
- **Looks** (`game/enemy_looks.gd`, port of `drawEnemies`): dummy, heavy dummy, drifter, swarmer, chaser, darter, orbiter, turret, hopper, crawler, midboss.
- **Enemy shots** are ProjectileDefs: `content/projectiles/enemy_turret.tres`, `enemy_orbiter.tres`.
- **Relic pickups** (`Pickups.drop_relic`; an enemy drops one with its `relic_chance`): a spinning gold square that adds a random relic to the run, unlocks it in `Progress`, and shows "RELIC: name" (`Events.relic_found`).
- Imported: dummy, drifter, swarmer (re-imported to the new shape), turret, chaser, heavy dummy, darter, orbiter. `tools/import.tscn -- enemies`.
- **`rooms/enemy_room.tscn`** (written by `tools/gen/enemy_room.py`): terrain plus one of each enemy, for T3.

**Deliberate difference:** a confused turret just holds fire (the JS turned it on its friends).

**Checked** (enemy room, walking the player past each): the darter went stalk → aim → dash → rest; the orbiter held about 193 px off (ring 180) and fired; the turret aimed and fired; enemies hit the player 8 times on the way.

**Next:** T3.2, the heavy dummy in place, the hopper and the crawler.

## T3.2: hopper, crawler (and the heavy dummy) (2026-11-19)

**What changed**

- **`HopperBrain`** (`enemies.js hopper`): its own gravity (900), lands on terrain and settles on top, bonks off walls, bumps its head; on the ground, every 1.2 s × 0.8–1.2 while you're within 700 it hops toward you (430 × 0.8–1.1 up, up to 220 sideways) and fires at you at the top of the hop; falls out of the room → home. Squashes on take-off, stretches in the air.
- **`CrawlerBrain`** (`enemies.js crawler`, `crawlerNeedles`, `crawlerBody`): clings to the nearest terrain outline (`Solids.nearest_edge` / `crawl`). Near you (440): skitters (a new direction and dash speed every 0.25–0.75 s) and stops to fire bursts of 5 needles 0.08 s apart every 1.8 s, flashing first. Otherwise it roams, turning back every 3–8 s. Its 6 body parts follow the path it took, each smaller; any part can be shot and hurts to touch (`Enemy.parts`).
- **Deliberate difference:** where two shapes meet, the JS crawler hopped onto the next one. Here an edge buried in another shape (like a mound's bottom sitting on the floor) is a dead end and it turns back.
- The heavy dummy (140 hp, armoured look) came in with T3.1.
- `content/projectiles/enemy_hopper.tres`, `enemy_crawler.tres` (the needle look). The enemy room has a hopper on the plateau and a crawler on the mound. `tools/import.tscn -- enemies hopper crawler` imports just those.

**Checked:** the hopper landed on the plateau (y 1134, the top at 1150 less its radius), hopped twice in 3 s and fired at the top of a hop; the crawler clung to the mound with 6 parts (radii 10.4 → 6.6), fired needle bursts when the player came near, and died to Crystals fired at its body.

**Next:** T3.3, the midboss, elite drops and the over/behind layering.

## T3.3: midboss, elite drops, over and behind; T3 done (2026-11-19)

**What changed**

- **`MidbossBrain`** (`enemies.js midboss`): drifts round its spot. Within 950, the first wave comes 2.5 s after you arrive, then every 6 s: it swells and its eye glows for 0.9 s, then lets out 6 darters or 10 swarmers by turns (never more than 18 summons out). Below half health it's **enraged**: a pulsing red glow, drifts 2.6× faster and 1.8× wider, twice as many per wave and twice the cap. Summons (`Enemy.summon`) burst out of it, never respawn and drop nothing.
- **Elite drops:** the midboss always drops a relic, the heavy dummy 20% of the time (`relic_chance`; the plan says "the odd relic from elites", so the numbers are a first guess).
- **Over and behind:** the midboss draws behind the player (`EnemyDef.layer` -1), so you fly over it; summons draw over it.
- The enemy room has the midboss up in the top-right.

**Checked:** the first wave was 6 darters; enraged, the next was 20 swarmers; killed summons dropped nothing and were freed; the midboss dropped a relic pickup, which added Orbit to the run with the "RELIC" banner.

**Heads-up:** the test room's backdrop is still at z 0 (milestone 7's note), so anything with `layer` -1 there would hide behind it. Fine for now (the midboss is only in the enemy room); fix when the test room is next opened in the editor or replaced in T5.

**T3 summary for Chris to play** (`rooms/enemy_room.tscn`, Cmd+R with it open): every enemy from the JS: dummy, heavy dummy, drifter, swarmer, chaser, darter, orbiter, turret, hopper, crawler, midboss. Brains are behaviour resources with their numbers in the inspector (`content/enemies/<id>.tres` → `brain`). Enemy shots go through `Bullets` and the punch reflects them. **Done when** (the plan): the swarm room and the midboss play like PixiJS: a play check.

**Next:** T4, looks (rigs, sprites, effects, shaders).

## Decisions (2026-11-19)

- **Surge key:** R (pad △/Y) stays.
- **Scrap survives death** (it goes straight into `Progress`, as built in T1.4).

## T4.1: the art (2026-11-19)

**What changed**

- **Sprites:** `../theblackwarp/game/public/art/sprites/` → `img/sprites/` (same folders): the player, pon, lips, momma, drill bulb, the four decor pieces, the test-bossman parts, the test blot and leaf. Full size (the old `img/player.png` etc. are small copies; they stay for the scenes that use them until the rigs replace them). `_test-images/` (loose scraps nothing references) stayed behind.
- **Backdrops:** only the 8 that scenes use: `art2/4/5/6/8/9/10.png` and `dusk.png` → `img/backdrops/` (14 MB), ready for T5. The other 8 `art*.png` stay behind until a room needs them.
- **No sprite definitions** (decision 4): Godot imports the images as `Texture2D`. What the JS sprite files added (a pivot, `drawnAt`) only matters to rigs, and the rig importer (T4.2) reads it from them.

**Next:** T4.2, the rigs.

## T4.2: the rigs (2026-11-19)

**What changed**

- **`Rig`** (`game/rig.gd`, port of `game/rig/rig.js`): each step, as in the JS: the pose (blended), aim constraints (at the player, the heading or up, within limits), procedural motion on top (sine / noise on x, y, rot, scale), then **looseness**: each part chases its target through a damped spring (`follow_pos`, `follow_rot`, `damping`, `leash`), so children trail their parents; then hanging chains (verlet: gravity, stiffness rounds, pinned ends, resting on the ground); then sockets. Swappable sets (`set_option`), poses (`set_pose`), the hit flash (`hit()`: a 0.15 s lighten toward red, the JS default), blinking on the host's `tell`. It runs in the editor too, showing the rest pose.
- **`RigPart`** (a part: its art as child nodes), **`RigSocket`**, **`RigChain`** (a Line2D).
- **The structure:** parts are flat children of the Rig, joined by id, so a part's `order` is just its `z_index`; the spring maths needs world space anyway. **Deliberate difference:** the plan said Skeleton2D → Bone2D; nested bones would stack z-indexes and fight the springs. Milestone 7's `rigs/pon_rig.tscn` stays as the Skeleton2D example (for skinned polygons).
- **`tools/rig_import.gd`** (`tools/import.tscn -- rigs`): all 8 JS rigs → `rigs/<id>.tscn`: `player_beast`, `player_rider`, `test_bossman`, `chain_test`, `test_npc`, `test_hazard`, `test_switch`, `crawler` (its head only). Shapes (sprite, circle, ellipse, dome, box, poly, line) become Sprite2D / Polygon2D + outline Line2D / Line2D; sprites take their texture, pivot and `drawnAt` from the JS sprite files.
- **In use:** the player is now the beast rig with the rider rig on its saddle socket (boost lights the flame set, facing flips it, the hurt blink covers it); the old sprite hides. Enemies can have a `rig` (`EnemyDef.rig`): it's drawn instead of their look, aims at the player, flashes on hits, blinks on its tell. **The midboss is the test bossman rig**, as in the JS.

**Heads-up: the rider is now half the size.** The JS draws a sprite at its scale ÷ `drawnAt` (default 2), so the player was about 56 world units wide there; since milestone 1 it had been drawn at 112 here. Now it matches PixiJS.

**Left for later:** path chains (the crawler's body: it keeps its drawn look), IK, weak-spot hitboxes, parts breaking off on death, rough outlines on sprites, sleeping off-screen.

**Checked:** a gallery of all 8 rigs animating (boost flame on, the switch posed on, chain-test alert, the bossman's crouching legs, a hit flash); in the enemy room the player is the beast with the rider on its saddle, and the midboss is the bossman rig with its health bar.

**Next:** T4.3, effects.

## T4.3: effects; and a fix for the full-charge split (2026-11-19)

**Fix (a bug from T2.4):** since T2.4 (`4267f35`) a full-charge Bomb (and every bomb type) hadn't split into bomblets when it blew, and plain shots didn't spark on walls: an edit that let shots without a blast use `on_blow` moved the split under it. Found by a regression drive in this step; fixed in `Bullets._end`. **New test** `tests/test_bullets.gd` (it runs the real test room): a full-charge bomb leaves its 5 bomblets; a plain one leaves none. 19 tests now, all passing.

**What changed**

- **`EffectDef`** + **`EffectLayer`** (`defs/`; all 13 JS effects imported to `content/effects/` by `tools/effect_import.gd`, `tools/import.tscn -- effects`): emitters (bursts and rates, rates that follow the host's speed; from a point, circle, line or box; aimed along the effect's direction, fixed or outward; speed, life and size with random parts that `power` can scale; grow, drag, gravity, drift, jitter, a flow field; alpha and size **Curves**, a colour **Gradient**; circle, drip, splat or sprite particles; ghosts; outlines), shapes (rings and discs with radius, width and alpha curves), ribbons (a tapering trail behind a host), feel (shake, hitstop, a camera punch, a screen flash) and screen shaders. Only the chosen kind's settings show.
- **`Fx`** (`game/fx.gd`) is now the effects engine (port of `game/vfx/vfx.js`): `play(def, { at, dir, color, count, power, radius, host, set })`; looping effects follow a host until it's gone or stopped; under / over the shots; capped particles (oldest go first). `ink()`, `sparks()` and `ring()` now play the `ink`, `sparks` and `blast-ring` presets, as in the JS.
- **Screen shaders:** `fx/posterize.gdshader` (new) and the halftone, for `print-hit`.
- **Projectile tails and smoke** (`ProjectileDef` Trail group): the Gjallarhorn's rocket and shards now leave their JS tails and smoke puffs (they were missing since T2.2a).
- **Socket effects:** a rig socket can carry a looping effect (chain-test's cable sparks).
- **Camera punch:** the camera kicks its zoom by `Fx.punch`.
- **Playground:** Click → "Effect: …" plays any effect where you click.

**Left for T4.4:** shaders over an effect's own drawing (goo-blob's metaball, dissolve-burst, bleed-fog's fog, heat-haze's refraction, outlines). Those effects play without them for now (they look plainer than in PixiJS).

**Checked:** all 13 effects play in the playground (the blast ring, the halftone explosion's disc and sparks, the ink splat's splats and drips, the picture burst's leaves and blots, the spark spray's ribbon, smoke, goo, fog); print-hit posterizes and halftones the screen for a moment; the Gjallarhorn's rockets trail tails and smoke; the Bomb: tap 1, half 3, full 26 at the peak (with bomblets). Bullet stress: step ~3.3 ms.

**Next:** T4.4, shaders.

## T4.4: shaders (2026-11-19)

**What changed**

- **Shaders over an effect's own drawing:** an effect with shader layers draws inside **one CanvasGroup** running `fx/group_effect.gdshader`, which has a stage for each JS effect shader (displace, metaball, fog, bleed, dissolve, halftone, posterize, outline), switched on in the JS order. The effect's layers set each stage's settings, and its progress drives them over time. **Why one shader:** nested CanvasGroups (one per shader) and mipmap blurs both draw white boxes in the Compatibility renderer, so the stages share a group, and the blur is a hand-written disc. Shared helpers live in `fx/fx_common.gdshaderinc`.
  - goo-blob: a metaball (blurred, cut and outlined), as in PixiJS.
  - dissolve-burst: a noise dissolve with a glowing edge.
  - bleed-fog: fog and an ink bleed.
  - heat-haze: `fx/refract.gdshader`, a material on its particles that warps the screen behind them.
- **Blast splat:** a new preset, `halftone-splat`: a gooey blob cut into halftone dots (big in the middle, small at the edge).
- **Depth fog:** `AtmosphereDef` (`defs/`, set as `Room.atmosphere`; empty uses the JS defaults). It tints each Parallax2D layer by its depth through `fx/depth.gdshader`: fog colour, amount, grey and darken (the JS depth curve), plus an optional pattern fill. A layer's depth comes from its `depth` meta, or else from its scroll speed (0.6 → 12, the JS "background far").

**What to try**

- Throw bombs in the test room: each blast leaves a yellow-to-colour halftone blob as well as its ring and ink.
- In the playground, set Click to Effect: goo-blob, dissolve-burst, bleed-fog or heat-haze, then click.
- The test room's hill (Decor) is now fogged back toward the sky colour.

**Checked:** in the playground, goo is a green blob, dissolve a pink disc eaten by noise, the splat yellow with dotted edges, and heat-haze warps faintly; effects that own a group clean it up when they end (5 running, then the 2 looping ones). The depth tint on the test room's hill works. **Not confirmed:** the pattern fill (`pattern` > 0) made no visible difference on the hill in a screenshot, so check it by eye. 19 tests pass. Bullet stress: ~10 ms per frame, step ~3 ms at 1,900 bullets. Bomb full peak: 27 shots.

**Next:** stop for Chris to play T4.

## T4 summary: looks

T4.1 art, T4.2 rigs (the player and midboss use them), T4.3 the effects engine (13 effects, screen shaders, tails and smoke, plus the full-charge split fix and its test), T4.4 shaders (effect shaders, the blast splat, depth fog). **Left for later:** rig path chains, IK, parts breaking off, and rough outlines on sprites; backdrops beyond the 8 in use (T5); the test room's backdrop still sits at z 0 (it moves to the room layout in T5).

**Next:** T5, rooms and the world, when Chris says go.

## T5.1: the rooms come across (2026-11-19)

**What changed**

- **All 21 JS scenes are rooms now:** `rooms/world/<id>.tscn` (snake_case file names; the room's `id` keeps the JS id). `content/world.tres` is a new `WorldDef`: the picker order and map positions from `world.json`, the start room, and all 36 exit links. The importer is `tools/room_import.gd` (`tools/import.tscn -- rooms [ids]`). Its building blocks are in `tools/rooms.gd` (`RoomTools`: new room, layer, shape, decor, entrance, exit, zoom zone, enemy, save), so the world plugin can use them later.
- **How a room is laid out:**
  - `Backdrop`: the room's colour, plus the big picture that pans across its spare as you cross the room (draw.js).
  - `Layers`: one **`DepthLayer`** per JS layer and depth (bg-far … fg-near).
  - `Pieces`: entrances, exits (doors drawn as frames, edge exits as faint bands), zoom zones.
  - `Enemies`.
  - `Play`: an instance of the new **`game/play.tscn`** (Combat, the player, shots, effects, camera, HUD, halftone). Every room carries it, so **any room plays on its own** (F6, or Cmd+B on a Mac).
- **Depth works like the JS:** each frame the Room scales every DepthLayer about the camera, `k = D / (D + z)` with `D = view / 2.7`, so far layers shrink and lag and near ones grow and lead, also while a zoom zone changes the view. Decor layers' depth is × `Tune.parallax` (6, the JS default). Solid layers keep their true depth. In the editor every layer shows at its true size and place. **Deliberate difference:** the plan said Parallax2D; it only scrolls and can't scale with perspective, so I made DepthLayer instead.
- **Shapes:** each JS shape is a `RoomShape` (a Polygon2D). The play layer's shapes get the 3-screen-pixel black outline. Solid ones (play, bg-terrain, fg-terrain) become collision when the room loads, at their true place. The depth tint comes from the room's `AtmosphereDef` (fog, darken, grey from the scene). `rough` shapes keep the outline the JS baked; their settings stay on as metadata. All 679 shapes came across, none split or dropped.
- **Decor sprites** sit on their layers at the JS size (`scale ÷ drawnAt`). The 5 backdrops the rooms use that T4.1 hadn't copied (`art3/7/11/12/15`) are in `img/backdrops/` now.
- **Fix for the move:** Combat and rigs found the room as their parent; now they use `Room.current()`, because they sit inside the play kit.

**What to try:** open any room in `rooms/world/` and play it with F6 (Cmd+B on a Mac). Good ones: `brute_outpost` (the picture backdrop), `depth_test` (decor at every depth, with fog), `mortal_combat` (45 enemies), `the_descent` and `hot_hot_heat` (big rough-edged rooms). The player starts at the room's first entrance.

**Not yet:** exits don't take you anywhere (T5.2); NPCs and the things in test-room (chain-test, switch, hazard, NPC) come in T5.3; the zone atmosphere (depth-test's dark pocket) comes in T5.2.

**Checked:** screenshots of canyon, brute-outpost, the-descent, hot-hot-heat and depth-test; a 300-frame fight in mortal-combat (51 enemies, ~8 ms per frame). 19 tests pass. Bomb full peak: 26.

**Next:** T5.2, travel.

## T5.2: travel (2026-11-19)

**What changed**

- **`Rooms`** (a new autoload, `game/rooms.gd`; port of the JS loadScene, game.js `go`, interact.js):
  - Standing in an exit shows the **"E Enter" / "E Go" prompt**, a fixed size on screen: above a door, or above you for an edge exit. It fades in over 0.2 s and out over 0.1 s.
  - **Use** (the new `use` action: E, pad LB) goes: fade out (0.18 s), load the room, put you at the entrance the exit names (else the room's first, facing its way), fade in (0.25 s). The world holds still while it fades.
  - Your health comes along to the next room; weapons, relics and Surge already lived in `Run`.
- **Saving where you are:** `Progress` now holds the room, the entrance you came in by, the rooms visited, flags and cleared enemies (the last two for T5.3). It saves on every room change, as the JS did. Dying and retrying puts you back at the entrance you came in by.
- **Main scene: `game/boot.tscn`.** It continues from the save, else starts at the world's start room. **Heads-up:** that's `canyon`, the first in the JS world order, as in the JS, but canyon (and flight-room, upper-canyon, mortal-combat, test-room, depth-test) has no exits. The 15 rooms that link up start from any of the others. Change `start` in `content/world.tres` to pick another, or use F8.
- **F8: every room** (a debug picker, • = visited): Enter goes there.
- **Zone air:** a zoom zone can carry an `atmosphere`. Inside it, the depth tint eases to it over 0.6 s and eases back out after (draw.js airOf). depth-test's pocket goes dark and grey. The importer builds it from the scene's air with the zone's on top.
- **New tests** (`tests/test_world.gd`): every room loads and has an entrance; all 36 exits lead to a room that has the named entrance and a way back; the depth scale; the air blend. 23 tests now.

**What to try:** run the game (F5, or Cmd+B on a Mac). Press F8 → `brute-outpost`, then walk through the doors and edge exits (E at each): brute-bar, secret-stash, death-canyon-1 and 2, undertown, the-hollow-earth, hot-hot-heat, the-descent, gold-coast, skyway, duncan-town (bedroom, garage), long-ermpty-rail. In depth-test, fly right into the dark pocket.

**Heads-up for the editor:** `project.godot` changed (the `Rooms` autoload, the `use` input, the main scene) while the editor was open. Use Project → Reload Current Project, or the editor may save its old copy over it.

**Checked:** a tour of all 36 exits (stand in it, press Use, arrive at the right entrance of the right room, with a way back): 36/36, 15 rooms visited; the prompt over a door; depth-test's pocket; F8 to skyway saves room, entrance and visited.

**Next:** T5.3, NPCs, dialogue, things and what stays dead.

## T5.3: NPCs, talking, things, and what stays dead (2026-11-19)

**What changed**

- **NPCs** (`Npc`, a room piece; the JS scenes' `npcs`): drawn as the JS placeholder (a body and a head in their colour). Within 70 the prompt says "Talk". All 37 came across.
- **The talk box** (`ui/talk_box.gd`; redone 2026-11-24 as a full talk screen):
  - A halftone backdrop over the whole screen (`fx/halftone_gradient.gdshader` with `screen_space` on, so the dots stay still). Its colours, dot size and the bar's alpha are exports on `TalkBox`.
  - Only the NPC's drawing (`Npc.portrait`), full screen height × `portrait_scale` (default 1), aspect kept, placed by `portrait_align`: `center`, `bottom_left` or `bottom_right` (bottom edge on the screen bottom). No player portrait. No portrait: just the name and line over the backdrop.
  - On open the drawing fades in and settles from 1.08× to 1× round its anchor (bottom centre / left / right), eased out over 0.35 s; the backdrop and bar fade in with it.
  - A full-width, 0.7-alpha black bar along the bottom, over the drawing, as tall as the text plus padding. The name (18) is centred above the line (26), with the ▸ hint.
  - Town's NPCs are now Merchant (centre), Heavy Momma (bottom left) and Wanda (bottom right), drawn from `img/npc/` (imported with mipmaps). `Npc.build` is gone (`ThingDef.build` stays, but the talk box ignores it).
  - E shows the next line, past the last it closes; Escape closes.
  - The world holds still while it's open, and talking sets `talked:<room>:<id>` in Progress's flags.
- **Things** (`ThingDef` in `content/things/`, made by `tools/import.tscn -- things` from the JS entities with template ambient, scenery, hazard or npc; placed as a `Thing`; port of things.js):
  - Each has its rig, which looks at you.
  - Things can also have a prompt, dialogue, states (pose plus effect), triggers (use, hit by your shots, you coming near or going away, a timer; the first that fits fires) and a damage zone (round itself or a socket).
  - In test-room: the **test NPC** talks; the **switch** flips on (sparks) and off with E or a shot; the **hazard**'s swinging ball hurts; **chain-test**'s cables hang.
  - Your shots stop at things with a hit trigger.
- **Enemies that stay dead:** an enemy placed with `once` is remembered by its room when killed (Progress.cleared, by node name), and isn't there next time. No JS scene uses `once` yet; a test checks it.
- **Use is handled in one place** (Rooms reads it once per physics step), so one press does one thing: the press that closes the talk box doesn't open it again.

**What to try:**

- F8 → test-room: talk to the yellow NPC at the left, pull the blue switch (E) and shoot it, touch the red spiked ball.
- F8 → canyon, go to the far right: Stray has three lines.
- brute-bar's barkeep has the big portrait.

**Checked:** the test NPC conversation (opens, 2 lines, closes, world still and then moving again, flag set); switch on by E and off by a shot; the hazard took 1 health; Stray in canyon; the exit tour again after re-importing every room (36/36); a test for `once` enemies. 24 tests pass. Bomb full peak: 27.

**Not done (no JS data uses them yet):** "found items remembered" (no items are placed in the JS scenes; `Progress.cleared` and `keyholes` are ready for them); weak-spot hit circles on rigs (a thing's shots use one `hit_radius`).

## T5 summary: rooms and the world

All 21 JS scenes are rooms in `rooms/world/`, made by `tools/import.tscn -- rooms` (with `things`), with the JS perspective depth, the backdrops, decor, solids, NPCs, things and enemies. `content/world.tres` holds the order, map positions and every exit link. Travel works through all 36 exits; Progress saves where you are, what you've talked to and what stays dead; the main scene continues from the save. **Room editing happens in Godot from here:** each room scene carries the play kit, so it plays on its own (F6, or Cmd+B on a Mac); `RoomTools` in `tools/rooms.gd` builds rooms in code for the world plugin. Done-when check: all 15 linked rooms are travelled from `brute-outpost` through every exit and back, and the 6 rooms with no exits (canyon among them) load from F8.

**Heads-up:** after re-running the room import, a room's scene is rebuilt from the JS. Once you start editing rooms in Godot, don't re-import them (or import only the ids you want).

**Next:** T6, tools, when Chris says go.

## T6.1: the P screen (2026-11-19)

**What changed:** **P pauses** and shows the debug screen (the new autoload `Pause`, `ui/pause_screen.gd`; it replaces the JS debug panel's loadout and relic sections). P again (or Resume) carries on. Changes apply at once:

- **Loadout:** tick the primaries and specials you carry, up to `Tune.primaries_max` / `specials_max` (the rest grey out when a slot is full; each slot keeps at least one), and pick the heavy.
- **Relics:** − / + per relic (0 to 9 copies), "None" clears them; hover a relic for its caption.
- **You:** level − / + (sets max health and fills it), health with Fill, "Can't be hurt".
- **Respawn** (back to the entrance you came in by), **Save**, **New game** (asks once on the button, then clears the save and starts at the start room).
- It won't open over the death screen, a conversation, a room change or the F8 list.

**Checked:** P opens and pauses; adding Gatling, two Ricochet and level 4 applied (8/8 health); P closes and unpauses. 24 tests pass.

**Next:** T6.2, the world editor.

## T6.2: the world editor (2026-11-19)

**What changed:** a new editor plugin, `addons/world_editor`, adds a **World** tab next to 2D / Script / AssetLib. It's the JS world map as a node graph:

- **Every room is a node** at its place on the map, its box sized like the room (× 0.1, as in the JS map). Its **entrances are ports on the left** (teal) and its **exits are ports on the right** (cream for doors, pink for edge exits). Each wire is where an exit leads.
- **Drag** a room to move it on the map.
- **Drag from an exit to an entrance** to lead it there. **Drag a wire off its entrance** to cut it: the exit then leads nowhere.
- **Passage:** select two rooms (Cmd-click the second), press Passage. Each room gets an exit on the side facing the other (an edge exit near the edge, else a door) and an arrival point just inside, facing in, wired both ways (the JS makePassage / placeEnd).
- **+exit / +entrance** on a room's title bar; **×** on a row removes that exit or entrance. Exits that led to a removed entrance go to the room's first.
- **New room:** type an id (lower case, words joined by -), press New room. It's made from **`rooms/room_template.tscn`** (2400 × 1200, a ceiling, a floor, an entrance "start"); edit the template to change what new rooms get.
- **Double-click a room** to open its scene in the 2D editor.
- **Save** writes the changed rooms and `content/world.tres` (order, positions, links rebuilt from the exits). A room that's **open in the editor is skipped** (close it, Save again), so the editor never saves its old copy over the new one. **Reload** drops unsaved changes.
- Room ids are taken from `WorldDef`; rooms whose exit names a room that doesn't exist show it in orange.
- `Room` is now a tool script so the editor can read rooms; it does nothing in the editor.

**Not in it (on purpose):** deleting a room (delete the .tscn and its line in world.tres by hand for now), resizing a room from the map (set `size` on the room), several world maps.

**What to try:** reload the project first (Project → Reload Current Project: `project.godot` enables the plugin). Then open the World tab:

- Make `test-cave`, put it right of canyon, select both, press Passage, then Save.
- Play canyon: an edge exit on the right leads to test-cave and back.
- Then delete `rooms/world/test_cave.tscn` and canyon's new exit, or use git to undo.

**Checked:** the view drawn outside the editor (21 rooms, 36 wires, at the JS map positions); Passage between two rooms adds a linked pair; new tests (`tests/test_world_editor.gd`): where passage ends go (edge exits, doors), the facing point, two new rooms with a passage surviving save and reload (in a scratch folder), room ids. 29 tests pass; the exit tour 36/36. **Not checked:** clicking around in the real editor (I can't drive it from here), so tell me what's off.

## T6 summary

The P screen (T6.1) and the world editor (T6.2). Left for later, as you asked: the playground's final form (spawn tool, A/B), the editor layout and feature profile, icons.

**Next:** T7 (builds and retiring the PixiJS repo), or more T6 once you've used Godot more.

## Bombs don't shake the screen (2026-11-19)

New switch `Tune.bomb_shake`, **off**: throwing a special, every blast (all bombs and bomb types, and the Gjallarhorn, Drill spears, Quake and Seeker drills too), the Flare's fire columns and the Missiles special no longer shake the screen. Kills, hits, getting hurt and effects with their own shake still do. Tick it in the Tune autoload's inspector to bring it back.

## T6.2b: the world editor, closer to the JS map (2026-11-19)

**What changed:** the World tab is no longer a node graph. It's the JS world map again:

- **Every room is a rectangle** at its place, at its real size (× 0.1), in its colour (its backdrop's background colour), with just its name. A name too long for its box sits above it.
- **Passages are curves** from box edge to box edge: teal with an arrow at each end for two-way, yellow for one-way, red for an exit to a room that doesn't exist.
- **Map:** drag a room to move it; click to select it; double-click to open its scene. Scroll or pinch to zoom; two-finger scroll, middle-drag or Space-drag to pan; F or "Frame all" to see everything.
- **All editing is in the side panel.**
  - With nothing selected: the world's counts and **New room** (from the template).
  - With a room selected:
    - its name, size, view and colour, and Open scene
    - **entrances**: rename one (exits that led to it follow), which way you face, ×, + Entrance
    - **exits**: Door or Edge (an edge exit snaps to the nearest edge), where it leads (room, then entrance), ×, + Exit
    - **Two-way passage** to any other room
- Save, Reload and the open-scene safety work as before.

**Checked:** the map and the panel drawn outside the editor; a new test for the panel's edits (renaming an entrance moves the exits that use it, door and edge, retargeting, size and colour). 30 tests pass.

- **Doors, exits and entrances on the map** (same day): inside each room's rectangle, doors are small cream frames (at least 7 × 12 on screen, centred on the real door), edge exits are pink bands, entrances are teal dots. A door or an arrival point away from the edge is joined to where its passage curve meets the box by a dotted line, as in the JS map.
- **Doors and entrances are selectable and movable** (same day): click a door, edge exit or entrance on the map to select it (a cream outline; its row in the panel is marked); drag to move it. A door goes anywhere inside its room, an edge exit slides along its edge, an entrance goes anywhere inside. Moving a door of a two-way passage brings its arrival point along, so you still arrive in front of it. Delete (or Backspace) removes the selected one. A click right on a door picks the door even when its arrival dot sits inside it; zoom in to grab the dot.

## Bomb only where it means the Bomb (2026-11-20)

The special slot stays "special" (the input action, `SpecialSlot`, `behaviours/specials/`); the specials are summons torn out of the Warp, and the Bomb is one of them. Generic code no longer says "bomb":

- `Tune.bomb_shake` is now **`Tune.blast_shake`**, moved from the Surge group to Combat (it covers every special and blast, not just bombs). Still off. If you'd ticked it in Tune's inspector, tick the new one.
- `Bullets`: comments call blast shots blast shots; a blast shot with no `look` still draws as the Bomb's blinking ball.
- `tests/test_charge_rules.gd`: `BOMB_MAX` → `CHARGES_MAX`.

Kept on purpose: the Bomb's own files and importer code, the 10 bomb types (`bomb_<type>`), and the Bomb as the starting special (`Progress.START_WEAPONS`, the play kit's special slot).

**Not checked:** tests not run here (no Godot in this shell); run the GdUnit suite once.

## W1: the spawner and the wave room (2026-11-20)

**What changed:**

- **`WaveDef`** (`defs/wave_def.gd`), **`WaveEntry`**, **`WaveElite`**, with the fields from the plan. All times count from the end of `quiet`. No `alive` curve means a straight ramp. The rules are static (`WaveDef.target_at`, `WaveDef.pick_from`, `WaveSpawner.spot_ok`, `edge_point`, `edge_mark`, `Enemy.hunt_home`), ready for W4's tests.
- **`WaveSpawner`** (`game/wave_spawner.gd`): starts when the room starts (after `quiet`), with `started`, `spawned(enemy)` and `finished` signals, plus `time`, `alive_count()`, `target`, `kills` and `restart()`. Each tear takes up to 12 tries round the view's edge (margin `Tune.wave_margin`, at least `Tune.wave_min_distance` from you, inside the room, out of solids). A crawler goes onto the nearest outline. A hopper drops from above the view, high enough to be far enough from you, else it comes from the side. Each tear's group is one kind: hoppers side by side, crawlers a body's length apart along the outline. Elites ignore the count.
- **The tear:** for `Tune.wave_tell` (0.6 s), a jagged ink slit (cream rim, pink core) opens on the screen edge facing the spot, with an ink spray thrown inward. The same slit, bigger, opens at the spot itself. Then a dissolve burst and an ink splat, and the enemies come out moving toward you. New Tune group **Waves**.
- **`Enemy.summon` is split** into `respawns` and `drops`. The midboss's summons turn both off; it now counts its own summons (`state.out`), so a midboss in a wave behaves as before. Wave enemies don't respawn (freed on death) but do drop.
- **New `Enemy.hunts`** (wave enemies): their home follows you, kept within 360 of you (under every brain's sight) and moving at 260/s. Without it, chasers, darters, swarmers and orbiters "go home" when they can't see you, so they'd sit offscreen where they spawned. Brainless ones (the heavy dummy) glide to that home themselves, so an elite dummy drifts in and parks near you.
- **Fixed:** the crawler and hopper brains looked for the room as Combat's parent. In kit rooms Combat sits inside `Play`, so those two did nothing in the JS rooms. They use `Room.current` now.
- **`rooms/world/wave_room.tscn`** (id `wave-room`, 3200 × 1400): ceiling, floor, a mound, a floating slab, a stalactite, the play kit, and a `WaveSpawner` under `Enemies` playing **`content/waves/starter.tres`**. That's a stand-in until W3: chasers 3, swarmers 3, drifters 1, darters 1 from 20 s, hoppers 1 and crawlers 1 from 30 s, `alive_max` 18, `ramp_time` 90 on an ease-in curve, heavy dummy at 60 s, endless. It sits in `rooms/world/` rather than `rooms/` because F8 and `Rooms.go` only load from there. It's in `world.tres` with no exits.
- **Death:** Retry in a room with a WaveSpawner keeps the primaries, specials and heavy, and the wave starts from 0. Relics, ink and scrap are cleared as before. Elsewhere Retry is unchanged.
- **F1 readout** gets a wave line (state, time, alive / target, kills) until W2's HUD.

**What to try:** F8 → wave-room. Watch for the slit on the screen edge before each arrival. F1 shows the count climbing. Kill things and pick up the ink. Hoppers and crawlers arrive from 30 s, the heavy dummy at 60 s. Die (or untick Tune → god), Retry: same loadout, wave at 0.

**Checked:** 31 tests pass (`test_world` now expects 22 rooms). A headless run of the wave room with god mode on, killing three enemies every 10 s: no errors. It started after 2 s, alive tracked the target (2 at 8 s, 12 at 68 s), every spawn was 420+ from the player when its tear opened, kills dropped ink, and the heavy dummy arrived at 60 s. Hopper-only and crawler-only runs: hoppers drop from above, side by side; crawlers land on the slab, the mound and the ceiling, spread along them. **Not checked:** how the tear looks and reads at speed (the headless run has no screen), and Retry by hand.

**Next:** W2 (wave HUD and the P screen's Wave section).

## Charge shards is the starting special (2026-11-20)

The play kit's special slot (`game/play.tscn`) and `Progress.START_WEAPONS` now start you with **Charge shards** instead of the Bomb, in every world room. The Bomb is still unlocked in existing saves and can be picked on the P screen. The hand-made `rooms/test_room.tscn` and `rooms/enemy_room.tscn` and the playground keep their own kits (still the Bomb).

## W1b: wave stragglers are recycled (2026-11-20)

A regular wave enemy that has been off screen for **`Tune.wave_recycle_after`** (5 s) and is further than **`Tune.wave_recycle_distance`** (900) from you is quietly removed: no kill, no drops, no kill count. That frees its place in the count, so the next tear brings a fresh one near the view, and `alive_max` means roughly "how many are on you". Elites (the heavy dummy, the midboss) are never recycled. `wave_recycle_after` 0 turns it off. The F1 wave line shows how many were recycled. The rule is static (`WaveSpawner.should_recycle`) for W4's tests.

**Checked:** a headless run with it set to trigger fast (1 s, 300): removed enemies leave `Combat.enemies` with no kill events or pickups, and the spawner refills to the target (132 alive at 70 s on your edited starter wave, no errors). 31 tests pass.

## H1: heavies as behaviours (2026-11-20)

**What changed:**

- **`HeavyBehaviour`** (`defs/heavy_behaviour.gd`): a heavy's own code, like `WeaponBehaviour` and `SpecialBehaviour`: `strike(slot, h, st)` on the press, `tick(slot, h, st, delta)` every step (for strikes that last: the ram's dash, the slam's ring), `draw(canvas, slot, h, st)`. `st` is the heavy's own state in the slot, emptied when you pick another heavy.
- **`HeavyDef`** keeps what every heavy shares: `name`, **`color`** (new; the Punch's cream), `behaviour`, `cooldown`, `damage`, `knock`, `shake`, `hitstop`, and the Block group. `anim`, `lunge`, `reach`, `half_height`, `reflect_reach` and `reflect_damage` moved to the Punch's behaviour.
- **`PunchBehaviour`** (`behaviours/heavies/punch.gd`) with the same numbers; its box is a static `PunchBehaviour.reaches()` for H3. `content/heavies/punch.tres` carries it; `JsonImport._heavy` fills it from `punch.json` (and warns for heavies with no behaviour yet).
- **`HeavySlot`** now does only the shared part: the L key (Use first), the cooldown, the block, `Events.heavy`, the guard arc, plus helpers for the behaviours: `hit(e, dir, h)` (the heavy's damage, knock, shake, hitstop) and `reflect(reach, damage)`. `strike()` is public (a press without input; the tests use it).
- **`Player.dash(time, velocity)`**: overrides movement for `time` (as the JS `dash` / `dashVx` / `dashVy`); does nothing while `fixed` (the playground); walls and the room's bounds still stop it. `dashing()` says whether one is running. Nothing calls it yet (the ram and uppercut in H2).

**What to try:** the Punch should play exactly as before: tap L next to a dummy (lunge, hit, hitstop), punch a turret's shot back, hold L to block (half speed, shots bounce back). Swap heavies on the P screen still works (only the Punch exists until H2).

**Checked:** new `tests/test_heavies.gd`: the Punch's numbers are unchanged, its box, a punch takes a dummy from 30 to 25.5 (at level 1's damage) with hitstop and the 14 lunge, a punch reflects a shot, the block reflects one for 1, and a dash moves the player but not a fixed one. 36 tests pass. **Not checked:** by hand (the feel).

**Next:** H2, the five heavies.

## H2: the five heavies (2026-11-20)

**What changed:**

- **Five new behaviours** in `behaviours/heavies/`, ported from `heavies.js` with their drawings:
  - **Swipe** (`swipe.gd`, pink): hits within 105 in front, ±90 tall, each enemy pushed straight away from you; cuts enemy shots within 70 of a point 45 ahead; alternates up and down; three claw arcs. Cooldown 0.32.
  - **Long swipe** (`long_swipe.gd`, light pink): a 210 × ±48 box; cuts shots in it; flat crescents sweeping down (alternating). Cooldown 0.34.
  - **Ram** (`ram.gd`, orange): a dash at 1100 for 0.16 s, keeping 30% of your vertical speed (`Player.dash`); hits each enemy it touches once (radius 26 around a point 12 ahead), knock 700; reflects shots within 40 while dashing; sparks behind; a shoulder wedge and speed lines. Cooldown 0.6.
  - **Uppercut** (`uppercut.gd`, green): a hop (0.09 s, 120 forward, 520 up); hits a box 100 in front, 150 up, 50 down, and launches enemies upward (knock 820); cuts shots in that box; a tall crescent. Cooldown 0.45.
  - **Shockwave** (`slam.gd`, blue): a ring grows from where you were to 170 over 0.28 s, hitting each enemy once as it passes (pushed straight away from the centre) and wiping enemy shots inside it; a thump of shake (4) at the start; two rings. Cooldown 0.8.
- Each shape is a static function (`reaches`, `touches`, `ring_radius`) ready for H3.
- **Imported:** `JsonImport.HEAVIES` lists all six; `tools/import.tscn -- heavies` writes `content/heavies/<id>.tres` (punch re-imported, same numbers). The importer now falls back to `../zzztheblackwarp` when `../theblackwarp` isn't there.
- **Proc:** new `HeavyDef.proc` (1.5 for all six), carried on every heavy hit like a weapon's.
- **Shake:** the heavies' own shake goes through `add_shake` (capped by `shake_max`), not behind `Tune.blast_shake`.
- **`HeavySlot.cut_shots(inside, color)`**: a helper for strikes that cut enemy shots.
- **P screen:** the heavy picker is now **at the top of the loadout**, before primaries and specials, listing all six in the JS order (`HeavyDef.paths()`: `HeavyDef.ORDER`, then any other files by name).
- **Playground:** the player has a `HeavySlot` (Punch to start), and the Loadout panel has a Heavy picker at the top. The playground player is `fixed`, so the ram and uppercut strike without moving.

**What to try:** F8 → wave-room, P → pick each heavy, tap L into the wave. Compare with the JS: the ram's charge into a group, the uppercut launching, the Shockwave clearing shots, the swipe's alternating claws. Hold L on any of them: they all block.

**Checked:** 40 tests pass (new: every heavy loads in order with a behaviour, blocks and has proc 1.5; each hits a dummy in front exactly once; the ram and uppercut move the player; the swipe cuts a shot). A headless run of the wave room striking with each heavy in turn: no errors, every heavy landed hits, the ram and uppercut moved the player. **Not checked:** the drawings and feel by eye, and the playground's picker by hand.

**Heads-up:** `tools/playground/playground.tscn` was changed on disk (the HeavySlot node). If it was open in the editor, reload it before saving.

**Next:** H3, the tests.

## WS0: the spike (2026-11-20)

Three throwaway checks for the Workshop, in `addons/workshop_spike/` (a **Spike** main-screen tab) and `tools/workshop_spike/`. The plugin is **not enabled** in `project.godot`: turn it on in Project Settings → Plugins → "Workshop spike", and off again after. The only change outside the spike folders is the editor guard in `game/fx.gd` (the FEEL layer skips `Combat.current` / `Tune` when `Engine.is_editor_hint()`); in the game that line does what it did before.

**Results** (from a headless editor run with the plugin on: `WORKSHOP_SPIKE_CHECK=1 Godot --headless -e`, which drives the tab and prints `SPIKE:` lines):

1. **The link: works.** `play_custom_scene("res://tools/workshop_spike/live.tscn")` launched the scene; it sent `spike:hello ["macOS", "macOS"]`; the tab's `ping` came back as `pong` with a 37 ms round trip (the first one, while the game was still starting), and `spawn` came back as `spawned [1]`. Messages are `spike:<name>` both ways (`EditorDebuggerPlugin._capture` on the editor side, `EngineDebugger.register_message_capture("spike", …)` in the game; both ends trim the prefix, so either form works). **Not checked:** that it runs *embedded* in the Game view. Headless, the game opened in its own window. Whether it embeds depends on the Game tab's "Embed game on next play" toggle.
2. **Effects in the editor: work.** A `@tool` subclass of `Fx` (`tools/workshop_spike/fx_preview.gd`) runs in a `SubViewport` in the tab. `spark-spray` loops on a host circling the centre (16 particles live), and `halftone-explosion` replays every 1.4 s and builds its `CanvasGroup` with the halftone stage (one group, one owned instance). Its FEEL layer (shake, hitstop) passed through the guard: 0 errors. The preview stops while the tab is hidden. **Found:** `Fx` isn't `@tool`, so the editor never runs its static initialiser and `Fx.DOT` was null (10,000 `rp_texture is null` errors per run). The spike builds it in its own `_ready`. **Not checked:** what the shader effects look like on screen (headless has no renderer).
3. **The inspector: looks like it works.** `ClassDB.can_instantiate("EditorInspector")` is true, and `EditorInspector.edit(load("res://content/enemies/chaser.tres"))` ran without errors inside the tab. **Not checked:** that it draws its fields, that an edit marks the file unsaved, or that Ctrl+Z undoes it. The fallback button ("Main Inspector dock") calls `EditorInterface.edit_resource`.

**What to try** (Spike tab, plugin on):
- **Column 1:** Run Live. Does it appear embedded in the Game view (Show Game view jumps there), or float? Then Ping (the log shows the round trip and the game's frame time) and Spawn (a red dot appears in the game).
- **Column 2:** spark-spray and halftone-explosion over Ink and over Cream. Does the halftone cut-out show? It should look like it does in the game.
- **Column 3:** Embedded EditorInspector. Does it show chaser's fields? Change one, check Ctrl+Z, then **put it back**, because saving the editor would write `chaser.tres`.

**The plan:** it **stands (option C)**, unless the Game view won't embed on macOS (then Live floats beside the editor, and the link works the same way) or the embedded inspector misbehaves (then the main dock). Two changes for WS1/WS3:
- `Fx` needs its `DOT` created lazily (a `static func dot()`), or `fx.gd` goes `@tool`. Lazy is safer: making it `@tool` would run every `Fx` in an open room scene inside the editor.
- A `@tool` subclass of a game script must call `super()` in `_ready`. Godot 4 doesn't chain these callbacks.

**Checked:** 40 tests pass. `project.godot` and `chaser.tres` are unchanged.

**Next:** Chris checks the three by eye. Then WS1, the shell.

## WS1: the shell (2026-11-20)

**What changed:**

- **`addons/workshop/`**: the **Workshop** main-screen tab. **Turn it on** in Project Settings → Plugins ("Workshop"); I didn't touch `project.godot` because the editor was open. Turn "Workshop spike" off at the same time; `addons/workshop_spike/` and `tools/workshop_spike/` can be deleted once it's off (WS2 does it if you haven't).
  - **Library** (left): a section each for Weapons, Projectiles, Heavies, Enemies, Rigs, Effects, Statuses, Relics, Waves and **Things** (added so every content file shows; `world.tres` stays the World tab's). Each section collapses (click its heading) and shows its count. The **filter** matches every word in the file name (case, `-` and `_` ignored) and opens the sections that match.
  - **Workspace** (middle): open items as tabs. A single click previews in the one preview tab (dim icon), a double click on the item or its tab keeps it (yellow icon), and so does an edit. The workspace is empty per kind for now: a heading, the path, Show in FileSystem (and Open scene for rigs), and a line on what's coming in which milestone.
  - **Inspector** (right): Godot's `EditorInspector` on the item's `.tres`. An edit marks the tab `*` and enables **Save** (writes that `.tres`). The arrow button opens it in the main Inspector dock instead. Rigs show "Edited in its scene".
  - **Bar**: **Live** (yellow) launches `tools/workshop/live.tscn`; Stop; **Ping** (round trip, Live's frame time and fps); reload the Library.
  - **Remembered per project** (editor project metadata, not a project file): column widths, collapsed sections, open tabs and the active one.
  - Our own line icons (`icons.gd`: SVG drawn at the editor's scale) for the kinds and our buttons.
- **`WorkshopLibrary`** (`addons/workshop/library.gd`): the kinds, the scan, the filter and the preview-tab rule as static functions.
- **`tools/workshop/live.tscn`**: Live, still tiny. It answers `workshop:ping` and shows what the tab has open (`workshop:open`). WS2 grows it out of the playground.

**What to try:** open the Workshop tab. Click through the Library (one preview tab is reused), double-click a couple of items (they stay), edit a number on an enemy (the tab pins and gets `*`; Save, or Ctrl+Z and close it). Collapse some sections, drag the column borders, and restart the editor: they should come back. Press Live, then Ping.

**Checked:** new `tests/test_workshop.gd`: every `.tres` under `content/` (but `world.tres`) and every rig is in the Library, the filter, and the preview-tab rule. 46 tests pass. A headless editor on a **scratch copy** of the project (so I didn't run a second editor on the open one) with the Workshop plugin on: loads with no errors, 10 sections and 147 items, two single clicks leave one preview tab, a double click pins, a rig shows "Edited in its scene", the inspector opens `chaser.tres`, the filter "spark" leaves one section with 2 items, Live launches and answers a ping (42.7 ms, the first one), and the open tabs are remembered. **Not checked:** the look, by eye.

**Heads-up:** the real project's class cache picks up `WorkshopLibrary` when the open editor next rescans. If the GdUnit panel reports "WorkshopLibrary not declared", click back into the editor once and run it again.

**Next:** WS2, the weapons bench.

**Fix (WS1, same day): clicking through the Library crashed Godot.** `EditorInspector` keeps a bare pointer to what it edits, not a reference. When the next item opened, nothing else held the previous `.tres`, so it was freed while the inspector still pointed at it (the log showed "disconnect … from TreeItem" just before the crash). The tab now holds the edited resource itself (`_held`) and clears the inspector on exit. Checked in a windowed editor on a scratch copy: chaser, then a weapon, then 40 items across every section, with no crash and no error. The headless runs never drew the inspector, so they missed this.

## WS2: the weapons bench (2026-11-20)

**What changed:**

- **Live** (`tools/workshop/live.tscn`, `WorkshopLive`) is now the bench. Lane A is on top and lane B below (B only with A/B). Each lane is a fixed player firing at its own row of dummies. A row comes back 0.6 s after its last dummy dies, and each round's time to kill is recorded. The numbers per lane are DPS over the last 3 s and overall, time to kill (last and average), rows, kills, damage, shots, and procs per relic (`BenchStats`). Saved weapon and projectile files reload within half a second. Clicking in Live places an enemy, a status or an effect, as the playground did. Run on its own (F6), it benches the Spread.
- **Weapon workspace** (`addons/workshop/weapon_bench.gd`):
  - **Live row:** Bench in Live (launches Live, or re-sends the setup), Reset, Surge, Pause, Speed (¼× to 2×).
  - **A/B:** B is either **a copy of this weapon** or another weapon of the same slot. *Make copy* writes `tools/workshop/scratch/<name>.b.tres` (gitignored; outside `content/`, so the game never sees it) and shows it in the inspector. Change B there and Save. *Edit A / Edit B* switches the inspector. *Keep B* writes B over the weapon and keeps its uid. *Drop B* deletes the copy.
  - **Dummy row:** enemy, count, wall or line, distance (default 450; the Shotgun can't reach 750).
  - **Firing:** auto-fire, release charge (specials), trajectory, what a click does in Live.
  - **Loadout** (folds away): heavy, other weapons carried by both lanes, relics with copies.
  - **Numbers:** A and B side by side, the better one in yellow, plus Live's frame time.
  - Every setting is remembered and goes to Live as soon as it changes.
- **Projectile workspace** (`projectile_shape.gd`): `look` drawn big, with its colour, hit radius and tail. Drag points, double-click an edge to add a point, right-click a point to remove it. Snap ½, Mirror (moves the partner point across the flight line) and a Spin preview. Start a shape (an arrow sized to its radius) or Clear it (back to a circle). Each change is one undo step and marks the tab unsaved.
- **The tab:** Save writes whatever the inspector shows (A, or B on the bench).
- **Game code (counters only):** `PrimarySlot.shots` and `SpecialSlot.shots`, and `HitSource.relic`, set by `RelicRunner` so relic hits can be counted per relic. Nothing reads them in the game.
- The spike's folders are deleted.

**What to try:** open the Spread → Bench in Live → A/B on → Make copy → change B's `count` or `arc` in the inspector → Save. Live reloads B within half a second; compare the numbers. Try the Heavy dummy ×5 as a line to make spread differences show. Open a projectile and drag its shape.

**Known limits:** relics fire from lane A's player (chains, waves and mines start there), so relic comparisons in A/B lean towards A. Enemies with brains chase lane A. B's projectiles are A's own files. "Two stack counts" isn't in: the game has no weapon stacks.

**Checked:** 53 tests pass (new: `test_bench_stats.gd`, `test_live_bench.gd` (the Spread kills rows, A/B runs two lanes), B-copy header tests). In a windowed editor on a scratch copy: the weapon opens the bench, Make copy → B inspected, B's count 7 saved while A's stays 5, Live in A/B sends both lanes' numbers (5 rows each in 12 s, time to kill 1.87 s against 1.87 s: the wall dies either way), a projectile's Start shape sets 4 points and marks it unsaved, undo clears it, and Drop B deletes the copy. No crash or script errors. **Not checked:** the look and feel by hand.

**Heads-up:** the Workshop's scripts changed under the open editor. Turn the plugin off and on (or restart the editor) before trying it.

**Next:** WS3, effects.

## WS3: effects (2026-11-20)

**What changed:**

- **Effect workspace** (`addons/workshop/effect_lab.gd`):
  - **Preview:** the effect loops in its own SubViewport (`fx_preview.gd`, a `@tool` Fx) at the game's zoom. The backdrop is Ink, Cream or any room in `rooms/world/`. The zoom kick (`punch`) and the flash show; shake and hitstop can't (no fight in the editor). Pause, Restart.
  - **Caller's settings:** power, count (−1: the layer's own), direction, radius (−1: its own), the caller's colour, a moving host and its speed, and how often it loops (0: its length + 0.4 s). Presets: As hit / Muzzle / Blast. Remembered per project.
  - **Timeline:** a track per layer, coloured by kind. The solid bar is when the layer acts; the faint tail is how long what it made lasts. Feel layers list shake, stop, punch and flash. A playhead follows the preview. **Drag a bar** to retime it (snaps to 0.01 s); **drag the white end** of a steady emitter or shader to change its duration. Each drag is one undo step. **Click a bar** to edit that layer in the inspector; **Effect** shows the whole effect again.
  - Edits (timeline or inspector) show in the preview at once, because it plays the loaded effect. Save writes the effect's `.tres`, even while a layer is in the inspector.
  - **Send to Live:** plays the *saved* file in Live, at lane A's row (`effect` message).
  - The Compatibility-renderer reminder sits under the timeline.
- **`EffectTimeline`** (`addons/workshop/effect_timeline.gd`): bars, tails, length and the drag rules as static functions.

**What to try:** open halftone-explosion. Drag the ring's bar later and watch the loop change. Click the shader track and change its `size` in the inspector. Try it over a room, with power 2, then As blast. Open spark-spray with Moving host on, and change the host speed.

**Checked:** 58 tests pass (new `test_effect_timeline.gd`, including that every effect file has a length). In a windowed editor on a scratch copy: four effects loop in the preview (halftone-explosion and bleed-fog build their CanvasGroup), a drag retimed a layer from 0.00 to 0.12 and marked the effect unsaved, undo put it back, a room backdrop loads and the effect is placed at its centre, and Save writes the effect while its layer is in the inspector. No crash. **Not checked:** dragging by hand, and the look.

**Heads-up:** turn the Workshop plugin off and on (or restart the editor) to pick up the new scripts.

**Next:** WS4, enemies.

## WS4: enemies (2026-11-20)

**What changed:**

- **Enemy workspace** (`addons/workshop/enemy_lab.gd`):
  - **Body** view: the radius ring, plus the bite ring (radius + `bite_reach`) for biters, over the rig at rest if the enemy has one (the midboss) or a disc in its colour. **Sight** view: the brain's sight ring, with the body and a player to scale. **Drag a ring** to change it (radius and bite snap to 0.5, sight to 10). Each drag is one undo step and marks the tab unsaved.
  - **In Live:** Spawn 1 / 5 / 20 ahead of lane A (launches Live first if it isn't running), Clear, and switches for Brains, Trace, Dummy rows and Auto-fire. **Every change to the enemy is sent to Live at once, saved or not** (ring drags and inspector edits): the spawned ones share the loaded def, so they change as you tune. Save when you like it.
  - **Trace** (drawn in Live): each spawned enemy's path, its sight ring (brighter, with a line to you, while it sees you), its brain state (`e.state`) and its tell.
  - **Use as the dummy row:** the bench's rows become this enemy, and the time to kill against the bench's weapon and loadout shows here.
  - **Send to wave:** adds it to the chosen wave's mix (weight 1, one undo step) and opens the wave so you can save it.
- **Live:** `spawn`, `clear` and `tune` messages; `rows`, `brains` and `trace` in setup; the lane players can't die.
- The view emits `edited` when the inspected resource changes.

**What to try:** open the chaser → Spawn 5 → untick Auto-fire. Drag its sight ring smaller or bigger, or change `speed` in the inspector, and watch the five change (the trace shows who sees you). Brains off freezes them. Use as the dummy row times kills against the bench's weapon.

**Not in:** an **elite toggle**. The game has no elite variant: a wave's elites are ordinary enemies that arrive at a set time and aren't recycled.

**Checked:** 59 tests pass (new: Live spawns 5 chasers, a tune reaches all of them, the trace fills, the player doesn't die, Clear frees them). In a windowed editor on a scratch copy: the chaser, crawler, turret, midboss (with its rig) and dummy open with the right rings, Spawn 5 launched Live and spawned them with a clean Live log, a sight drag to 900 marked the chaser unsaved, and Send to wave added the chaser to `starter` and opened it, unsaved. **Not checked:** dragging by hand, and watching the chasers by eye.

**Heads-up:** turn the Workshop plugin off and on to pick up the new scripts.

**Next:** WS5, typed rig data.

## WS5: typed rig data (2026-11-20)

**What changed:**

- **New resources** (`defs/`): `RigPose` (name, time, parts: `RigPartPose` with a switch per channel: x, y, rot, scale; plus the JS `order`, kept but unused), `RigMotion` (sine or noise, part, channel, amp, freq, phase; the JS `clock`, kept but unused), `RigAim` (part, target: player / heading / up, speed, its own limits or the part's, offset) and `RigSet` (name, options, default). Each has `from_dict()` for the JS / old form.
- **`Rig`** keeps `sets`, `motions`, `aims` and `poses` as typed arrays of those, readable and editable in the inspector. Same API (`set_pose`, `set_option`, `socket`).
- **The 7 rigs with data were converted** (`tools/rig_convert.tscn`, a one-off that keeps each scene's uid; run in a scratch copy and copied back). `player_rider` has none. `pon_rig` and `rig_check` aren't JS rigs. `RigImport` now builds the typed form.

**Checked:** `tests/data/rig_baseline.json` was recorded with the **old** code: every rig's parts, chains and sockets at rest, after half a second of motion, aims and chains, and partway through and after blending into each pose. `test_rig_data.gd` replays that with the new data and matches to 0.001, plus the typed fields on `chain_test`. 61 tests pass (on a scratch copy; the open editor still has to pick up the new classes).

**What to try:** open `rigs/chain_test.tscn`. The poses, motions, aims and sets are now resources in the inspector. Play a room with the player (beast boost flame), an NPC and the switch: they should move as before.

**Heads-up:** the 7 rig scenes changed on disk. If any is open in the editor, reload it before saving. `pon_rig` was open last time and didn't change.

## WS6: rigs (2026-11-20)

**What changed:**

- **Rig workspace** (`addons/workshop/rig_lab.gd`). Opening a rig opens its scene in the editor and comes back to the Workshop. **Every change goes through that open scene** with EditorUndoRedoManager: Ctrl+Z works, the scene tab shows unsaved, and the Workshop's Save saves the scene. Nothing writes the `.tscn`. If another scene becomes current, a banner offers to open the rig again and changes are refused until then.
  - **Canvas:** a copy of the rig, stepped by the workspace. Wheel to zoom, middle-drag to pan, Frame.
  - **Edit** (rest, or a pose picked in *Editing*): drag a part's **pivot** to move it and its **knob** to turn it (snaps to 0.5 and 1°). With a pose picked, the move or turn goes into the pose (the part is added to it if needed) and rest stays as it was. Drag the purple **aim wedge**'s ends to set its limits, and drag **sockets** and **chain ends**. Click a part's art to select it; the selected part shows in the inspector (its Follow / Limits / Art there).
  - **Layers:** the parts as a tree. Drag a part onto another to re-parent it, or onto empty space for no parent (never under itself). ↓ / → change the draw order (z). The eye hides a part here only; the pin locks it against the canvas.
  - **Poses:** a button per pose (Edit: edit it; Live: play it, with blending) and **Scrub** (blend between two poses with a slider). **Sets:** pick an option to see it.
  - **Live:** the rig runs: drag to move the host (looseness, chains), Wobble, aim at the mouse, Hit (flash), Tell (blink), play speed.
  - **Add:** a Part (a bar from the selected part's tip, in the rig's colour), a Chain, a Socket, an Aim (on the selected part, limits ±0.8), a Pose. **Remove** the selected part.
- **"+ Rig"** in the Workshop bar: names a new rig, writes `rigs/<name>.tscn` (a Rig with a body), opens it.
- **The tab's inspector** can now show nodes (it lets go of a node as the node leaves the tree), and Save on a rig saves its scene.
- `RigEdit` (`addons/workshop/rig_edit.gd`): the inverse of the rig's placing (canvas point → `rest`, angle → turn), the Layers order, ids, the loop check, and the new-rig scene, all tested.

**What to try (the done-when):** + Rig → "Tiny bot" → select body → Add Part (an arm) → Add Part again (a hand) → select body → Add Chain → select the arm → Add Aim → Add Pose twice → pick the second pose in Editing → turn the arm by its knob → Save. Then Live: drag it around, and press the pose buttons.

**Checked:** 67 tests pass (new `test_rig_edit.gd`, including the inverse against a real rig's placed parts). In a windowed editor on a scratch copy: chain_test opens through its scene (8 parts) and the Workshop stays in front; a new Tiny bot got three parts (body ← part ← part2), a chain, an aim and two poses. Turning the arm in pose2 put `rot 1.2` in that pose only; moving part2's pivot undid back to (20, 0) and redid. Save wrote the scene (3 parts, the chain, the aim, the poses). Reloaded from disk, the rig in pose2 turns the arm to 1.20. Live ran the chain. **Not checked:** dragging by hand, drag-and-drop in Layers by hand, and the look.

**Known limits:** the aim wedge moves when you let go, not while dragging. A new part's shape is a bar; reshape its Art polygon in the inspector (or the dock). Chain `wind` and `collide_ground` don't run in the canvas (the game's rig doesn't use `wind` either).

**Heads-up:** turn the Workshop plugin off and on to pick up the new scripts. Opening a rig in the Workshop opens its scene in the editor too.

**Next:** WS7, the fun pass.

## S1: sound plumbing (2026-11-20)

**Plan review first** (things in S that didn't match the code, and what I did):

- **Pon's pull-back** and **crit**: neither is in the game, so no sound for them yet.
- **Elite kill**: enemies didn't know they were elites. `Enemy.elite` is new; the wave spawner sets it.
- **Hurt** had no signal: `Events.player_hurt` is new (from `Combat.hurt_player`, when the hit doesn't kill). `Events.surge_ready` is new too (the meter fills).
- **Volumes saved with `Progress`** would be wiped by New game. They're in `user://settings.cfg` instead.
- **"Hitstop doesn't pause sound"** was already true: hitstop is `Combat.stop`, not `Engine.time_scale` or a pause. `Sfx` runs while the tree is paused, so menu sounds work.
- **Loops** (chainsaw, the special's charge) needed an API the plan didn't name: `Sfx.hold(key, id, on)`, called every frame. It stops when let go, or when the calls stop for 0.25 s (owner freed, room changed, paused).
- **M for mute**: M isn't bound (the heavy's "M" in AGENTS.md means the middle mouse button), so M is free.

**What changed:**

- **Buses** (`default_bus_layout.tres`): Master (a hard limiter at −1 dB) → SFX, Music (empty), UI.
- **`SoundDef`** (`defs/sound_def.gd`): `streams`, `volume_db`, `pitch_min`/`pitch_max`, `voices_max`, `gap`, `bus`, `positional`, `loop`, plus `duck` (from the S3 mix pass).
- **`Sfx` autoload** (`game/sfx.gd`): 24 positional + 8 flat voices. `play(id, at, pitch)`, `hold(...)`, `id_for("fire", weapon, &"fire")` (the weapon's own sound if there is one, else the fallback). With `voices_max` reached, a new play restarts the oldest of that sound. A play inside `gap` is dropped. A full pool takes the oldest voice that isn't a held loop.
- **From `Events`:** hit (status ticks stay quiet), kill / elite kill, full charge, boost, relic, hurt, death, heavy (`heavy_<strike>`), Surge ready / start / end, level up (`Progress.leveled`).
- **Called directly:** each primary's shot (the Gatling's pitch rises with spin), the chainsaw loop, the charge loop and the tap release, block start, reflect, flip, enemy shot, enemy tell (when a tell starts), midboss enrage, wave tear (at the tear, so you hear which side), ink, scrap, room travel, talk, P screen open / close / buttons.
- **P screen → You → Sound:** Effects, Music, Menus sliders and Mute (M).
- **Workshop:** Live plays sound (the autoload runs there too). The speaker button in the bar mutes Live, and the editor remembers it.

**Heads-up:** `project.godot` gained an `[audio]` section, the `Sfx` autoload and a `mute` action. If the editor was open, restart it (or check Project Settings shows them) before it saves `project.godot` again. Turn the Workshop plugin off and on.

**Next:** S2, the sounds.

## S2: the sounds (2026-11-20)

**What changed:**

- **43 placeholder sounds** (53 WAVs; some sounds have 2 or 3 versions so repeats don't sound the same) in `content/sounds/wav/`, one `SoundDef` each in `content/sounds/`. They're dry, synthy blips, thumps and noise sweeps. Nothing cartoony.
- **They come from a script, not a pack:** `tools/sfx_gen.py` (sfxr-style, Python stdlib only). Each sound is a recipe of layers (wave, pitch slide, envelope, filter, arpeggio). Run `python3 tools/sfx_gen.py` to rewrite the WAVs. It only writes `.tres` files that are missing, so inspector tuning survives (`--defs` rewrites them all). Loops carry a WAV `smpl` loop, which Godot's import picks up. No credits are needed (`content/sounds/` has no third-party files, so there's no `CREDITS.md`).
- **The set:** a fire sound for each primary (crystals, spread, shotgun, helix, boomerang, gatling, chainsaw loop) plus a fallback `fire`, the charge loop, release / full-charge release, a strike for each heavy plus a fallback `heavy`, block, reflect, boost, flip, hurt, death; hit, kill, elite kill, enemy shot, enemy tell, enrage, tear; ink, scrap, relic, level up, Surge ready / start / end; UI open / close / select, talk, travel.
- **Workshop Library:** a Sounds section, so a SoundDef opens in the tab's inspector.

**What to try:** play the wave room with a few primaries. Try P → Sound sliders, and M. Talk to an NPC, go through an exit, and fill and pop Surge. To swap a sound, drop a new WAV into the `.tres`'s `streams`.

**Not in:** blades have no sound (they orbit and never fire a shot). Specials share one release and one full-charge release; `release_<weapon>` isn't looked up yet.

**Next:** S3, the mix check.

## S3: mix check and tests (2026-11-20)

**The mix pass (headless, by numbers, not by ear):** I ran the wave room for 10 s with Crystals, Gatling, Shotgun and Spread together, a special on auto full charge, Surge on and god mode. Before the pass: 566 sounds, Crystals at about 17 a second and the Gatling at about 23, peaking at 14 of 32 voices. Changes:

- The rapid sounds are thinner and quieter: Crystals gap 0.07 s and −19 dB, Gatling 0.05 s and −21 dB, Spread 0.07 s, hit 0.04 s (3 voices), kill 0.05 s (3 voices), ink 0.05 s. Shotgun −12 dB, full-charge release −10 dB.
- **Hurt and Surge end always cut through:** they're the loudest (−4 / −3 dB, flat), and a new `SoundDef.duck` dips every other sound by 10 dB as they start. The dip fades back over 0.4 s for hurt and 0.6 s for Surge end.
- After the pass: 404 sounds in the same run, peaking at 12 voices. No errors.

The new mix numbers live in `tools/sfx_gen.py` and the S2 `.tres` files. The duck code went in with S1's `Sfx`.

**Tests** (`tests/test_sfx.gd`, 16): the gap, oldest and duck rules; `voices_max` caps what plays at once; a play inside `gap` is dropped; 2,000 hits in one frame make one sound; a full pool takes its oldest voice; positional and flat stay apart; hold loops until let go; an `Events` signal plays its sound; volumes save; every SoundDef has streams; every sound the code names exists; each primary (but blades) and heavy has its own sound. **82 tests pass.**

**Not checked:** listening. All of the above is counted, not heard. Chris: the S2 done-when (a Live session, a walk through a few rooms, three minutes of `swarm`) needs ears. Retune in the `.tres` files, or in the generator table and run it again.

**Next:** the plan's next step after S.

## M. Music tools and starter files

**M1, the three tools** (all in `~/Dev/music-tools/`: a Python 3.12 venv `.venv`, the cloned repos, music-skill's `.runtime` and `local-config.json`):
- **music-skill: yes.** Plugin installed. `brew install fluidsynth ffmpeg ffmpeg-full`, `bootstrap.py --system --ffmpeg $(brew --prefix ffmpeg-full)/bin/ffmpeg` (Surge XT 1.3.4 + 3,008 patches, about 660 MB); `studio.py doctor` passes, Ogg loops yes. What broke: Homebrew's plain `ffmpeg` has no libvorbis, so the loop Ogg needs `ffmpeg-full` (the plan should say so). **No sample banks fetched:** the starters are all Surge XT and the built-in 909, so `--only band` (GBs) wasn't needed; fetch it when a part needs a real instrument. Check: a 16-bar loop renders to `loop.ogg` with `LOOPSTART`/`LOOPLENGTH` and to layers, every loop check passing.
- **lmms-mcp: yes, with two fixes.** It isn't on PyPI (`pip install lmms-mcp` fails): installed from the repo with `pip install -e ~/Dev/music-tools/lmms-mcp`. On macOS it finds `/Applications/LMMS.app` (1.2.2), writes `.mmp` files that LMMS opens, and `render_project` renders (Carla plugin warnings, harmless). Some bundled presets are too old to load (`TripleOscillator/TranceLead`). Not yet added as an MCP server; to use it as tools: `claude mcp add lmms -e LMMS_PROJECTS_DIR=$PWD/audio_src/lmms -- ~/Dev/music-tools/.venv/bin/python -m lmms_mcp`. Its Python API works directly in the meantime.
- **PyTheory: yes.** Plugin installed, `pip install pytheory` in the venv. Check: four-chord progressions to MIDI (`audio_src/midi/m2_keys/`), one imported into LMMS through lmms-mcp and rendered.
- Install note: `/plugin` isn't available in this environment, so the plugins were installed outside the session.

**M2, key and tempo: D minor, 120 BPM** (Chris picked from three: D minor 120, A minor 128, E Dorian 110). Core progression Dm-Bb-F-C (i-VI-III-VII); 2 s a bar, so 16 bars = 32 s loops. Listen files: `audio_src/midi/m2_keys/*.wav` (local only). **To do (Chris):** add it to the design doc's sound section (the doc is in the Claude Project, out of reach here).

**M3, four starters.** Starters 1-3 are **one piece in three layers** ("Brooch in the Sewer"), not three pieces: music-skill's `loop.layers` renders each layer as its own loop with the same length and loop points, so they can stack and cut. 16 bars, Dm-Bb-F-C | Gm-Bb-C-A (the A turns back to Dm at the seam).
1. **Empty wreck** = layer `base`: drone (D octave held all 16 bars, Surge `inigo_kennedy/pads/pure_2`) and pad (`altenberg/pads/alone`, common tones held). -27.5 LUFS alone.
2. **Swarm room** = `+ swarm`: pulse (eighths stitching root/fifth/octave, `factory/sequences/sine_sequencer_1`, ping-pong echo) and bass (3+3+2, `bluelight/basses/bass_13`). -23.3 LUFS alone.
3. **Surge** = `+ surge`: lead (the two-bar "lasso" motif, high point D6 in bar 11, `a_liv/leads/novuo`), supersaw chords pumped by the kick (`factory/polysynths/japanese_unison`), 909 drums with a snare run into the seam. Full loop -14 LUFS.
4. **Keyhole glimpse** ("Scarlet Globe"): a 12 s one-shot, Eb(maj7) over a D/Ab swell, glitter keys in a hopscotch rhythm above the lead's range, ends hanging on an open D-A so it sits over the loop anywhere.
- Every review question is answered by a change or a decision in `song.json`. Seam: same tempo, every part carries over, all pitch classes after the seam sound before it, +1.35 dB jump. These are measurements, not listening.
- **Where:** sources `audio_src/projects/{wreck,keyhole}/` (`compose.py` writes `song.json`; `brief.md`, `association.json`). LMMS: `audio_src/lmms/1_empty_wreck.mmp`, `2_swarm_room`, `3_surge`, `4_keyhole` (parts as named, coloured tracks on stand-in LMMS synths, since LMMS 1.2 can't host Surge, plus a muted `render:` track with the real render to A/B). MIDI: `audio_src/midi/{wreck,keyhole}/` (one per part plus `all.mid`). Stems and layers as Ogg: `audio_src/stems/`. Prompts: `audio_src/prompts.md`. Renders and caches (`final/`, `r*/`, `cache/`, 1 GB) are gitignored; `studio.py render` rebuilds them.

**M4, the loop in the game.** `content/music/wreck_base.ogg` (layer `base`, import loop on, 120 BPM, 64 beats) is the `music` of **the-hollow-earth** (picked as the most cave-like; `../theblackwarp` isn't on this machine to check). `Room.music` → `Sfx.music()`: one player on the `Music` bus, so the P screen's music slider and M mute control it; the same stream keeps going across rooms, null stops it, `stop_all()` doesn't cut it. `tools/room_import.gd` now keeps a room's `music` when it rebuilds the room from the JS. Tests: `test_music_plays_on_its_bus_and_keeps_going_across_rooms`, `test_the_hollow_earth_has_the_wreck_loop_and_import_keeps_it`. **84 tests pass.**

**To try:**
- Open the four LMMS projects; for each starter, keep it, send it back for a variation ("darker", "half the notes"), or drop it. Unmute the `render:` track to hear the real sounds.
- Play into the-hollow-earth: the loop should be near-silent and seamless at 32 s; move the music slider; leave the room (other rooms have no music, so it stops).
- The base layer is quiet (-27.5 LUFS) by design; if it's too quiet in game, raise `music` volume in Godot, not the file.

**Chris's verdicts (2026-11-20):**
- **1 (empty wreck), 3 (surge), 4 (keyhole): kept.**
- **General game music = 1, with 3 fading in every so often, then out again.** (Not built yet: that's the feel pass's layering.)
- 3 is also the swarm room music; actual Surge doesn't switch music, the same track keeps playing.
- **2 (swarm room): redone from scratch as doom metal**, "Gondola over the Pit" (`audio_src/projects/doom/`). D minor, 120 BPM written but played in half time and slower, 16 bars, loops. Two drop-D guitars (`fsbs_direct` through the `high_gain` amp, drive 0.85 / 0.8, panned hard), five-string bass on the same riff an octave down (`bass_darkblack` through the bass amp), the `rusty` kit. Riff on the low D with the half step D-Eb and the Ab tritone (china hit); b rings Bb for two bars over a kick-one-bar, snare-the-next beat, steps down Bb-A-G-Eb, buckles into palm-muted 3+3+2 chugs, turns on A into the seam. No review questions, every check passes, seam clean (+1.67 dB). Banks fetched for it: `fsbs_direct`, `bass_darkblack`, `rusty` (config `~/Dev/music-tools/local-config.studio.json`). LMMS: `audio_src/lmms/2_swarm_room.mmp` (replaced; ZynAddSubFX Dist Guitar stand-ins, muted `render: loop` for the real sound). Not in the game yet.

**Music in the game (after M, Chris 2026-11-20):**
- **`MusicDef`** (`defs/music_def.gd`, files in `content/music/`): `stream` (a loop), `volume_db`, and optionally `swell`, a loop of the same length that fades in every so often: `gap_min`/`gap_max` (seconds between swells), `hold_min`/`hold_max` (seconds at full), `fade` (seconds in, and again out). `Room.music` is now a MusicDef; **empty means the general game music**, `content/music/game.tres`.
- **The game music** (`game.tres`): starter 1 (`wreck_base.ogg`) with starter 3 (`wreck_full.ogg`, the full surge version) as its swell: every 60-150 s it fades in over 8 s, holds 16-48 s, fades out. Both play locked together in an `AudioStreamSynchronized` and crossfade linearly, so the wreck's own drone and pad stay steady (the full loop contains them).
- **Doom** (`doom.tres`, starter 2) in **hot-hot-heat** and **the-descent**. The-hollow-earth's own music is gone (it plays the game music like every other room).
- The same MusicDef keeps playing across rooms (swell timer and all); a different one restarts from the top (no crossfade between pieces yet: feel pass). The playground and the Workshop's Live scene play the game music too (they're rooms); M mutes.
- Tests: the swell rule, a swell fades in after `swell_now()` and otherwise waits its gap, a room without music plays the game music, the rooms' music survives the importer, every MusicDef loops. **87 tests pass.** The Workshop Library has a Music section.

**To try:** walk through a few rooms: the wreck loop near silent, and now and then (a minute or two) the surge version swells in and back out. Too rare or too long: `gap_min`/`gap_max`/`hold_min`/`hold_max` in `content/music/game.tres` (Library > Music). Go into hot-hot-heat or the-descent for the doom loop. Levels: the wreck base is -27.5 LUFS, the surge and doom loops -14, so the swell and the doom rooms are much louder by design; `volume_db` per MusicDef if it's too much.

**Next:** Chris plays it and tunes the swell timing and levels. Not in M: layering and switching in game (feel pass).

## L1: what every legendary shares (2026-11-20)

- **`WeaponDef`**, new `Legendary` group: `legendary` (one copy at most), `caption` (the pickup line), `scrap_multiplier` (default 1). `WeaponDef.can_add` / `add_to` hold the one-copy rule; `Run.begin`, `Run.ensure`, the P screen picker and the Workshop's Live lanes all go through it. Ordinary weapons still stack.
- **Pickers:** a legendary's name is gold with its caption as the tooltip, in the P screen's primary list and the bench's "Carry with it" grid; the bench shows the name and caption in gold at the top when you open one.
- **Scrap:** `Combat.scrap_of(scrap, source)`: a kill by the weapon's own hit drops scrap × `scrap_multiplier`; a relic's kill, a status kill and ink are unchanged.
- **Harmless hits:** a shot with no damage and no blast now pushes (`Combat.push_enemy`): knockback and a small spark in the shot's colour, no flash, no `Events.hit` (so no procs, no Surge fill, no DPS count), and it's used up as a normal hit. Before, a zero-damage shot passed through doing nothing. (Damage-0 blast shots, like the bombs, still just blow on contact.)
- **Green burn:** `content/statuses/burn_green.tres` (a copy of burn, `#6cff5a`). Flames were hard-coded to `burn` and orange; now any status with `flames` on draws them in its `color` with `flame_tip` tips (burn looks as before).
- Tests: `tests/test_legendaries.gd` (one copy, stacking, Run, scrap ×2 incl. a real kill's drops, a zero-damage shot pushes the dummy without a hit, flash or damage). The test legendary is made in code (a Crystals copy), not a file, so there's nothing to delete. **95 tests pass.**

**To try:** nothing to see yet beyond burning enemies looking the same. **Next:** L2, the Scythe.

## L2: THE ??? SCYTHE (2026-11-20)

- **`content/weapons/scythe.tres`** with **`ScytheBehaviour`** (`behaviours/weapons/scythe.gd`). Hold: a sweep every `cooldown` (0.45 s, faster in Surge like any weapon), reach 170, ±70° (`half_arc` 1.22), damage 4, knock 300, `proc` 1.5; each enemy in the arc is hit once. Speed ×0.85 while held. `ScytheBehaviour.in_arc` is the static reach check (an enemy's radius counts for reach and angle).
- **Icicles:** each sweep fires the weapon's `on_fire` through the slot (`content/projectiles/icicle.tres`, 3 in a 0.25 fan, 900 speed, 0.7 s, damage 0, knock 220, a pale shard with a purple tail). Being damage 0 they use L1's harmless hit: a push and a sparkle, no damage, no procs.
- **Tentidrills:** a sweep that hits rolls `tentidrill_chance` (0.5). On success 2 lashes burst up from the ground under the nearest enemy hit (probing straight down up to `ground_search` 300, snapped to the outline with `Solids.nearest_edge`; no ground: 40 below it) and track it. Damage 3, proc ×0.5 (their own `HitSource`). Their reach is 200, **or further if the ground is further** (distance + 40), so they always go up through the enemy. The Tentacles lash maths now lives in static helpers on `TentaclesBehaviour` (`lash_points`, `lash_hits`, `draw_lash`), used by Tentacles, the Tentacle relic and the Scythe.
- **Look:** a purple crescent blade on a dark shaft, resting over the shoulder and swinging through the arc (alternating down and up); an additive glow round the blade and a purple trail of bands out to the reach on each sweep; purple sparks along the arc.
- **Sounds** (`tools/sfx_gen.py`, square-wave blips made from scratch): `fire_scythe` (a springy rising blip, plays per sweep through the slot), `scythe_tentidrill` (a rising arpeggio), `scythe_kill` (a two-note ding). Kills now look for `<weapon>_kill` before `kill`/`kill_elite` (`Sfx.kill_id`), so any weapon can have its own. `sfx_gen.py` takes sound ids to render only those (`python3 tools/sfx_gen.py fire_scythe scythe_kill`), so the others aren't rewritten.
- Tests: arc reach (inside, edge, below, behind, facing), a sweep hits a dummy and fires 3 harmless icicles. **97 tests pass.**

**To try:** P screen → primaries → THE ??? SCYTHE (gold). In the wave room's `mixed` wave: hold fire near a crowd. Watch for icicles pushing without damage numbers, tentidrills on roughly every other hitting sweep (they need an enemy hit; they come from the floor below it), and the ding on kills. Tune in the inspector: the behaviour's `reach`, `half_arc`, `tentidrill_chance`; `icicle.tres` `knock`. If the dings are too much in a swarm, lower `scythe_kill`'s `voices_max` / raise its `gap`.

**Next:** L3, the Frost Scepter.

## L3: THE FROST SCEPTER (2026-11-20)

- **`content/weapons/frost_scepter.tres`**: cooldown 0.14, `proc` 0.6, `scrap_multiplier` 2, firing **`frost_bolt.tres`** (speed 800, damage 1.2, radius 5, `inflicts [ice]`, a white-blue shot with a pale blue tail and little cold smoke puffs). `ice.tres` is unchanged (1 s frozen, 1.5 s guard).
- **One change from the plan:** the plan said "no behaviour", but a plain weapon draws nothing, so the staff needs one. **`StaffBehaviour`** (`behaviours/weapons/staff.gd`) fires exactly like a plain weapon (the slot's loop is now `PrimarySlot.plain_tick`, which the Staff calls), and only adds the look: a pale shaft from the hand to the muzzle, a turning ice crystal on top, glitter, and a mist puff on each shot. Any future "plain weapon with a held look" can use it.
- **Shatter:** any enemy that dies while frozen (`Enemy.frozen()`, by any weapon) bursts into ice shards and plays `ice_shatter` (`Combat.shatter`). A bolt freezes before it damages, so a killing bolt shatters too: the doubled scrap comes out of the burst.
- **Sounds:** `fire_frost_scepter` (a cold crackle, 2 variants), `ice_shatter` (a glassy break: bright noise and three inharmonic pings, 2 variants).
- Tests: a bolt freezes the dummy; a Scepter kill drops twice the scrap Crystals' does (ink unchanged). **98 tests pass** (one run had `test_every_heavy_hits_a_dummy_in_front_once` fail on the slam once; it passed alone and in two more full runs, so it's a timing flake in that test, not this change).

**To try:** pick it in the P screen (or the bench with Crystals as B, to compare scrap: the bench counts kills, the drops are on the floor). In `mixed`: enemies freeze in ice blocks and burst when killed. If freezing is too rare (the 1.5 s guard), give the Scepter its own ice status rather than editing `ice.tres`.

**Next:** L4, the Burning Mace.

## L4: THE BURNING MACE (2026-11-20)

- **`content/weapons/burning_mace.tres`** with **`MaceBehaviour`** (`behaviours/weapons/mace.gd`): hold for an overhead swing every `cooldown` (0.6 s). The blow lands 45% through the 0.24 s swing (`lands_at`): everything in the arc (reach 110, ±80°: `half_arc` 1.4) takes damage 9, knock 600, hitstop 0.05, screen shake 4 (a miss shakes 1), and catches **`burn_green`** (the `burns` field). `proc` 1.5. Speed ×0.8 while held or swinging. The arc check is now `WeaponBehaviour.in_arc` (shared by the Scythe and the Mace).
- **Green fire:** `burn_green` spreads like burn (`spread_within` 55), so a crowd catches; the flames on burning enemies are green (L1).
- **Look:** a black spiked iron head (green-rimmed spikes) on a dark wooden handle, resting over the shoulder; green flames lick up off the head all the time, a flame trail follows the head through the swing, green smoke and sparks trail it, green embers burst on each hit.
- **Sounds:** `fire_burning_mace` (a low whoosh at the start of each swing), `mace_hit` (a crunch and thump with a rumbling flame roar, once per landed swing that hits).
- Built as a primary. As a heavy instead, `land()` and the look would move into a `HeavyBehaviour`.
- Tests: arc reach (inside, edge, past, straight up, behind); a landed swing does 9 (× damage scale), sets green fire and hitstop. **100 tests pass.**

**To try:** in `mixed`, swing into a group: one hit should set a crowd alight in green as it spreads. Feel: `lands_at` (earlier = snappier), `anim`, `hitstop`, `hit_shake` on the behaviour.

**Next:** L5, the Honey Axe.

## L5: THE HONEY AXE (2026-11-20)

- **`content/weapons/honey_axe.tres`** with **`HoneyAxeBehaviour`** (`behaviours/weapons/honey_axe.gd`): cooldown 0.5, `limit` 1, throws **`honey_axe.tres`** (boomerang flight: `returns_after` 0.35, spin 18, damage 3, radius 10, pierce 6, an axe-head shape in honey yellow, a honey smoke trail). The axe fires through the slot's plain loop (`plain_tick`), so `fire_honey_axe` plays per throw.
- **Bees:** the behaviour listens to `Events.hit`; a hit whose source is the axe's own releases `bees_per_hit` (2) **`bee.tres`** (yellow, speed 380, wobbling: `wave` + `curl`, homing at 8 after 0.35 s, life 3, damage 0.6, pierce 0). They start just outside the enemy and fly out before turning back to sting (spawned inside it, they stung it on the next frame and were gone). Bee hits carry their own `HitSource` (proc 0.2), so **bees never make bees**; status ticks and relic hits don't either (`HoneyAxeBehaviour.makes_bees`).
- **Cap:** `bees_max` 24 out at once (`Bullets.count_from` on the bee source, red bees included); a hit past the cap releases only what fits (`bees_to_spawn`).
- **Big red bee:** each release rolls `red_bee_chance` (0.35); on success one of the two is **`red_bee.tres`** (radius 9, red with a red tail, damage 2.5, pierce 3, life 6, homing 5).
- **Look:** the held axe is a wobbling honey blob on a stubby handle, with a drip stretching off it; it vanishes while thrown. Falling honey drips (a new effect, `content/effects/honey-drip.tres`: one drop with gravity) come off the axe in flight, the held axe and each release. Bees are drawn on an overlay above the shots: body, black stripe and head, flickering wings; the red bee is big enough to see across the screen.
- **Sounds:** `fire_honey_axe` (a wet, wobbling whoosh), `bees` (a buzz loop, held while any bee is out: louder and a bit higher with more bees, via the new `Sfx.hold_gain`), `red_bee` (a low drone loop while a red bee is alive).
- Tests: an axe hit releases 2 bees, a sting or a status tick releases none, 40 hits stop at the cap of 24, `bees_to_spawn`. **103 tests pass.**

**To try:** in `mixed`: throw into a crowd; each enemy the axe passes through (out and back) lets out two bees, so a swarm fills up fast and the cap matters. Listen for the buzz swelling and the red-bee drone. Tune: `bees_max`, `bees_per_hit`, `red_bee_chance` on the behaviour; `bee.tres` `home_after` / `home_rate` (how quickly they turn back).

**Next:** L6, the tests.

## L6: tests; L built (2026-11-20)

`tests/test_legendaries.gd` now covers everything L6 asks for (24 tests):
- One copy each (a test legendary, the four real files, `Run.begin`/`ensure`); ordinary weapons still stack.
- `scrap_multiplier`: a weapon kill drops ×m scrap (a real kill's pickups counted), a relic kill, a status kill and a non-legendary kill don't, ink isn't multiplied; the Frost Scepter drops twice Crystals'.
- Harmless hits: a zero-damage shot and the real icicle push the dummy with no `Events.hit`, no flash, no damage.
- The arcs (`WeaponDef`-free static `in_arc`, with the Scythe's and the Mace's numbers): inside, at the edge, past, outside the angle, behind.
- Rolls, seeded, 20,000 tries: tentidrills 50% ±2% of hitting sweeps and never on a miss; red bees 35% ±2%. In play: 400 real sweeps bring tentidrills about half the time (±7%); 600 real releases include a red bee about 35% of the time (±6%).
- Bees: a sting or a status tick releases none; the cap of 24 holds over 40 hits.
- **108 tests pass.**

**L done when** still needs Chris: play each of the four in the `mixed` wave and write the tuning list here (too strong, too weak, too noisy). Things worth watching for that list:
- **Scythe:** reach 170 at proc 1.5 may out-class everything at range; the coin ding in a swarm (voices 2, gap 0.07).
- **Frost Scepter:** freezing is gated by ice's 1.5 s guard, so a long stream freezes in pulses; ×2 scrap may flood the level curve.
- **Burning Mace:** green fire spreads to the whole crowd quickly; 9 damage every 0.6 s plus burn may be the strongest single-target weapon.
- **Honey Axe:** with pierce 6 and the return pass, one throw can release up to 24 bees; the buzz loop's level.

**M5, six more pieces (Chris 2026-11-21: "2 ambient, eerie, 2 techno pop, 2 thrash metal"; all six kept).** Game loops like M3, each its own project in `audio_src/projects/` (`compose.py` → `song.json`, shared setup `_common.py`): Balloon over the Coral (`ambient_a`, C# pedal, 60 BPM, 64 s), The Gingerbread Pylon (`ambient_b`, music-box waltz over an Eb hum, 3/4 72 BPM, 60 s), Tulips through the Silt (`technopop_a`, A Lydian, 124 BPM, 62 s), Somersault on the Tundra (`technopop_b`, F minor, 128 BPM, 60 s), The Hare in the Hexagon (`thrash_a`, E, 192 BPM, 40 s), The Elephant in the Aquarium (`thrash_b`, drop D Phrygian, 168 BPM, 46 s). Ambient at -18 LUFS, the rest -14. Every render check passes, no review questions open (measured, not listening). Details and words per piece: `audio_src/prompts.md`.
- **Out:** `audio_src/stems/<piece>/` (loop.ogg + a stem per part), `audio_src/midi/<piece>/`, LMMS `audio_src/lmms/5_balloon_coral` … `10_elephant_aquarium.mmp` (stand-in sounds, muted `render: loop`). `audio_src/projects/_package.py <piece> <lmms name>` makes all three from a piece's `final/` render.
- **Not in the game yet:** no MusicDef or room for any of them.
- **Open from the measurements:** technopop_a's low end sits about 7 dB over the reference line (likely the kick); both thrash pieces are dark at the top.

**M6, six genre-mix drafts (Chris 2026-11-21: "mix the genres, start pop, transition to doom; start thrash, introduce sparkle pop; etc").** Each a loop that moves from one genre to another; the seam jumps back to the start on purpose. `audio_src/projects/mix_*`: pop → doom (`mix_pop_doom`), thrash → sparkle pop (`mix_thrash_sparkle`), ambient → techno pop (`mix_ambient_technopop`), techno pop → thrash (`mix_technopop_thrash`), doom → ambient (`mix_doom_ambient`), sparkle pop → eerie (`mix_sparkle_eerie`). Drafts only (no final render, stems or LMMS yet); details in `audio_src/prompts.md`.
- **M6 verdict and rework (Chris 2026-11-21):** `mix_thrash_sparkle` kept and finished (`lmms/11_magpie_spider_cabin.mmp`). The other five reworked toward his notes (darker, drum and bass, longer intros, builds before each change, heavier doom); first drafts kept beside them as `compose_v1.py`. See `audio_src/prompts.md`.
- **Reworks round 2 (Chris):** kept and finished: `mix_pop_doom`, `mix_doom_ambient` (lmms 12, 13). Changed: `mix_ambient_technopop` (arp out), `mix_technopop_thrash` (doom chords for the hook), the eerie half of `mix_sparkle_eerie` is now `projects/ravine/`.
- **All kept and finished:** 6 mixes: Magpie (11), Shadow on the Mesa (12), Giant Sleeps (13), Chalk at Dawn (14), Steamroller (15), The Ravine (16) in `audio_src/lmms/`, `stems/`, `midi/`. Not in the game yet.

## MW1: weapon sound sources (2026-11-21)

**The pipeline makes a real guitar:** the sampled drop-D guitars (`fsbs_direct`) through the `high_gain` amp, as in Gondola over the Pit. 14 sounds, all D minor 120, each its own small song in `audio_src/projects/weapons/` (`compose.py` → `<sound>/song.json`; `package.py [--render]` renders and packages). Every render check passes. What each one is: `projects/weapons/brief.md`.

| Sound | What | Length | Level |
|---|---|---|---|
| `primary_1`…`4` | palm-muted D5 chug, sub D on the beat, ticking hat; 8ths / 8th triplets / 16ths / 32nds | 1-bar loop | -25.4 LUFS |
| `primary_2_alt` | step 2 as 16th triplets (see below) | 1-bar loop | -25.5 |
| `primary_surge` | step 4 doubled L/R, bass, double kick, snare 2 and 4 | 1-bar loop | -22.4 |
| `tap` | one quiet chug and hat | 0.4 s | peak -5 dB |
| `charge` | reversed D5 doom chord swelling, Dm pad opening under it | 1.0 s | -21.4 |
| `charge_hold` | the charge carried on: D5 chord struck where the swell arrives, ringing; Dm pad held | 2-bar loop | -21 |
| `charge_full` | bells and pluck glitter, layered **over** `charge_hold` | 1-bar loop | -23 |
| `release` | short D5 stab | 0.8 s | -20.3 |
| `release_full` | both guitars ringing, bass, sub boom, impact, crash | 3.0 s | -16.2 |
| `heavy_d`, `heavy_bb`, `heavy_a` | palm-muted chord hit, guitars, bass, kick and snare | 0.6 s (sounds ~0.3) | -16.4 |

- The primary loops sit about 11 dB under the doom and surge loops (-14), and each step is levelled to the same loudness, so only the rhythm changes.
- **One question:** the plan's order "8ths → 16th triplets → 16ths → 32nds" isn't faster at every step: 16th triplets are 6 a beat, 16ths only 4. So `primary_2` is **8th-note triplets** (3 a beat) and the plan's version is there as `primary_2_alt`. Pick one.
- Loops are exactly 96,000 samples with `LOOPSTART`/`LOOPLENGTH` tags. One-shots were trimmed and faded by `package.py` (`LENGTH`); `charge` is cut at exactly 1.0 s (`Tune.charge_time`).
- **Where:** `audio_src/stems/weapons/*.ogg`, MIDI `audio_src/midi/weapons/`, LMMS `audio_src/lmms/17_weapons.mmp` (each sound two bars after the last, stand-in sounds, muted `render: <sound>` tracks for the real thing). Prompt: `audio_src/prompts.md`.

**To try (listen):** `audio_src/stems/weapons/_audition.ogg` (45 s) plays, in order: primary 1, 2, 2_alt, 3, 4, surge (each twice), the tap ×4, a tap special (charge cut at 0.4 s → `release`), a full special (charge → 4 s of `charge_hold` with `charge_full` on top → `release_full`), then heavy D, Bb, A, D. For each: keep, vary ("darker", "less hat", "more chug"), or redo.

**Chris's verdict (2026-11-21):** all kept. One change: `charge_full` plays **over** the charge, not instead. So the charge now carries on after its 1 s swell as `charge_hold` (a 2-bar loop, the chord rung on and the pad held), the sparkle on top; the low hum left `charge_full` (the hold carries the low end). The join measures -18 dB at the charge's end to a steady -21 in the hold. MW2's special line in PLAN.md says so. `package.py` now builds `_audition.ogg` too. Still open: `primary_2` (8th triplets) or `primary_2_alt` (16th triplets).

**Next:** MW2 (SoundDefs, `Tune.music_weapons`, beat sync). Nothing in the game has changed yet.

## MW2: music weapon sounds in the game (2026-11-21)

- **Step 2 is `primary_2` (8th triplets)**; `primary_2_alt` stays in `audio_src/` only.
- **Files:** the 14 Oggs in `content/sounds/mw/` (loops imported with loop on, 120 BPM, 4 beats; `charge_hold` 8). SoundDefs `content/sounds/mw_*.tres`: `mw_primary_1`…`4`, `mw_primary_surge`, `mw_tap`, `mw_charge`, `mw_charge_hold`, `mw_charge_full`, `mw_release`, `mw_release_full`, `mw_heavy` (D, Bb, A at random). All at 0 dB for now (levels are MW3's mix check).
- **`WeaponMusic`** (`game/weapon_music.gd`, `Sfx.weapons`) plays them on its own four flat players (SFX bus), so a loop can start mid-bar and fade. The slots call it each step, keyed by slot, so two players (the Live bench's lanes) or four primaries still make one sound.
  - **Primary:** one loop while any slot fires a non-legendary weapon (`PrimarySlot.uses_loop`); per-weapon `fire_*` sounds and the Chainsaw's loop are off. Legendaries keep their own fire sounds and don't start the loop on their own. Step from `Combat.fire_rate()` against `Tune.music_primary_steps` (1.0 / 1.4 / 1.9 / 2.6); Surge plays `mw_primary_surge`. A step change swaps on the next beat. Fade in 40 ms, out 70 ms; `mw_tap` on each press; the music dips `Tune.music_primary_duck` (-3 dB) with the loop's fade.
  - **Beat sync:** `MusicDef.in_game_key` (on for `game.tres` and `doom.tres`). The loop starts at the music's position within its bar, read from the music player (`Sfx.music_clock()`), rather than `AudioStreamSynchronized`: the weapon loop starts, stops and swaps on its own all the time, and putting it in the music's stream would tie it to the music bus and the swell's crossfade. It uses the **raw** playback position: adding the time since the last mix (the usual smoothing) put the loop a steady 82 ms ahead, since a stream started now also begins on the next mix. Measured headless: loop and music positions equal to the millisecond; a step change landed 9 ms after a beat. Without in-key music the loop runs on its own clock from the press.
  - **Special:** `mw_charge` on charge start; when its 1 s swell ends (or at full, if the charge is quicker) `mw_charge_hold` loops under it; at full charge `mw_charge_full` fades in **over** the hold. Let go: all three fade out (70 ms); `mw_release` or `mw_release_full` (`WeaponMusic.release_sound`, also the playground's auto releases).
  - **Heavy:** every strike plays `mw_heavy`; block and reflect unchanged.
- **Toggle:** `Tune.music_weapons` (default on; group Sound). Off: everything exactly as before. **Playground:** "Music weapons" checkbox. **Workshop:** an "MW on/off" button next to the sound button (remembered, sent to Live on connect).
- **Known:** when the room changes to a different piece (it restarts from the top), a held loop stays in its old phase until the next press or step change. Hits, kills, enemy, pickup, Surge and UI sounds unchanged. 108 tests pass (MW's own tests are MW3).

**To try:** in the playground, hold fire with Crystals: a quiet chug locked to the music's bar; stack fire-rate relics (P screen) to hear it step up at the next beat; "Surge now" for the Surge loop. Hold special: the swell, the chord ringing on, the sparkle on top at full; tap for the stab. Heavy (L): the three chord hits. Flip "Music weapons" to compare with the old sounds. Then a doom room (hot-hot-heat) and a wave.

**Next:** MW3 (mix check, levels, tests).

**MW2 follow-ups (Chris 2026-11-21):**
- **Primary steps use the Surge loop's sound**, only slower in rhythm: both guitars, bass, sub pulse, double kick (with the chug, 16ths at most), snare on 2 and 4. Still 120 BPM so they stay on the music's bar. Steps 1-4 at -25.4 LUFS, Surge at -22.4, so Surge still lifts by 3 dB; step 4 and Surge are otherwise the same 32nds.
- **`release_full` cut to 1.5 s** (fade from 0.9 s), half what it was.
- **Release volume follows the charges:** the stab or the big hit plays `Tune.music_release_quiet_db` (-12 dB) at 1 charge, rising evenly to full at `Tune.music_release_full_at` (5) charges and over; with several specials, the most charges any of them let go. The full-charge sound now comes from the slot (it knows the charges), not from `Events.full_charge`; with `music_weapons` off it's as before. `Sfx.play` takes an extra `db`. 108 tests pass.
- **Faster steps (Chris: "better but too slow, closer to surge tempo"):** three steps now, `mw_primary_1` 16ths, `_2` 16th triplets, `_3` 32nds (Surge's rhythm, 3 dB under it), at fire rate ×1.0 / 1.5 / 2.2 (`Tune.music_primary_steps`). `mw_primary_4` and `primary_2_alt` are gone. All three at -25.4 LUFS, Surge -22.4.

**Drill launcher back, as a special (Chris 2026-11-21, WIPnotes "bring back plain drill"):**
- The JS `drill.json` (the old hidden primary) ported as a special: `content/weapons/drill_launcher.tres`, `DrillLauncherBehaviour` (`behaviours/specials/drill_launcher.gd`), drill bit look in `content/projectiles/drill.tres`. Drill spears stay as they are.
- One drill per charge (up to 7), straight ahead, 0.1 s apart, **each from wherever you are at that moment** (move while they launch to spread them). Charge makes them bigger (`radius_min`/`max` 5 → 11), grind harder (`grind_min`/`max` 1 → 2.5 every 0.1 s) and longer (`bore_time` 0.35 + `bore_time_full` 0.2). Speed 620, life 1.6, cooldown 0.6.
- New ProjectileDef group **Drill**: `dig` (crawls through terrain at this fraction of its speed, sparking; ends at the room's edge, not walls) and `bore_time` / `bore_slow` / `bore_grind` (grinds through each enemy at 12% speed instead of a plain hit, then carries on out the other side even if it lives). Ports combat.js `dig` and `boreTick`. Bullets' `over` takes `bore_time` and `bore_grind`.
- New test: a drill inside terrain moves on at `dig` × speed. 109 tests pass.

**To try:** P screen → specials → Drill launcher. Tap into a line of enemies (one small drill grinding through), full charge while strafing up and down (a column of big drills), and fire into a wall (they bore through slowly). Tune in the inspector: the behaviour's sizes/grind, `drill.tres` `dig`, `bore_slow`.

**Music in the rooms (2026-11-21).** The 12 new pieces are each a MusicDef in `content/music/<id>.tres` (loop `<id>.ogg` from `audio_src/stems/<piece>/loop.ogg`, imported with loop on) and on a room: bedroom gingerbread_pylon, secret_stash balloon_coral, death_canyon_1 shadow_mesa, death_canyon_2 ravine, undertown giant_sleeps, long_ermpty_rail chalk_dawn, brute_bar steamroller, brute_outpost elephant_aquarium, wave_room hare_hexagon, gold_coast magpie_spider_cabin, duncan_town tulips_silt, skyway somersault_tundra. Unchanged: hot-hot-heat and the-descent (doom), the-hollow-earth and garage (game music). None is `in_game_key` (none is D minor at 120). Test `test_new_music_is_on_its_rooms_and_loops`; **110 tests pass.**
- **To try:** walk through the rooms; each new room restarts its own loop (no crossfade between pieces yet). The ambient ones (balloon_coral, gingerbread_pylon, ravine) are mastered at -18 LUFS, the rest -14 to -16: `volume_db` per MusicDef if a room is too loud or quiet.

## WS-R1: the Workshop, first revision (2026-11-21)

Chris's first revision: a Live you can look around in, Godot's three columns, per-kind toolbars, no A/B. Tools only: the game plays as before.

- **Live** (`tools/workshop/live.tscn`, `live.gd`, new `live_view.gd` camera):
  - **Walls on all four sides**, solid strips (24 units) in `room.solids` at the edges of the arena, so shots stop on them, the player and enemies are held inside (Live also clamps enemies whose brains steer through walls). The arena **is** the view at its fit zoom (1.875 world units per view pixel: 1280×720 → 2400×1350, the old size), so the walls sit on the view's edges.
  - **Resizing: went with `size_changed`, no fallback radio.** Live listens to the viewport's `size_changed` and rebuilds the arena, walls, grid and camera limits (bodies are clamped back inside). Checked on macOS in a normal window: 1280×720 → 600×1000 gives a 2400×3999 arena that the view shows exactly; 900×900 a square one; back again fine. **Not checked: the embedded Game view** (can't drive it from here). If the embedded view doesn't resize the game window, the Game view's "stretch/fit" option should; else say so and I'll add the Horizontal/Vertical/Square fallback.
  - **Camera:** wheel or trackpad pinch zooms toward the cursor (0.5× to 8× the fit), middle-drag, Space+drag or two-finger scroll pans, **0 / Home** fits the walls again (also **Reset view** in the Workshop). It runs on idle frames, so it works while paused.
  - **Pause:** **P** in Live or **Pause** in the Workshop (time scale 0); **.** (or the step button) moves one physics frame. A new Live always starts unpaused.
  - **Drag** the player or any enemy (paused or not): it stays where you drop it, velocity zeroed (an enemy's home moves with it). A press on an enemy without moving still clicks (a status onto it).
  - **No auto Surge:** the meter is held at 0, Surge pickups don't drop in Live (`Tune.surge_drop` 0 while Live runs, put back on exit).
- **Surge checkbox** in the weapon and enemy toolbars: on starts a Surge and holds it (no 6 s end) until unchecked. Live reports `state { paused, surge }` back on every change and after each setup, so the toolbar follows Live (P in Live) and Surge stays as set across relaunches (remembered).
- **Layout:** Library | work area | inspector, each divider a 1 px line (`BORDER`, the Workshop palette's) that still drags and remembers its width. **No top bar:** the work area has the open tabs, then the active kind's toolbar:
  - weapons, enemies: Live (launches; Stop while running), Surge, Pause, step, Reset view, sound, MW
  - effects: Live, Send to Live
  - rigs: New rig, Open scene (also a **+** on the Library's Rigs heading, for when nothing is open)
  - every kind: show in FileSystem (the old body buttons moved here); Library reload sits by the filter
  - **Status dot** (weapons, enemies, effects): grey Live not running, yellow running but not answering, green answering a ping (sent every second; hover for ping, frame time, fps). Ping is no longer a button.
  - Nothing open: an empty state, no toolbar, no tab bar.
- **A/B removed** from the bench, Live (one player, one row; stats come back as `bench`), `WorkshopLibrary` (the B-copy helpers and their test) and the remembered settings. Nothing else used it. `workshop-plan.md` has it under open questions ("removed in WS-R1, too confusing; revisit once the main editor UI settles"); PLAN.md's WS2 "done when" says so.
- Tests: new `test_live_view.gd` (zoom about the cursor, limits, fit, walls, clamping); `test_live_bench.gd` now covers the arena and walls, dragging and strays held inside, Surge held past its length and never starting itself, pause and step. **117 tests pass.**
- **macOS notes:** gdUnit's `simulate_frames` hangs at time scale 0 (its timers stop), so the pause test waits on plain frames. Middle mouse is also the heavy and Space the boost, so a middle-drag pan punches and a Space-drag boosts (the fixed player doesn't move; boost relics would fire).

**To try:** open the Spread, Live, then: make the Game view tall (does the arena follow?), wheel-zoom into the row, pan, 0 to fit. P, drag dummies about, . to step, P again. Check Surge and watch it hold past 6 s; relaunch Live and see the box stay right. Open an effect: Send to Live is in the toolbar. Close every tab: the empty state.

**Next:** Chris's verdict on WS-R1 (and the embedded resizing); then W2–W4 or L.

**WS-R1 follow-ups (Chris 2026-11-21):**
- **Fix: Live stalled on open** ("Nonexistent 'bool' constructor"): the message handler read every message's first item as a bool, and `setup` sends a Dictionary. Only real bools count now; new test `test_messages_from_the_workshop` runs setup, surge, pause and fit through the handler.
- **Live is now Demo:** `tools/workshop/demo.tscn` / `demo.gd` (`WorkshopDemo`), camera `demo_view.gd` (`DemoView`), tests `test_demo_bench.gd` / `test_demo_view.gd`, and "Demo" in the Workshop (button, dot, tooltips, Send to Demo). The rig workspace's own Edit / Live tabs keep their name. The plans point at the new path. 118 tests pass.
- With the editor open: turn the Workshop plugin off and on (Project Settings → Plugins), or restart the editor, so it picks up the renamed scripts.
- **Bench loadout wraps:** "Carry with it" is two lists now, primaries and specials, and both lists and the relics flow to the panel's width (190 px cells, as many columns as fit) instead of fixed 3- and 4-column grids.
- **Bench loadout, again:** three 220 px columns side by side, Primary | Special | Relic (copies), each a plain list (they stack if the panel is too narrow). Workspaces no longer print their res:// path (it's the title's tooltip), and the bench's note at the top is gone.
- **Loadout columns share the width:** a third each (stretch ratio 1:1:1), at least 160 px; they no longer wrap.
- **Library: Primary weapons and Special weapons** are separate sections now (by each file's `slot`; `WorkshopLibrary.sections`, tested). They still open the same bench.

## World map: smarter link curves (2026-11-22)

Editor only (`addons/world_editor`); the game is unchanged.

**Before** (Chris's screenshot): each end took the box side nearest its door, whatever the target, and left it with fixed handles. On the real map 5 of the 18 passages hooked or cut through a room: brute-bar → secret-stash left brute-bar's bottom and came round into secret-stash's right side (both ends facing away); brute-outpost → brute-bar and duncan-town → bedroom came in through the lower room's left side and crossed it; death-canyon-1 → secret-stash entered from the right through secret-stash; death-canyon-2 → undertown looped out of both right sides. Two-way passages also drew a third dotted stub (door, arrival point and the way back's door).

**After:** every passage leaves the side that faces its other end. brute-bar → secret-stash is a short almost-straight line right edge → left edge (85 map units across a 63 gap); brute-outpost → brute-bar, duncan-town → bedroom, death-canyon-1 → secret-stash go straight down bottom → top; death-canyon-2 → undertown leaves its left side to undertown's right; skyway's two long ones run out its sides (left to gold-coast, right then down onto death-canyon-1's top) instead of hanging off its bottom. **No passage on the real map crosses a box** (0 of 18), so the "every side pair blocked" fallback (draw the cheapest anyway) never happens there yet. Two-way passages: one curve door to door, one dotted leader per door, an arrow at each end.

- **`link_router.gd` (`LinkRouter`, static, no nodes):** for each link it tries all 16 side pairs. An end's anchor is its door's projection onto the side (leader stays square to it). Score: curve length + 0.25 × the two leaders + 100000 per box the curve passes through (its own two rooms included, grown by 4 map units; leaders and the first 12 units at each anchor exempt) + 150 per other room's name tab it passes through + 400 per end facing away from the other. Cubic handles point straight out, clamp(0.4 × anchor distance, 24, 200) map units, never more than 0.4 × the distance when the ends face each other (close rooms: short, near-straight). Crossings use 32 samples per curve, with a bounding-box check first and a cut-off once no remaining pair can win.
- **Shared sides:** anchors stay at their door's projection; ones closer than 8 map units on the same side are pushed apart along it (ordered by where their other ends lie).
- **Cache:** `world_map.gd` builds the inputs (boxes, name tabs, links) each draw and reroutes only when they differ: a room moved or resized, a door or entrance moved, a link changed, or the zoom changed a name tab's size. The whole map routes in about 4 ms.
- Tests: `test_link_router.gd` (side by side, the brute-bar / secret-stash case, room above, door near the far side, never back through its own rooms (B all round A, three distances, four doors), brute-outpost → brute-bar, a room between, near-straight facing ends, crowded anchors spread, segment test). **129 tests pass.**

**To try:** open the World tab and look at the brute-bar / secret-stash / brute-outpost / death-canyon corner. Drag rooms around each other (put one in the way of a passage, stack two, push two close together) and watch the curves switch sides; drag a door across its room.

**Next:** Chris's verdict. If a real layout ever leaves every side pair blocked, that's when obstacle routing (bending round a room) would be worth building.

## Boost afterimage (2026-11-22)

Symphony of the Night style dash ghosts behind the player while boosting, and during a heavy's dash (the ram, the uppercut's hop).

- **`game/afterimage.gd` (`Afterimage`):** while `emitting`, drops a frozen copy of every visible Sprite2D / Polygon2D under its parent (beast rig, rider, boost flame) every `every` s (0.035), once the player has moved `min_distance` px (4) since the last one. Ghosts stay in world space (`top_level`) and fade `color_start` → `color_end` (violet 0.75 → blue 0) over `life` s (0.28). `flat` (on): a solid silhouette in the tint; off: the art, tinted. `additive`: glowier. Pool of `count` (12) ghosts, reused oldest first. `burst()` drops one on demand (a hit, a Surge start). Sources are re-collected at each boost start, so rig swaps are picked up.
- **Player:** makes one as its first child in `_ready` (ghosts draw behind the rigs); `emitting = Tune.afterimage and (boosting or _dash > 0)`; off on death.
- **Tune → Flight → `afterimage`:** on/off. The look (rate, life, colours, flat, additive) is on the player's `Afterimage` node: Remote → Player → Afterimage while running.

**To try:** hold Space and fly in loops; flip mid-boost; ram with a heavy. In Remote try `flat` off, `additive` on, `every` 0.02 / 0.06, `life` 0.15 / 0.5. Check it during Surge's palette flip.

**Next:** Chris's verdict on colour and density. Maybe: ghosts in the Surge ink colour during Surge, a `burst()` on taking a hit.

## Room categories: Peaceful (2026-11-22)

A room is now **Normal** or **Peaceful** (`Room.category`, enum `Room.Category`). Set it in the World tab: select a room, **Kind** under Colour. Peaceful rooms get a soft green inner border on the map.

- **Peaceful means:** no primaries and no specials (no charging either; a charge held on the way in is dropped, not released). **Every heavy still works** (punch, swipe, ram, shockwave and the rest, blocking included). **Nothing spawns:** enemies placed in the room don't appear, and a WaveSpawner in it never starts.
- **Feel:** pressing primary or special does nothing, silently. The HUD shows PEACEFUL in pale green under the Surge row.
- **Code:** `Room.peaceful(node)` (is this node in a peaceful room; outside any room, like the playground: false), rules `Room.weapons_allowed()` / `Room.spawns_allowed()`. Checked in `PrimarySlot`, `SpecialSlot`, `Enemy._ready`, `WaveSpawner._physics_process`, `hud.gd`. Model: `WorldModel.category_of()` / `set_category()`.
- Every existing room stays Normal. Tests: `test_room_category.gd` (rules, finding the room), `test_world_editor.gd::test_category_survives_save`. All new tests pass; `test_demo_bench::test_spread_kills_rows_and_counts` fails with or without this change (it was already failing before this change).

**To try:** reload the World tab (or turn the plugin off and on), mark duncan-town Peaceful, Save, play into it: fire and special click and do nothing, heavies swing, no enemies. Fly back out and shoot.

**Next:** Chris's verdict. Maybe: enemies that chase you to a peaceful room's edge stop there; more categories (e.g. "no heavies" or "hazard") if they're wanted.

## A1–A3: inked lines in the air (2026-11-22). Stop for Chris.

Black line art in background layers now takes on the air: the darks **lift** toward a shadow colour with depth, and lines can optionally be **recoloured**. Both off by default.

- **Shader (A1):** `fx/depth.gdshader` gains `lift`, `shadow`, `line_amount`, `line_color`, `line_lum` (0.05 / 0.25), `line_sat` (0.10 / 0.30). Order: grey/darken → line recolour → lift → dots → fog. The maths lives in `fx/depth.gdshaderinc` (`line_key`, `lift_color`), shared with the bench's `fx/line_mask.gdshader`; GDScript twins in `AtmosphereDef.line_key` / `lift_color` / `shade` are what the tests check. One choice of mine: the line key reads the drawing's **own** colour (before grey), so a greyed layer doesn't suddenly key its fills as lines.
- **COLOR check:** kept `COLOR` (no `TEXTURE` sample). In Godot 4 a canvas_item fragment's `COLOR` is already texture × modulate, which is what the existing depth tint relied on for Sprite2D children; the bench draws PNGs through the same shader on a TextureRect. Not screenshot-checked yet: with `lift = 0` and `line_amount = 0` both new steps are a `mix(..., 0)`, and `test_defaults_leave_colours_as_before` checks the maths matches the old tint at every depth. **Not done:** the before/after screenshots of three rooms.
- **AtmosphereDef (A2):** new groups **Inked lines (behind)** (`lift`, `lift_curve` — empty follows `far_curve`'s shape scaled to 1 at depth 20, `shadow` — alpha 0 = `far` darkened 35%, `line`, `line_amount`, `line_curve` — empty = constant), **Inked lines (in front)** (`near_line`, `near_line_amount`; no lift in front) and **Line key** (`line_lum`, `line_sat`). `look(z)` returns `lift`, `shadow`, `line`, `line_amount`; `blend()` lerps the amounts and weights each colour by its share (looks without the keys count as 0); `set_look()` sets them, so zones' air easing carries them. The line key and pattern go through `set_fixed()` (room-level: a zone's air doesn't change the thresholds). Existing `.tres` and rooms unchanged.
- **Air bench (A3):** an **Air** section in the Workshop (the shell made it easy: the inspector beside it already gives every field a slider or colour picker). Library → Air → a file in `content/atmospheres/` (starter: `inked.tres`, lift 0.8). Toolbar: **Picture…** (PNG from `img/backdrops/`), **Look / Line mask**, **From room** (copies a room's atmosphere into this one), **Save as…** (new `.tres`). The page: sky colour, a depth slider (−20…20) for the big copy, three small copies (z 2 / 8 / 16, editable), and the drawing rules as a help line. **Drag across the big copy** for before / after (left of the yellow line: as drawn). Picture, sky and depths are remembered.
- Tests: `tests/test_air.gd` (defaults unchanged, full lift black → shadow / white stays, shadow default, black keyed / dark navy not, recolour keeps fills, `look` behind / 0 / in front, `lift_curve`, `blend` at 0 / 0.5 / 1, the shader's uniforms, the bench's room copy). `test_world` now expects 17 rooms (environmental-demo). **152 tests pass.**

**To try:** turn the Workshop plugin off and on (new script). Library → Air → `inked`. Picture… → one of your pieces. Move the depth slider; drag the split. Line mask: tune `line_lum` / `line_sat` until only lines are white. Then `line_amount` 1 with a rust `line` over blue air. Save as… what you like.

**Heads-up on the key:** with the start thresholds a fill is only fully safe from line recolour at saturation ≥ 0.30 (max − min channel); a dark navy like `#0a0f66` is, `#0d1238` is still about two-thirds keyed. Lift alone doesn't care.

**Next (A4, after your verdict):** your pieces into `environmental_demo` at two or three depths with the air you saved; check zones and Surge over it; frame time in the busiest room.

## Reset R1: old levels archived (2026-11-22)

Restore point: tag `pre-reset-2026-11-22` (R0, done by Chris).

- **Archived** to `_archive/rooms_2026-11-22/` (Godot ignores `_archive/` via `.gdignore`): the 17 JS rooms (`world/`), `enemy_room.tscn`, and the JS room importer `tools/room_import.gd` (so `import.tscn -- rooms` and `-- things` are gone; `content/things/` stays as imported).
- **Kept:** all code and tools (`room.gd`, `depth_layer.gd`, `room_shape.gd`, `pieces/`, playground, Workshop, `content/`, World editor).
- **The test room** moved to `tests/scenes/test_room.tscn` instead of the archive: the bullet / heavy / legendary tests play in it.
- **World reset:** `content/world.tres` is empty (no rooms, links or start). New rooms go straight into `rooms/` (`WorldDef.ROOMS_DIR`); the Workshop's Air bench and Effect lab list rooms from there.
- **Old saves:** `Rooms.start_room()` picks the saved room if it still exists, else the world's start, else its first room; with no rooms at all the game opens the playground (with a warning) instead of crashing.
- **Tests:** dropped the ones that checked the 17 rooms, their links and their music; added `test_start_room_falls_back`. **150 tests pass.**

**To try:** run the game (F5): it opens the playground. The World tab is empty; add a room to check it saves into `rooms/`.

**Next:** R2, rename rooms to areas.

## Reset R2: rooms renamed to areas (2026-11-22). Stop for Chris.

Mechanical rename, no behaviour changes.

- **Files:** `rooms/` → `areas/` (`room.gd` → `area.gd`, `room_shape.gd` → `area_shape.gd`, `depth_layer.gd` and `pieces/` as they were), `game/rooms.gd` → `game/areas.gd`, `tools/rooms.gd` → `tools/areas.gd`, `tests/scenes/test_room.tscn` → `test_area.tscn`, `tests/test_room_category.gd` → `test_area_category.gd`. `.uid` files moved along, so references hold.
- **Names:** `Room` → `Area`, `RoomShape` → `AreaShape`, `RoomTools` → `AreaTools`, autoload `Rooms` → `Areas`, `WorldDef.ROOMS_DIR` → `AREAS_DIR` (`res://areas/`). Variables, save keys (`Progress.room`, the links' `"room"`) and the `Area.Category` values stay as they were, so `world.tres` and saves read the same.
- **Template:** `rooms/room_template.tscn` is gone. `AreaTools.TEMPLATE` now points at `areas/_template.tscn` (T1 makes it); until then the World tab's **New area** builds the old starter in memory, so it keeps working.
- **Text:** World tab and pause screen say "area" (and "file" / "Open area" instead of "scene"). `AGENTS.md` has the terms and new paths.
- **Checked:** headless import with no missing-resource errors; the game boots (into the playground, empty world); the playground and the Workshop demo run; **150 tests pass**.

**To try:** reopen the project in the editor (the class names changed; if the editor complains, Project → Reload Current Project). Turn the World and Workshop plugins off and on. F5 → playground. World tab → New area → Save: it lands in `areas/`.

**Next:** `plans/atmosphere.md`, then `plans/area-template.md` (T1: `areas/_template.tscn`).

## A1–A4: layers named by depth, the simplified atmosphere (2026-11-22). Stop for Chris.

Replaces the old atmosphere (curves, grey, darken, dots) and the inked-lines work. One commit for all four steps: they share `area.gd` and the tests.

- **A1, depth from the name:** a `DepthLayer`'s depth is the number its node name starts with (`-1000`, `-300 hills`, `200 rocks`, `0 play`). Behind is negative, in front positive. Rename it in the scene tree to move it. No number first: an editor warning, and it counts as 0. `z` and the JS `layer` field are gone; `true_depth` stays. Parallax keeps today's feel: `DepthLayer.DEPTH_PER_Z = 50`, so `-1000` moves like the old z 20. Hand-made `Parallax2D` layers use the same name rule (the `depth` meta and the scroll-scale guess are gone; the test area's `Decor` is now `-600 Decor`). `AreaTools` builds layers by depth (`layer_for(room, depth, label)`, `add_shape(room, depth, …)`); the built-in starter has `-600 far`, `-225 terrain`, `-175 objects`, `0 play`, `175`, `225`, `600`.
- **A2, the atmosphere:** `AtmosphereDef` is just `background` + `background_strength` and `foreground` + `foreground_strength` (0–100). Amount = strength / 100 × clamp(depth / full, 0, 1), with `BACK_FULL = -1000` and `FRONT_FULL = 1000`; full strength past that, 0 at the play layer. `fx/depth.gdshader` is one `mix` (alpha kept). Zone air still eases: colours and strengths blend (`AtmosphereDef.blend`).
- **A3, live in the editor:** pick the Area node, edit `atmosphere` in the inspector: the layers re-tint straight away. Renaming a layer or adding something to it does too. The tint goes through the RenderingServer, so nothing about it is saved into the scene. No atmosphere: a default (background `#c3cbd8` at 60, foreground `#0b0a12` at 30; yours to tune).
- **Removed:** the Workshop's Air bench (and its Library section), `fx/line_mask.gdshader`, `fx/depth.gdshaderinc`, `content/atmospheres/inked.tres`, `tests/test_air.gd`.
- **Playground:** three test layers (`-1000 far`, `-300 hills`, `200 rocks`, plain blocks along the bottom). It also now calls `Area._process`, which it skipped before, so its layers move.
- **A4:** `tests/test_atmosphere.gd` (names, the warning, parallax conversion, amounts on both sides and past full, strength 0 and 100, zone blend, the `changed` signal, the shader's two uniforms). **150 tests pass.**

**To try:** F6 the playground and fly: the blocks parallax and fade toward the pale background (behind) and the dark foreground (in front). In the editor: open `tests/scenes/test_area.tscn` or any area, select the root, add an atmosphere and drag the strengths; rename a layer from `-300` to `-900` and watch it fade further.

**Heads-up:** duplicating a layer in the scene tree lets Godot bump the trailing number (`-300` → `-301`), which moves it by 1. Rename it after duplicating.

**Next:** `plans/area-template.md` (T1: `areas/_template.tscn` with the A layer names).

## T1: the area template (2026-11-22). Stop for Chris.

- **`areas/_template.tscn`:** 2400 × 1200, layers `-1000 backdrop`, `-600`, `-300`, `-100`, `0 play` (solid, a ceiling and a floor), `200`, `600`, a default atmosphere (60 / 30, edit it on the root), entrance `start`, the play kit. The root's **editor description** (hover it in the scene tree) says how to make an area and a room. Made by `AreaTools.make_template()` (`tools/import.tscn -- template`); after that, edit the file by hand.
- **`Area.lock_camera`** (default off): the camera sits on the area's centre at its `view` and doesn't follow; zoom zones don't apply. That's what makes a **room**: lock it, make `size` one screen (960 × 540 at view 540), delete the layers you don't need (usually keep `-300`, `0 play`, `200`). Rule: `camera.gd` `locked_at()`, tested in `test_world.gd`.
- **New areas:** duplicate the template, or World tab → **New area** (already there; it copies the template). `AGENTS.md` says so.
- **151 tests pass.**

**To try:** open `areas/_template.tscn`, F6: fly around the empty template. Tick `lock_camera` on the root and F6 again: the camera stays put.

**Next:** T2, the five test areas (`rail`, `upper_atmosphere`, `wave`, `town`, `room`).

## T2: the five test areas (2026-11-23). Stop for Chris.

All five at once (your call). Built from the template by `tools/starter_areas.gd` (`tools/import.tscn -- starter_areas`); placeholder boxes only. Running it again overwrites the five areas and `content/world.tres`, so don't once you've edited them by hand.

Linked in a line, each way: **rail** ⇄ **upper-atmosphere** ⇄ **wave** ⇄ **town** ⇄ (door) **room**. New games start in `rail`.

- **rail** (7200 × 900): a long rail with supports; something on every layer (`-1000` mountains … `600` big pillars in front). Parallax over distance.
- **upper-atmosphere** (3600 × 2400): open sky, two floating islands as the only solids, clouds at every depth behind and a few in front. Background `#d8e6f5` at strength **100**, foreground white at 20; no `600` layer.
- **wave** (1920 × 1080): an arena (floor, ceiling, two ledges) with a `WaveSpawner` playing `content/waves/starter.tres` (it starts when you arrive).
- **town** (4800 × 1200): a street, two rows of houses behind, close-set lamp posts at `200` and big dark shapes at `600` over the play layer, three NPCs (Keeper, Walker, Big One) to talk to, and a door ("Go in") to the room.
- **room** (960 × 540): `lock_camera` on, layers `-300`, `0 play`, `200` only; walls, a shelf and window behind, a table edge in front, a door ("Leave") back to town.
- **Checked:** a headless run travelled rail → upper-atmosphere → wave → town → room → town (the save follows each step), and the room's camera sits at its centre. Each area plays on its own (F6) with no errors. Tests: `test_world` checks again that every area loads with an entrance and every exit leads to an existing entrance with a way back. **153 tests pass.**
- My headless run used your real save: it now points at `town` / `room`. Continue lands there; delete `user://` save to start in `rail`.

**To try:** F5 (or F8 → rail). Use (O) at each edge to travel; talk in town; go through the door, check the camera stays still in the room, leave. Quit and continue in any area. Tune each area's atmosphere on its root.

**Next:** your art in these areas; W (waves) when it's time.

## B1: the backdrop gets the atmosphere (2026-11-23). Stop for Chris.

- **Rule:** the `Backdrop` takes its depth from its name like any layer (`-700 sky` → -700); **no number: -1000**. Its sky colour and picture are both tinted with `air().look(depth)`. At background strength 100 the whole backdrop is the background colour (picture gone): lower the strength or name it shallower to keep a painted sky. A backdrop named `0 …` stays untinted, like the play layer.
- **Code:** `Backdrop.tint(m)` puts the material on its internal sky and picture; `Area.apply_air()` tints every Backdrop alongside the layers (kept in `_air_mats`, so zones blend it too: `_ease_air` → new `Area.show_air(to, w)`). Renaming the backdrop re-tints in the editor.
- **Editor preview:** the picture now shows in the editor too, placed as if the camera were at the area's centre and sized to the **project's base size (1280 × 720)**, the same rectangle the sky colour fills there.
- **Names:** the Backdrop node is now **`-1000 sky`** in the template and all five areas (the `-1000 backdrop` layer is unchanged). `AreaTools` / `starter_areas` use `Backdrop.NAME`.
- Your uncommitted edits to rail, town, upper_atmosphere, wave and `world.tres` are in this commit too.
- **156 tests pass** (backdrop depth from names, its sky through the look at 0 / 50 / 100, the area tinting it and a zone blend at 0.5 reaching it).

**To try:** open each area, select the root, change the atmosphere's background colour or strength: the sky and picture follow. Rename `-1000 sky` to `-500 sky` and watch it lighten.

**Next:** your call.

## L0: the Light bench (2026-11-24). Stop for Chris.

- **Where:** Workshop → **Light** → `bench`. A picture from `img/` large (Picture… to pick any PNG); drag on it to move the light (yellow dot, faint ring = radius); the **Time** slider runs day (0) → dusk (1) → night (2). View: **Lit / As drawn / Line mask / Light only**. Everything else is in the inspector: the key thresholds, the three times (`LightStep`: tint, brightness, saturation, shadow), and the light (colour, strength, radius, rim width, line distance, bands 1–3, halftone edge and dot size, line treatment black / colour-hold / bleed, hold).
- **`light()` or not:** the maths runs in the bench shader's `fragment()` (`fx/light_bench.gdshader`), not a canvas `light()` with a `PointLight2D`: a Workshop panel is editor UI, and a lit canvas there means a SubViewport. The maths is plain functions in **`fx/light.gdshaderinc`** (`line_key`, `light_step`, `banded`, `rim_outline`, `rim_lines`, `dot_r`) so L1's depth shader and L3's `light()` include the same file.
- **The light:** linear falloff to the radius, cut into bands (1/n … 1), the outer `edge` share of each band a halftone fringe (screen-space dots). Rims: the picture's alpha edge facing the light (`rim_width`), and the fill just past a keyed line toward the light (`line_dist`); a rim pixel is one band brighter than its band. Fill colour = light step + original colour × light colour × strength × band, so the lamp brings a night fill back toward its drawn colour.
- **Line key restored** from `ea85651` as `AtmosphereDef.line_key` (+ `LINE_LUM` 0.05–0.25, `LINE_SAT` 0.10–0.30). The atmosphere's lift / line-recolour controls stay out.
- **New:** `defs/light_step.gd` (`LightStep`, with `shade` / `lit` / `blend`, twins of the shader), `defs/light_bench_def.gd` (`LightBenchDef`, bench only), `content/light/bench.tres`, `addons/workshop/light_bench.gd`, a "light" icon. No game code changed.
- **First look** (a scripted render of the Merchant, `dusk`, `rock-float-1`, `wreck-a`): the key separates lines cleanly on the Merchant; **solid black fills (her fur, hair) key as line** and so skip the light, as the rule says. Painting rule if that's unwanted: give big dark areas a little colour (saturation over 0.30).
- Tests: `test_light` (black keyed, navy / white not, a fill at saturation 0.30 untouched; neutral step leaves colours alone; a keyed pixel skips the step; blend and day/dusk/night; shader uniforms; the bench's fit). Light, workshop and atmosphere suites pass.

**To try:** light 3–4 real pieces, including one with dark fills (Merchant's fur, a dark rock). Note where the key breaks (Line mask + the two threshold Vector2s) and which bands / edge / rim numbers look right; tune the dusk and night presets and **Save**, L1 copies them.

**Next:** L1 (the light step and presets in areas), with the numbers you settle on here.

## L1: the light step and presets in areas (2026-11-24). Stop for Chris.

- **`fx/depth.gdshader`:** the light step before the haze (`light_step` from `fx/light.gdshaderinc`, weighted by 1 − line key). A `lit` flag is off when the light is neutral, so the old look is untouched bit for bit.
- **`AtmosphereDef`:** a **Light** group (`light_tint`, `light_brightness`, `light_saturation`, `light_shadow`), the **Line key** (`line_lum`, `line_sat`) and a **Sky** gradient (`sky_top`, `sky_horizon`; alpha 0 = the backdrop's own colour). `look()` carries the light (the same at every depth), `blend()` lerps every field, so zones blend light and sky too. `shade()` is the GDScript twin (light, then haze).
- **Presets:** `content/atmospheres/day.tres`, `dusk.tres`, `night.tres` with your bench numbers (dusk tint #ffa48a, 0.85 / 0.9 / 0.25; night tint #7f8fd6, 1.05 / 1.0 / 0.53), plus haze colours and a sky each. They're in a new **Atmospheres** section of the Workshop (inspector editing).
- **Backdrop:** its flat fill is now a vertical gradient (`set_sky`); without a sky in the air it's the backdrop's `color` as before.
- **The play layer** gets its own depth-0 material (light step, haze 0). **What was needed:** characters and pieces aren't under the `0 play` layer, so `Area.play_roots()` finds the play-layer branches: depth-0 layers plus every CanvasItem branch with no depth layer, CanvasLayer or glow node inside (in the town: `0 play`, `Pieces`, `Enemies`, the player, the camera). `Area.light_tree()` gives the root the material and the rest use-parent, but **skips anything with its own material** (the player's metablob, shader effects) and nodes in the **`glow` group**: `Bullets` and `Fx` in `game/play.tscn` are now `glow` (shots and effects are their own light; L2's glow builds on this). Things spawned later (enemies, pickups) join through `SceneTree.node_added` (checked deferred, so a material set in `_ready` is respected). HUD and the halftone overlay are CanvasLayers: untouched.
- **Checked:** the town rendered in game under each preset: night darkens and blues the fills, black lines stay black, the player and the door frame take the light, the HUD doesn't.
- Tests: neutral light equals the old look at every depth (and the material isn't lit); night darkens a fill but not a keyed black; `blend()` halfway between day and night; presets load; the sky reaches the backdrop and a zone blends it; `play_roots` picks the right branches and skips glow / own materials / CanvasLayers. **166 of 167 pass**; the one failure is the old `test_world_editor.gd:97` (world editor colour), not from this.

**To try:** open `areas/town.tscn`, drag `day`, `dusk`, `night` from `content/atmospheres/` onto the root's atmosphere (editor) and F6 to see it in game. Tune the presets in the Workshop's Atmospheres section; open areas update live. If `game/play.tscn` was open in the editor, reload it from disk (Bullets and Fx got the glow group).

**Next:** L2 (the clock and time settings).

## L2: the clock and time settings (2026-11-24). Stop for Chris.

- **The day cycle:** `content/day_cycle.tres` (`DayCycleDef`): keyframes (`DayKey`: an hour and an atmosphere). Now: night 4:30 → **dawn** 6:00 (new preset) → day 9:00 → day 16:00 → dusk 18:30 → night 21:00. `look_at(t)` mixes the two keys around `t` (`AtmosphereDef.mix`, every field lerped), wrapping past midnight. `preview_hour` is what the editor shows.
- **The clock:** `WorldTime` (`game/world_time.gd`). **Not an autoload:** the open editor rewrote `project.godot` and dropped the autoload line, so it's a static class the area you're in steps once a frame (`WorldTime.tick` in `Area._process`). So it stops while paused and outside areas (playground). The hour is `Progress.hour` (saved and loaded; a new game starts at 9:00). Speed: **`Tune.day_minutes`** (default 24: one game hour per real minute; 0 stops it).
- **`Area.time`** (`TimeMode`): **live** (default) follows the clock; **held** takes the clock (`WorldTime.hold`) until you leave, so it resumes from the same time; **fixed** uses the area's own atmosphere. In live / held areas the cycle sets colours, light and sky, and the area's atmosphere keeps only its **two strengths** (so upper-atmosphere stays hazy). The editor shows live / held areas at the cycle's `preview_hour`.
- **Glow:** `AtmosphereDef.glow` (0–1; dawn 0.3, day 0, dusk 0.6, night 1), blended with time like the rest. Per object: the **`glow` group** (Node → Groups) skips the light step; in a depth layer it keeps the haze (its own haze-only material). **Painted glow masks:** give a sprite its own `ShaderMaterial` with `fx/depth.gdshader`, turn on `masked`, set `glow_mask` (white = glows): the area keeps its look current, the mask's white parts skip the light and brighten by `glow × glow_boost`.
- **Example:** `LampGlow` (`areas/pieces/lamp_glow.gd`): a halftone halo whose dots grow with the area's `glow_now()`; nothing by day, full at night. Not placed in any area (rail is likely open in your editor); add one as a child of a layer.
- **Scrub:** `[` and `]` an hour back / on (debug HUD, any time in game); F1's readout shows the time and "(held)".
- **Checked:** rail rendered in game at 6:30, 12:00, 19:00 and 0:00 (live, with a LampGlow): day neutral, dusk warm, night blue, lines black, the lamp's dots grow into the night.
- **Your scene edits** (rail, town, wave now use `dusk.tres`; `project.godot` window mode) are left uncommitted. With `time` live those areas follow the clock; set `time` to fixed to see `dusk` itself. My render run went through rail, so your save may now point at rail.
- Tests: `around` (keys, wrap both ways), `look_at` at a key / halfway / past midnight / past 24, the game's cycle, `mix`, the clock's maths, held pauses and leaving resumes, live / fixed areas and a clock move redrawing, save and load of the hour, glow nodes haze-only and masks kept current, the lamp's dot maths. **180 of 181 pass** (the old world editor one).

**To try:** open rail, F6, F1 for the readout; press `]` a few times through dusk into night (or set `Tune.day_minutes` to 2 in Remote to watch it run). Set rail's `time` to held, note the time, travel out and back. In the editor, change `content/day_cycle.tres` → `preview_hour` and watch open areas follow. Drop a LampGlow into rail.

**Next:** L3 (light sources: PointLight2D with the custom light, terrain shadows).

## L1b: base, dusk and night overlays; gradient light, a low sun, coloured shadows (2026-11-24). Stop for Chris.

- **Day is the area's own atmosphere.** `content/day_cycle.tres` keys are now either the area's base (`atmosphere` empty) or an **overlay** on it (`DayKey.weight`, `mirror_sun`): night 4:30 → dawn 6:00 (dusk, sun mirrored) → base 9:00 → base 16:00 → dusk 18:30 → night 21:00. `DayCycleDef.look_at(t, base)`; between two base keys it returns the area's atmosphere itself, so noon is exactly the area as painted. L2's "keep only the strengths" is gone.
- **Overlays** (`AtmosphereDef.overlay`): the overlay's light, sun, shadow colour, glow and sky replace the base's by weight; `haze_pull` pulls the base's haze colours toward the overlay's; `haze_scale` scales the base's strengths (dusk 0.5, night 0.9).
- **Gradient light:** `light_gradient` (screen height, top to bottom, × `light_tint`), `light_from_sky` (built from `sky_top` / new `sky_middle` / `sky_horizon`), optional `background_gradient` for the haze. `mix` samples gradients at 17 points; the depth shader reads a small baked `GradientTexture1D` per look (`screen_band` maps the height; the bench maps its box).
- **Sun:** `sun_direction` (degrees the light travels), `sun_color`, `sun_strength`, `sun_rim`, and **`sun_rims`** (play / near / all; default **near**, within 300 of the play layer). Rims on the picture's outline and past lines facing the sun. Far, finely hatched art got noisy rims, hence near. **Cost** (uncapped fps on rail at 19:00, 1920×1117, this Mac): all 105, near 110, play 110, no sun 112. GPU timing isn't available in Compatibility (reads 0). Dusk's `sun_strength` is now **0** (no rim lighting, your call); the rim code stays for later.
- **Coloured shadows:** `shadow_color` (alpha: how much; 0: black, the old step). Lines skip it.
- **Found and fixed:** passing `TEXTURE` into an include function (`rim_outline(TEXTURE, …)`) isn't supported by the Compatibility shader compiler (`custom_samplers` errors). Both the depth shader and the L0 bench shader now sample inline, so **the L0 bench's point-light rims probably never worked before**; they should now.
- **Presets:** `dusk.tres` (purple → pink → orange gradient, purple shadows, warm sun from the left, glow 0.6) and `night.tres` (navy gradient, Chris's night numbers, glow 1). **`day.tres` and `dawn.tres` deleted** (rm worked; nothing references them, a test checks).
- **Areas:** rail's base is its old atmosphere from git (pink `#ed8ae0`-ish background, strength 50); town: the default atmosphere; wave: it had `night.tres`, restored to its committed base (pink background). upper_atmosphere and room unchanged.
- **Light bench:** a **Time of day** mode: the game's depth shader on the picture with `overlay(base, overlay, weight, mirror)` at a chosen depth, over the overlay's sky; Weight / Mirror sun / Depth in the row; drag to point the sun (arrow); **Base from area** copies an area's atmosphere; **Save overlay** writes dusk / night back to their files. Gradients edit in the inspector (expand Overlay).
- **Checked:** rail rendered at 7:00, 12:00, 19:00: noon is rail as painted; 19:00 purple above, pink and peach lower, shadows purple-tinted; 7:00 the same light with rims on the other side.
- Tests: base key unchanged; overlay weight 0 / 1, haze_pull, haze_scale; base → dusk halfway; dawn's sun mirrored; gradient samples, light_from_sky, gradient mix; shadow colour vs the old step and lines; sun rim maths and strength 0; sun_rims by depth; no day/dawn references. **188 of 189 pass** (the old world editor one).

**To try:** reopen rail; in the editor set `content/day_cycle.tres` → `preview_hour` to 19 and 7 (or F6 and `[` `]`). Tune dusk in the Workshop: Light → bench → Time of day, Base from area → rail, then Save overlay.

**Next:** L3 (light sources).

## Fullscreen jitter: Max FPS 60 (2026-11-24)

- **Seen:** a small stutter while moving, in fullscreen only (rail and town alike). Windowed, maximised or any size: smooth.
- **Ruled out:** the day/night clock (`time` fixed, `Tune.day_minutes` 0: no change), the art, the window mode (native fullscreen `mode=3`, exclusive `mode=4` and a borderless window filling the screen all jittered).
- **Cause:** the game runs 105–112 FPS uncapped on rail (L1b's numbers), just under 120. In fullscreen a frame that misses its 120 Hz slot shows the last one twice. At **Max FPS 60** it's smooth; at 120 it jitters.
- **Decided:** `application/run/max_fps=60` for now. Physics stays at 120 ticks with interpolation, so controls and collisions are unchanged.
- **Later:** `plans/performance.md` (profile first; aim for 130+ uncapped so 120 is safe; then pick the default cap and maybe a 60 / 120 / uncapped setting).


## Boost hitch: the afterimage (2026-11-24)

- **Seen:** a visible hitch on the first boost in every area (again after re-entering), with a moment of roughness after it; later boosts smooth.
- **Cause:** `Afterimage` built its shader from code (`Shader.new()`) every time the player was made, i.e. every area load, so the renderer compiled a "new" shader on the first boost in each area. And the ghost pool (12 ghosts × every sprite and polygon in the beast, rider and flame) made its nodes during that first boost, each new node also going through the area's `node_added` check (L1).
- **Fix (`game/afterimage.gd`):** one shared shader per flat / additive pair for the whole session (`_shader_for`, a static cache), and `_warm()` (deferred from `_ready`, once the rigs are in place) builds every ghost's nodes hidden and draws one ghost for a single frame at alpha 0.004, so the compile happens at load, off the first boost.
- Tests: `tests/test_afterimage.gd` (shared shader, separate flat / additive shaders, pool built at load, the warm-up ghost faint then hidden, a first boost makes no new nodes). **Not run yet** (written from the cloud session; run the suite in the editor).
- **To try:** enter rail, boost: no hitch on the first boost; leave and come back, boost again. If the very first boost of the session still hitches slightly, the warm-up draw isn't reaching the renderer (it should, at alpha 0.004); a general shader warm-up at boot (effects, Surge, screen shaders) is the next step.

## Hitch logger (2026-11-24)

- **`HitchLog`** (`game/hitch_log.gd`), added by the debug HUD (debug builds only): every frame over **25 ms** is logged with what happened in it: nodes added (count and top types), effects played (`fx`), sounds started (`sfx`), lighting redraws (`air`: apply / redraw), nodes the play-layer lighting picked up (`adopt`), video memory and objects added, and the frame's script and physics time. A name marked **`*`** is its first time in this area, so first-time costs (a shader compiling, a pool filling) stand out. The first 3 frames in an area and paused frames (transitions) aren't counted.
- **Where:** the Output panel (`HITCH …`) and **`res://reports/hitches.log`** when run from the editor (`user://hitches.log` otherwise), with a header each time you enter an area. `reports/` is gitignored. F1's readout shows the count and the last one.
- Hooks: `Fx.play`, `Sfx.start`, `Area.apply_air` / `show_air` / `_adopt` call `HitchLog.note()`; it returns at once when the logger isn't running (release builds, the editor, tests).
- Tests: `tests/test_hitch_log.gd` (the line's contents, what's left out, the first-time mark once, off notes nothing). **Not run yet.**
- **To try:** F6 an area, play a few minutes the way the hitches showed up, then look at `reports/hitches.log`.
- **First log (2026-11-24):** no hitch listed anything happening (no nodes, effects, sounds or lighting redraws), so they aren't first-time costs. But **script time was 11–13 ms per frame in rail** (of 16.7 at 60 FPS), which leaves little headroom. Added: a **baseline** line every 5 s (average and worst frame, average script and physics, FPS, node count) and **paused / unpaused** lines; the frames right after unpausing aren't counted as hitches. The debug HUD now skips its work while hidden (it searched the whole area for wave spawners every frame, F1 or not).
- **Correction (second log, 2026-11-24):** the "script" number was `Performance.TIME_PROCESS`, which includes waiting (it often read more than the whole frame), so it's gone from the log. The editor's Profiler gives the real numbers: **frame time 6.0 ms, script 1.2 ms** (physics frame 8.33 ms is the 120 Hz tick interval, not a cost). The CPU has plenty of room at 60.
- **What the log shows:** a steady 16.7 ms average (60 FPS); pausing makes no difference; most "hitches" are **25 ms**, half a 60 Hz frame late, i.e. one 120 Hz refresh late: Max FPS 60 caps by waiting, not by syncing to a 120 Hz screen, so a frame sometimes lands a refresh late (a small judder with nothing slow). A few real spikes (93, 55, 41 ms) with nothing listed; one freed 23.7 MB of video memory after an area change (the last area's images).
- **To try:** the display at a fixed 60 Hz (fullscreen): if the judder goes, it's the 60-on-120 timing. And `Stretch → Mode → viewport` (draws at 1920×1080 and scales up: far fewer pixels on a Retina screen) at Max FPS 120: if 120 holds smoothly, the limit was the GPU drawing at full Retina resolution (`plans/performance.md`).

## L3: light sources (2026-11-24). Stop for Chris.

- **`LampLight`** (`areas/pieces/lamp_light.gd`): a real `PointLight2D` drawn by a new **`light()` in `fx/depth.gdshader`**: bands (1–3) with halftone fringes, rims on edges facing the lamp (outline and past lines), line treatment black / colour-hold / bleed. Settings on the lamp: radius, strength, bands, edge, dot size, rim width, line distance, line mode, hold, `shadows`, `halo`, `always_on`. Its falloff is its texture's alpha (shared radial texture; `radius` sets the scale).
- **Per-lamp settings in the Compatibility renderer:** `light()` has no per-light uniforms, so the area's **`Lamps`** (`areas/lamps.gd`, made by the first lamp) writes an 8-row table onto the lamp-lit materials each frame, and each lamp's **energy (1–8) says which row** it uses. More than 8 lamps share row 8.
- **What lamps light:** the play layer and layers within 300 of it (light mask bit 2, `LAMP_MASK`), not far layers, glow nodes or things with their own material. A lamp brings back the colour **as drawn** (before the time of day), tinted by its colour, so at night it reads as light on the form.
- **Time:** a lamp's strength follows the time's glow (off by day, full at night) unless `always_on`. Its **LampGlow halo** is the source (made automatically; skips the light, as a glow node).
- **Terrain shadows** (while playing): `LightOccluder2D`s from the area's solid collision polygons cut the lamps off behind terrain, and each lamp with `shadows` gets **hatched shadow shapes** (`fx/hatch.gdshader`, diagonal world-space lines that thin out with distance and fade with the lamp) behind the play layer. Rail's play layer is sprite art with no solids, so **rail casts no shadows**; wave, town and room do.
- **Limits (Compatibility):** `max_lights_per_object` **8**, `max_renderable_lights` 32, 2D shadow atlas 2048. Lamps also stop at 8 rows (above). Many small lights should be LampGlow dots, not real lights.
- **Found:** the Compatibility renderer has no `TEXTURE_PIXEL_SIZE` in `light()` (the shader failed to compile); it's passed from `fragment()` in a varying, with the as-drawn colour and its line key.
- **Checked:** a scripted test (a sprite through the depth shader with one lamp) brightens under the lamp; wave at midnight with a lamp over a ledge: near pillars lit, the ledge's shadow wedge dark, hatching at the edges. The default halo was too big; it's now small (≤ 48 px, 5 px dots). Not placed in any area (rail / town are yours to place in).
- Tests: band edges at the right distances (2 and 3 bands, a halftone fringe), rims facing the lamp lit / past the rim width / facing away not, line treatments (black leaves a keyed line unchanged), shadow shapes (behind a box in shadow, in front and off to the side not), brightness by glow and `always_on`, Lamps' table (rows by energy, far layers left out). All L3 tests pass. Full run: **201 of 203**; failing: the old world editor one, and the other session's new `test_afterimage` (`test_warm_up_ghost_is_faint_and_then_hidden`, a value equal to its limit), not from this.

**To try:** at night (`[` `]`), add a **LampLight** (Add Node → LampLight) as a child of `0 play` (or a layer within ±300) next to some art in rail, and next to a ledge in wave or town for a hatched shadow; F6. Try bands 1–3, line mode, `always_on`.

**Next:** L4 (the day and night town).
- **Shadows are halftone dots now** (2026-11-25, your call): `fx/hatch.gdshader` draws a screen-grid dot pattern (offset rows) that shrinks away from the lamp; lines are still there as `shadow_pattern = LINES`. Per lamp: `shadow_pattern`, `shadow_dot_size` (10 screen px), `shadow_ink`; they apply when the lamp's shadow is built (entering the area, or the lamp moving). **Fixed on the way:** the shader worked out the distance to the lamp from `MODEL_MATRIX`, which doesn't match the lamp's position in this renderer (the pattern grew away from the lamp); each corner's closeness to the lamp now comes from GDScript in the shadow polygon's vertex colours (`Lamps.closeness`, tested).
- **Later (Chris, 2026-11-25):** lamp shadows are good enough for now; still to do: **soften the edges**, **bigger dots**, **darker and denser closer to the light**.

## L4: the day and night town (2026-11-25). Stop for Chris.

- **`ActiveWhen`** (`areas/pieces/active_when.gd`): a child node that limits its parent to a time: day (7–18), dusk (18–21), night (21–7), dusk and night, not night, or an hour range (wraps past midnight). Outside it the parent is hidden, stops (process off: bodies, sounds and enemies stop) and **leaves its groups** (doors and NPCs can't be used). `hide` off keeps it drawn (a locked door). Held areas set it once on entry (the clock is stopped); live areas fade it in and out over 1 s. NPCs fade; they don't walk off yet. In the editor an inactive parent is drawn faint at the cycle's `preview_hour`.
- **`TimeRules`** (`areas/pieces/time_rules.gd`, first in Pieces): at night a peaceful area can allow fighting (`fight_at_night`, your call: weapons out, prowlers are real enemies) and play `night_music`. Done by switching the area's `category` while it's night (no change to `area.gd`).
- **`RestSpot`** (`areas/pieces/rest_spot.gd`): Use rests until night (by day) or until morning (dusk / night): the clock jumps (21:30 or 8:00) and you wake at its entrance through the usual fade, so the area is entered fresh at the new time. Found by a new **`usable` group** in `game/areas.gd` (anything with `use_range`, `prompt`, `use`).
- **The town at night** (`areas/town.tscn`): the merchant and Heavy Momma by day only; the room door locked at night (still drawn) with a **Closed** sign; **20 lit windows** on the -300 houses (glow, dusk and night); **7 lamps** on the lamp posts (off by day); a night-only NPC, **Night Watch** (no drawing yet); **3 prowlers** (2 crawlers, a drifter) at night; Wanda stays out; **`ravine`** at night instead of the town music; an **inn bed** (`Rest_inn`, wakes at `Entrance_inn`).
- **Checked** (a scripted run): entering town at 12:00: peaceful, town music, merchant there, no prowlers, windows dark. Resting at the inn: wakes at 21:30, fighting allowed, `ravine`, Night Watch and Closed sign out, prowlers there, windows lit; the render shows the windows, lamp halos and the lamps' light on the houses. That run went through town and saved your progress (room / entrance / hour put back as they were).
- Tests: windows at each time (inside, outside, the ends, past midnight, hour ranges), a held area's nodes following its entry time (and the clock not moving them), a locked door staying drawn but unusable, rest times, the night category rule, the town's night pieces. `test_talk_box` now checks the three drawn NPCs only (the Night Watch has no drawing). Full run: **207 of 209**; failing: the old world editor one and the other session's `test_afterimage`.

**To try:** F6 town by day (talk to the merchant, the door works); rest at the bed (left of the merchant's house): night town, Closed sign, prowlers, Night Watch, `ravine`; rest again: morning. In the editor, `content/day_cycle.tres` → `preview_hour` 22 shows the night version faintly.

**Next:** your call (L5 underground is "later" in the plan).
- **Shadow contrast** (2026-11-25): solid right behind the terrain, falling off fast to nothing at the far end. The shadow shapes' vertex colours now carry where the shadow starts (red: 1 at the terrain edge, 0 at the far end) as well as closeness to the lamp (alpha); coverage = start^`shadow_contrast` (new per lamp, default 2.5), a bit more near the lamp; full dots are 1.5 cells wide so they merge into solid; default dot size 12. **Also fixed:** shadow shapes now live under the area in world space (they were inside the play layer, which is scaled about the camera on the first frame, so a lamp's first shadow could land in the wrong place), and a lamp's old shapes are freed explicitly when it moves.

## P1: sparks that look like sparks (2026-11-25). Stop for Chris.

- **`STREAK` particle:** a tapered stroke along its velocity, `streak` seconds of travel long (at least its size), half-width = size, so it shrinks to a teardrop dot as it slows. Drawn as a baked texture (`Fx.STREAK`, made at startup like `DOT`), stretched and turned: textured quads, no polygons.
- **Ink underlay:** a streak with `outline` > 0 gets a longer, wider ink streak under it. All underlays draw before any core, so one spark's ink never covers another's core.
- **Collisions** (any particle kind): `collide`, `bounce`, `friction`, `bounces`. Uses `area.solids` (Fx finds it at its first step); the step is tested in cell-sized pieces; the normal comes from the new `Solids.normal_at`. Out of bounces, it stops where it is and lives out its life. The particle step is now a static `Fx.step_particle` (P3's AmbientEffect will reuse it).
- **Tint:** new `tint` (0–1): the caller's colour tints `colors` (white becomes the caller's colour, ink stays ink), so ice and weapon-coloured sparks keep their colour on top of the white → yellow → orange → ink gradient.
- **Embers needed one new setting:** the caller's `count` replaced *every* emitter layer's burst, so 14 sparks meant 14 embers. New **`count_share`** (default 1): a layer takes count × share; the fractional part rounds at random.
- **Shader warm-up:** `Fx` draws the group shader, refract, both screen shaders and the streak texture once at load (1 px, alpha 0.004) and loads `sparks.tres`.
- **Content:** `sparks.tres` uses streaks with ink underlays, 1 bounce, and the white → yellow → orange → ink gradient (tint 0.5), plus an ember layer (a quarter of the count, long-lived, on the flow field, rising slightly, ending on ink). `spark-spray.tres` uses streaks, 2 bounces and an ink end; embers by host speed replace the ghosts. Callers are unchanged.
- **Effect lab:** a **Ground** checkbox: a floor 90 px under the effect that colliding particles bounce off.
- **Debug:** **F6** in game plays 500 sparks at the player (shown in the F1 readout).
- **Checked** (a scripted windowed run on a cream ground): streaks read well with the ink edge. A 500-spark burst (~630 particles with embers) costs a few ms over the frame baseline (~24 ms vs ~21 ms in that window), with no spike. The only slow frames left were the window starting up; they show up with no sparks too. I couldn't check the hitch log's first-hit `fx` entries in a real fight: play a bit and look at `reports/hitches.log`.
- Tests (`tests/test_particles.gd`, 9): streak length and its minimum, a floor bounce (bounce / 1 − friction), leaving a surface unchanged, the floor normal, a hit bouncing back up, out of bounces it stops and stays, collide off passes through, `count_share`. Full run: **216 of 218**; the same two failing as before (world editor, afterimage).

**To try:** playground or rail: shoot walls and enemies (bullets' sparks now streak and bounce off the floor); F1 then F6 for the stress burst; in the Workshop's Effects, open `sparks` with Ground on and tune `streak`, `bounce`, `bounces`, `tint`.

**Next:** P2 (dirt and debris: shards, settling, lit effects).

## P2: dirt and debris (2026-11-25). Stop for Chris.

- **`SHARD` particle:** 6 jagged pieces (4–6 corners) baked at startup (`Fx.SHARDS`, seeded so they're the same every run), white with an ink edge so a tint leaves the edge dark. One is picked per particle; with `turn` = Spin they tumble.
- **Settling:** `rest_speed` and `rest_time`. A colliding particle slower than `rest_speed` after a hit (or out of bounces) stops there. Its curves hold where they were, it lies there for `rest_time`, then turns to ink and fades (0.6 s: ink first, then out).
- **Landing effects:** `on_land` (an EffectDef) plays where a particle first hits, along the surface's normal, at most `on_land_max` times per play.
- **`EffectDef.lit`:** lit effects draw under a new lit node in `Fx` that uses the play layer's light material (`Area.play_material()`, a new getter). An effect with its own shader stages (the dust puff's halftone) puts the light material on its particles, inside its CanvasGroup. Default off, so existing effects don't change.
- **Content:** `debris.tres` (lit): shards with gravity, spin, 3 bounces, settling after 1.4 s, up to 4 landing splats, plus fine grit that settles at once. `land-splat.tres` (lit): a small ink splat. `dust-puff.tres` (lit): growing DOTs through the halftone stage (cut). The puff's opacity is kept under 0.6 so the dots show; at full opacity the cut halftone merges solid.
- **Hooked up:** `Combat.terrain_hit(p, reach, power, dust)` throws debris (and a dust puff) off the nearest terrain edge along its normal. **Every blast** (`Combat.explode`) calls it within ¾ of its radius; **shots hitting a wall without a blast** chip off 2 pieces (no dust). **Heavies** have no terrain hit of their own (they cut shots and hit enemies), so nothing to hook there; their blasts go through `explode`.
- Fx's warm-up now also loads debris, dust-puff and land-splat and draws the shard textures once.
- **Checked** (a scripted run in wave, a blast against the floor ledge at 12:00 and 23:00): shards fly, bounce and settle on the ledge, turn to ink and go; grit and splats land; the puff is dotted at its edges; at night the puff and debris are dimmed with the terrain while the blast's sparks still glow. No hitch from the effects (the big frames I first saw were my screenshot saves).
- Tests (5 more in `tests/test_particles.gd`): a slow particle settles and is gone after `rest_time` + the fade; the settle look (ink, then out); `on_land` once per particle and capped per play; a lit effect goes to the lit group and an unlit one doesn't; the shard textures exist and differ. Full run: **221 of 223**; the same two failing (world editor, afterimage).

**To try:** wave or town: bomb a wall or the floor (any blast weapon), shoot walls with a primary (chips), then `]` to night and do it again. In the Workshop's Effects: `debris` with Ground on (bounces, `rest_speed`, `rest_time`); `dust-puff` (its halftone `size` and `strength`, the alpha curve).

**Next:** P3 (scenery emitters: AmbientEffect, polygon and edge emitters, glints).

## P3: scenery emitters and polygon shapes (2026-11-25). Stop for Chris.

- **`AmbientEffect`** (`areas/pieces/ambient_effect.gd`): place it anywhere (a depth layer, the play layer, a moving thing) and it loops an effect in place. Its particles live and draw in its own space, so they move and parallax with it and take its layer's light and haze. An unlit effect joins the glow group. Settings: `effect`, `playing`, `cap`, `sleep_off_screen` + `margin` (no stepping or emitting while its shape is off screen), `shape` (a Polygon2D; default the first Polygon2D child, hidden while playing, so it shows in the editor as a guide), `from_solids`, `hit_solids` (colliding layers hit the area's solids: play layer only; off for depth layers). `on_land_max` counts per second here. ActiveWhen works as is.
- **Fx refactor for sharing:** `Fx.emit_into`, `Fx.rate_count`, `Fx.step_particle`, `Fx.draw_group` are static now; Fx and AmbientEffect both use them (no copies).
- **Polygon emitters** (`From = Polygon`, `EmitShape` in `game/emit_shape.gd`): inside (triangles picked by area, a uniform point) or on edges (`from_edge`: picked by length) with a facing filter (`edge_facing` in degrees, 90 = down; `edge_tolerance`). **`Aim.NORMAL`** (out of the edge) and **`Aim.ALONG`**. With **`from_solids`**, the area's solid outlines in view are the shape (looked up 4× a second).
- **`hang` / `hang_plus`:** a particle stays still (growing) before it moves: drips gathering.
- **`GLINT` particle:** a baked 4-point star whose size pulses in and out over its life.
- **DRIP takes `outline`** now (an ink edge under it), so drips read on the art.
- **Content:** `drips.tres` (down-facing edges, a hang, then gravity, ink-edged DRIPs, lit, a `drip-splash` on landing), `drip-splash.tres`, `sequin-glints.tres` (glints inside a polygon, glowing).
- **In rail:** `Layers/-300/Drips` (a hand-drawn shape along the bottom of the -300 rock: parallaxes, lit); `Layers/0 play/Drips_solids` (`from_solids`: drips under every rock with solids, splashing where they land on solids); `Pieces/Npc_sequins` at (260, 520) near the start, with `Sequins` glinting on a `Dress` polygon. NPCs are a drawn placeholder with no rig, so the glints sit on the NPC (they move with it), not on a rig part. **This commit includes your uncommitted rail edits** (the three rocks with collision polygons in the play layer); the solids drips use them.
- **Checked** (a scripted windowed run in rail): emitters off screen report asleep and don't step; the solid rocks' drips hang and fall with their ink edges; the -300 drips run while their rock is near the view; glints show as stars on the NPC. Drips started out too faint (1.6 px, no edge), so they're now 3 px with an ink edge at 6 a second; tune in the lab or on the node. I didn't take a hitch-log baseline for "off-screen costs nothing" (the sleep test covers the logic; the F1 readout and `reports/hitches.log` will show it in play).
- **Found (not from this):** `lamp_light.gd:51` logs `Parameter "t" is null` (`texture_remove_from_texture_atlas`) once in windowed runs of rail.
- Tests (`tests/test_emitters.gd`, 10): inside sampling uniform by area (an L), edge sampling by length, the facing filter, outward normals for both windings, `Aim.NORMAL` points out, `in_rect`, `awake`, an off-screen AmbientEffect doesn't step (and does once sleep is off), particles live in the parent's space, hang then fall. Full run: **231 of 233**; the same two failing.

**To try:** rail: watch under the rocks near x 4700–5000 (drips from solids) and the -300 rock near x 2000 (parallax drips); `]` to night (they dim). The Sequins NPC is next to the start. In the inspector, pick the `Drips` node to change its shape or the effect's `rate`, `hang`, `size`.

**Next:** P4 (wind).

## P4: wind (2026-11-25). Stop for Chris.

- **Wind per area** (`Area`, export group **Wind**): `wind_direction` (degrees, 0 = right), `wind_strength` (px/s), `gust_strength` (0–1), `gust_scale` (px), `gust_speed` (px/s). **`Area.wind_at(p, t, …)`** is a plain static function: the base wind × (1 ± gusts), with gusts from noise over position and time, moving downwind at `gust_speed`. `Area.wind_clock()` is the one clock everything reads it by, so a gust is in the same place for every effect. Grass, cloth and vines can read `wind_at` later.
- **Effects take it:** `EffectLayer.wind` (0–1, more allowed) adds that share of the wind like `drift`. Fx passes the area's wind; AmbientEffect turns it into its own space (a scaled or parallaxed emitter is pushed by the same world wind).
- **Shares set:** drips 0.3, dust-puff 1, embers (sparks, spark-spray) 0.5; sparks, shards and grit 0.
- **Effect lab:** Wind °, Wind px/s and Gusts settings; an arrow at the top left of the preview shows the wind there (its length follows the gusts).
- **Content:** `motes.tres` (tiny lit DOTs inside a polygon, on the flow field, `wind` 1). In rail: wind 45 px/s to the right, gusts 0.8, 500 px across, travelling 240 px/s. A `Motes` AmbientEffect in `-100` near the start (x ~620) with a slanted `Sunbeam` shape, by day only (ActiveWhen).
- **Checked** (a scripted run in rail at 12:00): the motes' mean drift follows the wind where they are, slowing to ~18 px/s as a calm patch passes and back up to ~50 px/s with the next gust (a little behind the wind at the emitter, since the gust travels through them).
- Tests (`tests/test_wind.gd`, 7): no gusts is the base wind everywhere; with gusts, near points alike and far ones different; gusts travel downwind at `gust_speed`; `wind` 0 ignores it; `wind` 1 adds the whole wind (0.3 adds 0.3); a 2× emitter is pushed half as far in its own space. Full run: **237 of 239**; the same two failing.

**To try:** rail by day next to the start: the motes in the sunbeam drift right in pulses; the drips under the rocks lean a little. On the rail root (inspector → Wind): try strength 0 (still), or gust strength 1 with a small scale (gusty). The beam's shape is `Layers/-100/Motes/Sunbeam` (hidden while playing). At 45 px/s many motes drift out of the beam before they fade: lower the wind or the motes' `life` if that's too much.

**Next:** P5 (dust clouds and a smoke column).

## P5: dust clouds and a smoke column (2026-11-25). Stop for Chris. (Last particles milestone.)

- **The group shader takes the layer's look:** `fx/group_effect.gdshader` now has the depth shader's look uniforms under the same names (lit, tint, light gradient, brightness, saturation, shadow, haze colour or gradient, amount). `AtmosphereDef.set_look` drives it as is; the light step and haze run after the stages (the outline ink takes the haze too). Off by default, so existing effects are unchanged.
- **The area feeds it:** `Area.track_look(material, item)` / `untrack_look`. Like masked items, the material gets the look of the layer `item` is in, and follows the clock. An AmbientEffect whose effect has shader stages draws its particles inside a CanvasGroup running them and, if lit, tracks its look. Fx's statics `shader_group`, `stage_into`, `feed_group` are shared with Fx's own effects.
- **Sine path:** `wave_amplitude`, `wave_grow` (px/s of age), `wave_frequency`. The sway is across the particle's first direction, 0 at birth whatever its phase. **`flow_over`** (a curve over life × `flow_strength`) is what lets the smoke curl only near the top. A curve could drive it, so it was a small addition.
- **Content:**
  - `smoke-column.tres` (lit): DOTs rising with a growing sway, merged by **metaball**, an ink **outline**, a **halftone** shade, **posterized** to 3 levels, `wind` 1, flow rising late in life.
  - `dust-cloud.tres` (lit): a swirl merged by metaball, outlined, posterized. Particle colours are neutral greys, because posterize rounds each channel and turned warm greys red; the light gives them colour.
- **Hooked up:** `Combat.terrain_hit` adds a dust cloud for big blasts (power ≥ `BIG_BLAST` 1.2, so blast radius ≥ 72) along with P2's debris and puff.
- **In rail:** `Layers/-300/Smoke` on top of the -300 rock (x ~2045, y 790), with that rock's drips underneath.
- **Checked** (scripted windowed runs):
  - Rail at 12:00: one inky outlined column, halftone-shaded, leaning downwind.
  - Rail at 23:00: dark blue and hazed with the layer.
  - The column shows bands of colour by height. That's the -300 layer's light gradient (the art behind it gets the same).
  - Wave, a radius-100 blast against the ledge: the dust cloud forms with the debris.
  - No shader errors, no hitch.
- Tests (`tests/test_smoke.gd`, 5): the wave offset is 0 at birth (any phase), grows with `wave_grow`, and is 0 without amplitude; the group shader has the look uniforms; a lit look reaches an AmbientEffect's group material (night at -300: lit, haze amount, tint); a smoke particle leans a second's worth of wind and still rises. Full run: **242 of 244**; the same two failing.

**To try:** rail near x 2000: the smoke column (watch it lean and pulse with the gusts), then `]` to night. Wave or town: a big blast weapon against a wall for the dust cloud. Tune in the Workshop's Effects: `smoke-column` (rate, sway, blur and threshold, posterize levels).

**Next:** the particles plan is done. Not in it (later plans): shader-only scenery (rain, fog, waterfalls), occlusion, the verlet core (vines, cloth, ropes, which can read `Area.wind_at`), grass, water, speed lines, painted masks.

## SW1: the water's surface and look (2026-11-25). Stop for Chris.

- **`SpringRow`** (`game/spring_row.gd`): the surface as columns with a height and a velocity. A step springs each back to rest (`stiffness`), damps it, then spreads to the neighbours `passes` times. Ends have nothing beyond them, so waves bounce back. Steps a window of columns (`step(from, to)`), with `is_calm`, `settle`, `energy`, `height_at_column`.
- **`Water`** piece (`areas/pieces/water.gd`, `@tool`): surface `left`, `right`, `surface_y`, and `depth` below it. Springs at a fixed 60 steps a second (physics is 120). Only the columns in view ± 640 px step, and none while they're calm (then they're set exactly to rest). `height_at(x)`, `surface_at(x)`, `covers(x)`, `Water.at(tree, x)`; `poke(x, strength)` is the debug push (SW2's `disturb` replaces it). Draws at rest in the editor.
- **The look** (`fx/water.gdshader`): the body is one triangle strip from the surface down; surface → deep colour in `bands` bands with halftone fringes, a foam band under the surface, what's behind seen bent (clearer near the surface), and the black ink line (`Area.OUTLINE_PX` wide). It takes the play layer's look through `Area.track_look`, on the water's own colour only (what shows through was already lit). The body and line are internal children, so nothing is saved into the scene and the area's light leaves the shader alone.
- **Defaults tuned** away from the plan's: stiffness 0.006, damping 0.003, spread 0.2, **passes 2** (the plan's 4 passes at 0.2 flattened a poke into a 3 px swell within half a second). A wave now travels ~240 px/s and is still clear after 2 s.
- **In rail:** `Layers/0 play/Water`, x 0–7200, **surface y 800** (840 left the rocks' bases above it), depth 200, `deep_at` 110 (only ~100 px of water is on screen), absolute z 10 so it draws over the player and the play layer's rocks.
- **F9** pokes the water under the player (shift+F9 pulls it up).
- **Checked** (a scripted windowed run in rail): bands, halftone and the rocks bent through by day; dark blue at 23:00; a poke makes a wave that travels off both ways. Cost is in the noise (process time ~7–8 ms with waves, water off or calm). A 300-column step is ~0.18 ms.
- Tests (`tests/test_water.gd`, 8): still water stays flat; a poke reaches both neighbours alike on the next step; damping drains the energy; a wave bounces off an end (a short row keeps its energy where a long one lets it go); calm only when every column rests; a window steps only its columns; height between columns is their blend (and `Water.height_at`); the idle wobble is 0 without amplitude. Full run: **250 of 252**; the same two failing.

**To try:** rail, fly down to the water and press F9 a few times (move along and press again to watch waves meet and bounce). `]` to night. On `Layers/0 play/Water`: `surface_y`, colours, `bands`, `halftone_size`, `refraction`, `clear`, and the springs (`spread` for speed, `damping` for how long they last).

**Next:** SW2 (things make waves and splashes).

## SW2: things make waves and splashes (2026-11-25). Stop for Chris.

- **`Water.disturb(x, width, strength)`:** a soft cosine bump of pushes, most under x, capped at `MAX_PUSH`. `SpringRow.push_bump` does the work. F9 now pokes through it.
- **The area knows its water:** `Area.waters` (each Water adds itself) and `Area.water_at(x)`. Water answers `surface_global(x)`, `is_below(p)`, `spans(x)`.
- **Bodies** (the player and live enemies, watched by the Water itself from their positions):
  - **Crossing** the surface: a push by vertical speed (`crossing_push`, down going in, up coming out, bigger bodies harder) and a splash sized by speed (`splash_power`; none under 60 px/s).
  - **Wake** within 90 px under the surface: pushes behind them and small drops.
  - **Skimming** within `skim_height` (50 px) above it, faster than `skim_speed` (200 px/s): spray, a downwash push and a skim loop whose volume follows how close and fast you are.
  - A jump of more than 240 px in one step (a spawn, a door) doesn't splash.
- **Shots** stop under the surface (`Bullets._in_water`) with a small splash and a push. A blast shot blows there instead, and **`Combat.explode`** gives any blast within its radius of the surface a big push and a big splash (`Water.blast`, `blast_push` 10).
- **Particles:** Fx particles that `collide` stop at the surface, with a tiny push each and a tiny splash for the first 6 per step. **Shards sink** (slowing to 45 px/s, inked after 0.5 s, then fading). Sparks and drips end there. (AmbientEffects don't meet the water yet, so rail's drips still fall through it. That's SW4.)
- **Content:** `splash.tres` (inked drip droplets and a few blobs; `splash()` passes the count by power), `splash-ring.tres` (a ring squashed flat with the new shape-layer **`flatten`**), `spray.tres` (mist and drops, wind 0.5), `wake.tres`. All lit.
- **Sound:** `water_splash` (3 variants), `water_splash_big` (2), `water_skim` (a loop), from new recipes in `tools/sfx_gen.py`.
- **Not in:** heavy pickups. Pickups here are small magnet drops with no weight, so there's nothing heavy to splash.
- **Shots fired under the water stop at once.** That's simple and matches the plan, but SW3 may want shots fired underwater to travel.
- **Checked** (a scripted run in rail at 12:00):
  - A 900 px/s dive: a splash with a flat ring, the player seen through the water, waves off both ways.
  - Skimming at 700 px/s: a spray trail behind.
  - Six shots down: small splashes.
  - A radius-90 blast at the surface: a splash column and a deep wave rolling off along the rail, and its debris sinking as ink.
- Tests (`tests/test_water.gd`, 5 new, 13 in all): disturb is most under x and fades to 0 at the bump's edge (capped); a crossing's push follows the vertical speed's sign and size; skim is true only just above the surface; in test_area, a shot through the surface is stopped while a level one flies on; a shard sinks below the surface and fades as ink (one splash), a spark ends there. Full run: **255 of 257**; the same two failing.

**To try:** rail: dive in and out fast, then skim along just above the water with boost. Shoot down into it, and throw a bomb (or a big heavy) at the surface. On `Layers/0 play/Water` → Splashes: `skim_height`, `skim_speed`, `cross_push`, `blast_push`. The effects are in the Workshop's Effects as `splash`, `splash-ring`, `spray`, `wake`.

**Next:** SW3 (being in the water).

## SW3: being in the water (2026-11-26). Stop for Chris.

- **Tune → Water:**
  - `water_drag` 0.55: top speed in water is that share of normal.
  - `water_lift` 70 px/s: a push back up.
  - `water_boost` 0.4: boost keeps that share of its extra, so 1.5× becomes 1.2×.
  - `water_accel` 6: in water, movement eases toward the stick instead of snapping, so you carry speed in when you dive.
  - `water_blend` 24 px: the change from air to water, centred on the surface.
- **The rules are static and tested:** `Water.submerged(y, surface, blend)` (0 above the zone, 1 below it, straight through it), `Water.water_target` (drag and lift scaled by it), `Water.water_boost`, `Water.submerged_in(area, p, blend)`.
- **Player:** slowed and lifted in water. It floats up to just above the surface (the top of the blend zone) and rests there.
- **Enemies:** non-swimmers move only `water_drag` as far under water. Only their movement is slowed; their shots and timers keep their pace. A new **`EnemyDef.swims`** flag (off by default) lets swimmers ignore it.
- **Look:**
  - The player and enemies are tinted toward the water's new **`under_tint`**, by how far under they are.
  - **Bubbles** (`bubbles.tres`) trail the player from 3/4 under. They rise, sway, and pop at the surface as a tiny flat ring, through a new particle flag **`EffectLayer.in_water`** (the particle ends where it leaves the water).
  - New **`clear_deep`** on the water (0.35): how much shows through in the deep. It was a fixed 0.08 in the shader, which hid the player 70 px down in rail.
- **Sound:** **`Sfx.muffle(k)`** puts a low-pass on the SFX and Music buses, from 20 kHz down to 650 Hz fully under. It's added to the buses the first time, and it opens again on death or on leaving the area.
  - **It follows the player, not the camera's centre** as the plan said: rail's camera stops at the area's bottom and its centre never goes under the surface.
- **Checked** (a scripted run in rail, 12:00, surface at 800):
  - Dropped at y 880 with no input: it rises at 67 px/s and settles at y 788 (the top of the blend zone).
  - Holding right near the surface: 264 px/s, against 380 in the air.
  - The muffle goes on at 650 Hz under water and off in the air.
  - Bubbles and the tinted player read through the water.
  - I didn't check enemies in the water by eye (rail has none placed).
- Tests (`tests/test_water.gd`, 6 new, 19 in all): top speed in water is `water_drag` of normal (and boost damped); above the blend zone it's normal; at rest under water it drifts up; halfway through the zone gives halfway values with no jumps; the muffle's cutoff runs 20 kHz → 650 Hz; a bubble pops at the surface. Full run: **261 of 263**; the same two failing.

**To try:** rail: dive in and swim about (with and without boost), let go under water and float up, come out slowly and fast. Listen for the muffle. Lure an enemy in after you. Tune it in Scene → Remote → Tune (Water group), and on the water: `under_tint`, `clear_deep`.

**Next:** SW4 (chop, floaters, bubbles from below, drips into the water, lamp reflections).

## Playtest notes: spring water (2026-11-25)

- **Overall:** a fun effect; keep it.
- **Feel:** reads more like **jelly than water** (still fun). To make it more watery later: less `spread`, more `damping`, higher `stiffness`, smaller pushes per disturbance.
- **Bombs** should **sink into the water with a bubble trail** after the surface, not stop there. **The player** should trail bubbles under water too.
- **Bug:** the player makes **splashes at the surface even when far below it.** Splashes and surface pushes should only come from crossing the surface or being close to it.
- **Where it's going:** an ocean would be shallow and not need much interaction; the likelier use is a **thicker, non-water element** (goo, tar, Ink, a Warp substance), where the jelly feel helps. Keep the `Water` piece general: colours, feel and splash effects per piece.
- **Style note (2026-11-26):** not everything needs halftone. Halftone is a tool, not a default; `plans/wisps.md` tests effects without it, and brush-like effects come next.


## SW3b: shooting and bombs under water (2026-11-26). Chris's ask after SW3.

- **Shots no longer stop at the surface.** Crossing it either way splashes and pushes the water (`Water.shot_cross`). A bomb or other falling shot makes a bigger splash.
- **Under water** (`Bullets._water_step`, a new per-shot `_wet`):
  - Shots slow by `Water.shot_drag` (1.4 a second) and are spent below 50 px/s, with a puff of bubbles and no blast.
  - Falling shots (bombs) stop falling and sink toward `Water.sink_speed` (110 px/s).
  - Everything trails bubbles (`bubble-trail.tres`; bombs more often; at most 8 puffs a step).
  - Primaries, specials, bombs and enemy shots all work this way. Shots fired under water start out wet.
- **Bombs under water blow only when they hit something** (an enemy, a wall). Their life stops running out under water, and one that leaves the view there is simply removed: no blast, no bomblets.
- **Blasts under water** throw a burst of bubbles (`bubble-burst.tres`). Within their radius of the surface they still make the big splash and push.
- **Checked** (a scripted run in rail): crystals fired under water travel on and slow down. A bomb dropped in splashes big, slows from ~430 to the 110 px/s sink speed, trails bubbles and leaves the screen without blowing.
- Tests: the old "shot stops at the surface" test is now two:
  - Shots from the air and fired under water both go on, slowed, and are spent with no blast.
  - A full-charge bomb in water sinks at the water's pace, doesn't blow when its life runs out, and leaves the view with no bomblets.
  
  Full run: **262 of 264**; the same two failing.

**To try:** rail: dive in and shoot (primary and special), throw a bomb into the water from above and from under it, and bomb an enemy or a rock under water. Tune `shot_drag` and `sink_speed` on the water (Splashes group).

## SW4: life on the water (2026-11-26). Stop for Chris. (Last water milestone.)

- **Wind chop** (`Water` → Life: `chop` 4 px, `chop_length` 120 px): waves about `chop` px high per 100 px/s of the area's wind (`Water.chop_amount`), travelling downwind.
  - The wind is sampled along the surface every 8 columns with `Area.wind_at`, so gusts roughen it where they pass, on the same clock as the smoke, motes and drips.
  - The push is scaled by the water's damping, so the height holds whatever damping you pick.
  - While there's wind, the water keeps stepping (it's never calm). That costs ~70 µs a step for the chop, plus the step itself.
  - In rail (45 px/s, gusts 0.8, your damping 0.057): 1–1.6 px at most.
- **`Floater`** piece (`areas/pieces/floater.gd`, a Sprite2D):
  - It rides the surface under it with a spring (`draft`, `bob`, `bob_damp`).
  - It tilts with the slope across its `width`, plus a fixed `lean`.
  - It slides down waves, drifts with `wind_share` of the wind, and stops at the water's ends.
  - The player shoves it. Blasts near the surface throw it (`Water.blast` → `kick`), and it rings the water when it bobs hard.
  - `Floater.pose(water, x, half, draft)` is the tested rule.
- **Bubbles from below:** `bubbles-rising.tres` (an `in_water` emitter) on AmbientEffects with a box under the surface; they pop as tiny rings.
  - **AmbientEffects in world space** (on the play layer at the origin) now pass the area's waters to their particles. Pops and water hits come back through their landings.
- **Drips meet the water** through the same path: rail's `Drips_solids` drips that reach the water end in a tiny splash, a ring and a push. Every particle hitting the water now gets a tiny ring too. The -300 layer's drips are parallaxed, so they stay out of it.
- **Lamp reflections** (`reflections`, on): under each lit lamp (`Lamps.brightness`, so only at night unless `always_on`) within 1.2× its radius above the surface, 8 rows of broken dashes in its colour, drawn added.
  - The dashes ripple with the surface and break and re-form over time, widest and brightest at the top.
  - They use the lamp's on-screen position, so a parallaxed lamp (rail's is in `200`) reflects where you see it.
- **In rail:**
  - Three floating ribcages (`Bone_floating`, `2`, `3` at x ~1800, 3350, 5650; bone-1 / bone-2 on their sides).
  - Three bubble spots (`Bubbles_below`, `2`, `3` near x 1210, 3940, 6175).
  - The lamp near x 6650 reflects at night.
- **Checked** (a scripted run in rail):
  - The floaters sit on the surface at their lean.
  - The chop measured as above.
  - Bubbles rise from the spots.
  - At 23:00 the lamp's reflection shows as broken yellow dashes under it.
  - I didn't watch a drip land in the water by eye. The path is the same `step_particle` water hit the tests cover.
- Tests (`tests/test_water.gd`, 2 new, 22 in all): a floater's height and tilt follow the surface and its slope (and ride up on a bump); chop is 0 with no wind, scales with it, and is bigger somewhere with strong gusts. The bubble pop test is from SW3. Full run: **264 of 266**; the same two failing.

**To try:** rail by day: watch the water move with the gusts, push a ribcage along with the player, bomb near one. `]` to night near x 6650 for the lamp on the water. On the water: `chop`, `chop_length`, `reflections`; on a bone: `draft`, `bob`, `lean`, `wind_share`.

**Next:** the water plan is done. PLAN.md has wisps and terrain next.

## SW5: calmer, subtler water, and a goo setting (2026-11-26). Stop for Chris.

- **The floater runaway is fixed.** Its "bobbing hard rings the water" push fed its own motion back into the surface and grew without end; it's gone. A floater now pushes the water only when something hits it:
  - a blast (`kick`), or
  - the player's **first** touch (not every frame of touching).
- **Floater bob:**
  - **critically damped** (`bob_ratio` 1.0 replaces `bob_damp`; `Floater.bob_damping` = 2 × ratio × √bob);
  - rides the **average** surface across its width (5 samples), eased over 0.15 s;
  - **capped** (`max_bob` 24 px from that surface, `max_bob_speed` 300 px/s).
- **Chop and idle waves are a look now:** added to the drawn height (and what floaters ride), never to the springs. The chop's height is cached every 8 columns around the view each frame, from `Area.wind_at`. Wind no longer keeps the water stepping, so calm water costs nothing again.
- **`WaterFeelDef`** (`defs/water_feel_def.gd`) holds what used to be the water's spring and push settings. The water picks one with **`feel`** (none: calm).
  - Springs: stiffness, damping, spread, passes.
  - Limits: **`max_height`** / **`max_speed`**, clamped in `SpringRow` every step and on every push.
  - **`interaction`**: one scale on every push.
  - Pushes: cross, blast, wake (with **`wake_gap`**), skim, small (particles, drips, floater hits).
  - Chop and its length.
  - Removed from `Water`: `stiffness`, `damping`, `spread`, `passes`, `cross_push`, `blast_push`, `chop`, `chop_length` (rail's old overrides of the first three are dropped).
- **Presets** (`content/water/`, also in the Workshop's library as "Water"):

  | | stiffness | damping | spread | passes | interaction | max height / speed | chop |
  |---|---|---|---|---|---|---|---|
  | `calm.tres` (default; rail) | 0.03 | 0.08 | 0.08 | 2 | 0.3 | 12 px / 3 | 1 px |
  | `goo.tres` (the jelly) | 0.013 | 0.057 | 0.093 | 2 | 1 | 40 px / 20 | 4 px |

  Goo uses the numbers you played in rail, with SW4's push amounts and the wake every step.
- **Splashes far below the surface are fixed.** The wake used to fire anywhere within 90 px under the surface; now it fires only within a body's radius + 16 px under it, every `wake_gap` (0.1 s).
  - Crossings need to get 4 px past the surface (`Water.crossed`), so waves lapping at something resting on it don't splash again and again.
  - Bombs sinking with bubbles and the player's bubble trail were already in (SW3, SW3b).
- **Checked** (a scripted run in rail):

  | | dive at 900 px/s | calm again | ribcage after a radius-90 blast beside it |
  |---|---|---|---|
  | calm | 2 px wave | 0.7 s later | 2.9 px off its surface after 1 s, then 0.1 |
  | goo | 8.6 px | 10.5 s | 5.6, 1.6, 0.7, … 0 over 8 s: settles, never runs away |
- Tests (`tests/test_water.gd`, 7 new, 29 in all):
  - In goo, a kicked floater's bobs each get smaller and it ends within 1 px of rest (the regression).
  - On still water it stays put, its own bobbing never moves the water, and a huge kick stays within `max_bob` / `max_bob_speed`.
  - Calm water is calm again within 2 s of a poke.
  - `interaction` 0 pushes nothing and 0.5 halves a push.
  - No column passes `max_height` / `max_speed` whatever is pushed.
  - In test_area with strong wind, the springs never move but the drawn surface ripples.
  - No splash or wake from a body swimming well below, one splash crossing out, and none from resting on a lapping surface.
  - Also: the Workshop library lists `content/water/`.
  - Full run: **271 of 273**; the same two failing.

**To try:** rail: dive, skim, shoot and bomb the water. It should be small and quick. Bomb next to a ribcage and watch it settle. Then on `Layers/0 play/Water` set `feel` to `goo.tres` for the jelly. Tune the presets in the Workshop's Water list or by opening them; `interaction` is the one knob for "how much does stuff move it".

## Water effect budget (2026-11-26). Chris's ask after SW5.

- **Problem:** a few bombs blowing near the water flooded Fx with splashes, bubble bursts, pops and particle splashes.
  - Measured: three volleys of 6 full-charge bombs onto rail's water took the game to ~46 fps, 49 frames over 25 ms (worst 68 ms), ~800 live particles.
- **`FxBudget`** (`game/fx_budget.gd`): a token bucket, up to `burst` at once, refilled at `rate` a second. Each Water has three:

  | budget | covers | rate / burst |
  |---|---|---|
  | `splash_fx` | splashes: droplets, ring, sound | 8 / 4 |
  | `bubble_fx` | bubble trails, blast bursts (cost 3), pops (cost 0.5) | 14 / 6 |
  | `drop_fx` | particles and drips meeting the surface | 8 / 3 |

  Past the budget an effect is skipped. The waves still get every push.
- Everything water-related now goes through the water:
  - Bullets' bubble trails: `Water.bubbles` (the old 8-a-step cap is gone).
  - Bubble pops from Fx and AmbientEffects: `Water.pop`.
  - Particle splashes: the old 6-a-step cap became `drop_fx`.
- **Measured after:** the same volleys hold 60 fps (300 frames in 5.0 s, worst 16 ms), with live particles peaking at 349.
- Tests: the budget gives only its burst to a flood, refills at its rate, never past the burst, and a pop costs half. A flood of particle hits on the water spends `drop_fx` but still pushes the waves. Full run: **273 of 275**; the same two failing. One run also failed `test_legendaries`, which passes alone and in two more full runs.

**To try:** rail: drop a handful of bombs into the water together; there's still a splash for each of the first few and bubbles, without the slowdown. The rates are constants at the top of `areas/pieces/water.gd` (`SPLASH_RATE` …).

## TR1: the TerrainPiece (2026-11-26). `plans/terrain.md`.

- **`TerrainPiece`** (`areas/pieces/terrain_piece.gd`, `@tool`, a `StaticBody2D`): one scene per terrain object with optional `Back`, `Base`, `Front` sprites and the collision. Starting scene: `areas/pieces/terrain_piece.tscn`; terrain objects are inherited scenes of it in `areas/terrain/`.
- **z offsets, relative to the piece's layer** (checked against `sort_layers` and the play kit, kept as planned):

  | part | offset | on `0 play` (-60) | sits |
  |---|---|---|---|
  | `BACK` | -10 | -70 | over the nearest behind layer (-200 + n, so -193 in rail), under the play layer's other shapes |
  | `BASE` | 0 | -60 | behind fx (-1), the player and shots (0), enemies (-1..+1) |
  | `FRONT` | 120 | +60 | over all of those (the player rig's parts stay well under +60), under the first front layer (200) |

- **`base_over`** puts `Base` at `FRONT`, live in the editor. **`occlude`** (`NONE / OUTLINE / HALFTONE / BOTH / FADE`) and **`occlude_radius`** (default 120 px) are stored only.
- **Warnings:** no `Base` and no `Front`; collision on a piece under a layer whose depth isn't 0.
- **Rocks converted:** `float_rock_001` and `002` moved to `areas/terrain/` as inherited TerrainPieces (same uids; rail and terrain-editing updated to the new paths). `float_rock_001` got a test `Back` (bone-2, small, lower left) and `Front` (bone-1, sticking out upper right). The three rail rocks under `0 play` load as TerrainPieces.
- Tests (`tests/test_terrain_piece.gd`, 6): the three offsets and the `base_over` swap; a Base-only piece applies; Back < Base < fx/player < enemies < Front < 200 on the play layer; toggling `base_over` changes only Base; `float_rock_001` has all three parts. Full run: 5 failures in other suites (`test_light` town night, `test_afterimage`, `test_world_editor` side panel, `test_atmosphere` shader, `test_sfx` game music); the same 5 fail with this change stashed.

**To try:** rail, the rock at the top right (`float_Rock_001`): fly behind the bone sticking out to the right (it covers you), past the bone at lower left (you're over it), and bump the rock. Open `areas/terrain/float_rock_001.tscn` and tick `base_over`: the rock draws over the player. Move the bones where they suit the art.

**Next:** TR2 (part hints in the editor, trace collision from the sprite, how-to).

## TR2: authoring comfort (2026-11-26). `plans/terrain.md`.

- **Part hints:** while a TerrainPiece (or one of its parts) is selected in the editor, each part with art gets an outline and its name: Back blue, Base green, Front orange. Drawn by an internal child at the top z (never saved, not made in game).
- **Trace collision:** inspector group *Trace collision* with a **Trace collision from Base** button. It traces `Base`'s opaque pixels (`BitMap.create_from_image_alpha` + `grow_mask` + `opaque_to_polygons`, largest outline kept) into the `CollisionPolygon2D`, following Base's position, rotation, scale, region and flips and the polygon node's own transform. Undoable (Ctrl+Z). Knobs: `trace_alpha` (0.5), `trace_grow` (2 px), `trace_detail` (6 px; higher = fewer points). Written fresh (WS1's tracer doesn't exist yet); `TerrainPiece.trace(img, …)` is static so wisps can reuse it.
- **How-to** at the top of `terrain_piece.gd` (added in TR1, updated for the button and hints).
- Tests: a filled square in a transparent border traces to the square (±2 px); growing widens it, an empty image gives nothing; a trace into a piece lands round the Base sprite in the polygon node's space. 9 in the suite.

**To try:** make a new rock: right-click `areas/pieces/terrain_piece.tscn` > New Inherited Scene, save it as `areas/terrain/rock_float_05.tscn`, drag `img/terrain/rock-float-5.png` onto `Base`, select the root, press *Trace collision from Base*, nudge points, done. Select `float_rock_001` to see the three outlines. If the button or the outlines do nothing, say so: they rely on the editor registering `EditorInterface` as an engine singleton, which the headless tests can't check.

**Next:** terrain plan done. The occlusion effect (reads `occlude`, `occlude_radius`) is a later plan.

## WS1: the Taken effect (2026-11-26). `plans/wisps.md`.

- **Emit from the host's outline:** new emitter source **`from = Outline`** (`EffectLayer.From.OUTLINE`). `HostOutline.of(host)` (`game/host_outline.gd`) gives the silhouette in the host's space: a Polygon2D child named `Outline` if there is one (hand-drawn, wins), else every visible `Sprite2D` in the host (rig parts included) traced from the texture (`BitMap` alpha → grow 2 px → `opaque_to_polygons`, padded so it grows past the texture edge), merged where parts overlap; else the host's own `outline()` (an `Enemy` without a rig: its body circle); else a circle of `from_radius`. Each texture/frame is traced once and cached; the host-space outline is built when the effect starts, then moved with the host's transform every step (a rig's pose at play time: fine for wisps; a big animating rig would want an `Outline` polygon). Works with `from_edge`, `Aim.NORMAL`/`ALONG`, the edge facing filter.
- **One tracer:** `TerrainPiece.trace` now calls `HostOutline.trace` (keeps the largest polygon as before).
- **`WISP` particle:** a soft-edged teardrop baked at startup (`Fx.WISP`), its tail curving a little; drawn through `Fx.streak` (one textured quad, batches), at least twice its size long, longer with speed (`streak`). `Fx.particle_texture(L)` says which texture a particle draws as.
- **Outline inside:** the group shader's outline stage takes `"inside": true`: a rim on the shape's own edge (bright edge on dark ink) instead of a ring round it. Works with and without metaball.
- **`content/effects/taken.tres`:** looping; ink wisps off the outline, outward, curled by the flow field, a little upward drift, drag; 80/s at rest up to 220/s moving (`rate_by_speed`); life 0.3–0.55 s; metaball (blur 2.5, threshold 0.3) + inside outline `#dde8ff`. Unlit.
- **Enemies:** `EnemyDef.aura` (an EffectDef worn while alive; played again on respawn). **`content/enemies/taken-drifter.tres`** (a drifter wearing `taken`); one placed in the playground (`Enemies/TakenDrifter`), and it's in the playground's click list.
- **Effect lab:** a **wearer** dropdown (pon, wanda, merchant, drill-bulb, bossman body) for the preview host; **drag in the preview** to move the host by hand (it eases after the mouse).
- **Cost** (M1, 1280×720, vsync off, pon-sized hosts moving): 1.0 ms a frame with none, 2.5 ms with 4, 4.6 ms with 8: about 0.45 ms per Taken host. Each wearer is its own CanvasGroup (a buffer copy plus the blur taps): fine at 60, worth batching (one group for all Taken) if a room has many.
- Tests (`tests/test_wisps.gd`, 11): a square traces to the square; tracing grows past the texture edge; edge samples face out; a sprite's outline lands in the host's space; overlapping parts merge; an enemy without sprites gives its circle; outline emitting goes outward round the host; host-played particles stay put when the host moves; rate by speed emits more moving; WISP draws as a texture (not polygons) and is soft and long. `test_particles`, `test_emitters`, `test_terrain_piece` pass, except `test_float_rock_001_has_all_three_parts`, which was already failing: it looks for `CollisionPolygon2D` at the root, and the last commit moved it under `Base`.

**To try:** the playground: the Taken drifter right of the player; shoot it and watch it come back still wearing it. Workshop > effects > `taken`: pick *pon* as the wearer, drag the host about. Try `lit` on in the inspector (plan: note which reads better), the outline layer's `inside` off (a ring outside instead), and `posterize` with 2 levels.

**Next:** WS2 (Spirit: additive blend, ribbon tongues).

## WS2: the Spirit effect (2026-11-26). `plans/wisps.md`.

- **Additive blending:** `EffectDef.blend` (`Mix` / `Add`). Added effects draw in their own nodes (`Fx._add_node`, `_add_under_node`) with a `CanvasItemMaterial` set to add; nothing else changes. Not lit; an added effect with its own shader layers still goes through its CanvasGroup unblended (not needed yet).
- **Ribbon tongues** (new *Ribbon* group on a ribbon layer): `tongues` (0: the old ribbon behind the host), `orbit_radius`, `orbit_outline` (round the host's traced outline instead of a circle), `orbit_speed` (turns/s), `orbit_noise` (each tongue's speed, place and distance wander; never further than radius × (1 + noise/2)). Each tongue is a point circling the host dragging its own ribbon; the trail stays in the world. Ribbon points take the layer's **`drift`** (flames rise).
- **Ribbon looks:** colour head to tail from `colors`; **`core`** (share of the width) in **`core_color`**, a narrower strip drawn over it.
- **Ribbons rebuilt for cost:** the first Spirit cost 1.2 ms per host (8 Spirits: 10.9 ms a frame; `ribbon_strip` alone 4.5 ms for 48 ribbons). Now a ribbon's trail is packed arrays of where and when each point was left (no per-point updates when stepping; drift worked out when drawn), both strips are built in one pass, the whole ribbon goes out as one `canvas_item_add_triangle_array` (no polygon triangulation, so tight curls draw), and tongues leave a point every 0.4 × width instead of every 2 px. 8 Spirits: **2.4 ms** a frame (1.1 with none). Old single ribbons go through the same path.
- **`content/effects/spirit.tres`:** additive, looping, unlit. 6 cyan-to-violet tongues (circle, radius 30, noise 0.6, rising 60 px/s, life 0.42 s, a pale core) and wisps (WISP, additive) rising off the outline's upper edges between them, more when moving. The outline orbit looked jagged round pon (the tongues follow the traced corners), so it's a circle for now.
- **`Aura`** (`areas/pieces/aura.gd`): a node that plays a looping effect on its parent. In the playground: **`Spirit`** (Wanda, small) wearing `spirit`, wandering a figure eight with 3 s still in every 8 (`tools/playground/wanderer.gd`).
- **Tracing big textures:** textures over 256 px are traced at 256 and scaled back (Wanda is 1944 × 2160).
- Tests (`tests/test_wisps.gd`, now 16): a tongue stays within its orbit (circle and outline); tongue trails stay in the world when the host moves; added effects draw with add and others don't; the core is narrower and drawn after the ribbon.

**To try:** the playground: Wanda to the left of the player, at rest and moving. Workshop > effects > `spirit` with a wearer, dragged about. Things to tune: `orbit_outline` on (with a bigger `width` it may hide the corners), fewer or more `tongues`, `drift` for more flame and less swirl.

**Next:** the wisps plan is done. Then `plans/occlusion.md`.

## OC1: occlusion detection and the fade (2026-11-26). `plans/occlusion.md`.

Started on Chris's go-ahead ("do plan/wisps, followed by occlusion"), which I took as the OK the plan asked for on the masked outline (OC2).

- **`Occluder`** (`areas/pieces/occluder.gd`): `mode` (`NONE / OUTLINE / HALFTONE / BOTH / FADE`, the enum moved here; `TerrainPiece.Occlude` is now a const alias, saved values unchanged) and `radius`. `targets` default to its parent when that's a Sprite2D, so any front-layer sprite can get one by hand. Registers in `Occluder.all` in game, only when not `NONE`.
- **TerrainPiece:** `occlude != NONE` adds an internal `Occluder` at runtime (never saved) targeting `Front`, plus `Base` when `base_over` (kept in step when `base_over` changes). `NONE`: no node.
- **`Occludable`** (`game/occludable.gd`), added by `Player`, `Enemy` and `Thing` in `_ready`: `kind` (player, enemy, NPC), its screen rect (union of the visible Sprite2D/Polygon2D under it, skipping the Afterimage ghosts; sources re-collected every 30 steps so late rigs count), its effective z, `amount` and the `covering` set.
- **`Occlusion`** (`game/occlusion.gd`), made by `Combat` like Surge. Each physics step: occluder targets' screen quads (from `get_global_transform_with_canvas`, so scaled layers work) and a per-texture alpha `BitMap` (alpha ≥ 0.5, cached); for each on-screen character, the occluders whose target is drawn above it (effective z) and overlaps it, covered when one of a 3 × 3 grid of points in the overlap is opaque (`Occlusion.covered()`, static). `amount` eases over `Tune.occlude_ease` (0.15 s); each occluder's `amount_for_player` eases too, so leaving one of two overlapping canopies fades it back while the other stays faded. Shape dictionaries are reused between steps.
- **`FADE`:** targets' alpha goes to `Tune.occlude_fade_alpha` (0.35) × their own alpha, by the player amount.
- **Debug:** F1 (the readout toggle) also draws the occluder quads (yellow while a player is behind) with mode and name, and each character's rect (red while covered).
- **Playground spot** (down right of the player): a rock (`OUTLINE`), two overlapping canopies (`FADE`), a thin pillar (`OUTLINE`), vines (`NONE`), a sprite on the `200 rocks` layer with a hand-added `Occluder`, a drifter and the test NPC. The playground player is pinned in place, so the overlay has a new **Fly** checkbox that frees it.
- Tests (`tests/test_occlusion.gd`, 11): `covered()` over the opaque middle, not over the transparent border, not off the quad, through a rotated transform, with only part of the character behind; the ease takes about 0.15 s and returns to 0; leaving one of two occluders stays covered; an occluder below the character never counts; fade follows the player; `NONE` adds no Occluder; `base_over` changes the targets. Checked with a render: player behind the rock and the NPC behind the pillar show as covered, the vines don't, the canopy fades.

**To try:** the playground, tick **Fly**, F1 for the debug view, fly behind the rock, the pillar, the vines (nothing) and through the two canopies.

**Next:** OC2 (the outline pass).

## OC2: the outline pass (2026-11-26). `plans/occlusion.md`.

- **`OcclusionOutline`** (`game/occlusion_outline.gd`): a `CanvasGroup` per character, made the first time it's behind `OUTLINE` / `BOTH` art and kept (hidden) after. `top_level`, absolute z `CANVAS_ITEM_Z_MAX - 10` (over every front layer). Each step while showing, it copies the character's drawings (transform, texture, frame, region, flips, polygons, visibility).
- **Shared copying:** Afterimage's collecting and copying are now statics (`Afterimage.collect`, `copy_drawing`, `slot`), used by Afterimage, `Occludable` and the outline. Collecting skips Afterimages and outlines.
- **`fx/occlude_outline.gdshader`** (one Shader for every outline, each with its own material; drawn once at load so it doesn't compile mid-game): traces the group's silhouette (a line `line_px` inside the edge, an ink rim `rim_px` outside it, an optional faint fill, 0 by default), so there are no lines between rig parts. **Masked** by up to two covering occluder textures (screen → UV fed by the manager, only the drawn part of the texture; no texture: their screen rect), × the ease. Widths are base-resolution pixels × the window's stretch, so they look the same at any window size. `boost` brightens it toward white on a hit (`flash`) and pulses with an enemy's `tell`.
- **The manager:** `outline_amount` per character eases toward "covered by something that outlines" (FADE pieces don't outline). The mask uses the 2 covering targets nearest the character's centre (`Occlusion.mask_slots`). The GDScript twin of the shader's mapping is `Occlusion.screen_to_uv`.
- **Colours and widths in `Tune`** (*Occlusion* group): player `#ece4d0` (paper) with an ink rim, enemies `#ff5a3d`, NPCs paper at 0.75 width; line 2 px, rim 1.5 px. 2 px is a guess at the rigs' own line width at the default zoom, not measured; I haven't tried day/night presets either. Both are for Chris to check.
- **Cost:** 8 dummies behind the rock: +0.35 ms a frame (2.89 → 3.24 ms, M1, vsync off; that includes the dummies themselves).
- Tests (`tests/test_occlusion.gd`, now 16): a screen point maps to the right UV through a turned, scaled, offset sprite, and mirrored when flipped; the mask takes at most 2 occluders; the copies follow their sources and hide at amount 0; every outline shares one Shader. Checked with a render: the player half behind the rock shows a paper outline with an ink rim over the rock only.
- **Seen while checking:** a Surge (filled by auto-fire hitting the drifter) washes the screen paper-coloured; the outline needs its OC4 colour swap there.

**To try:** the playground, **Fly**, go half behind the rock and the pillar; let the drifter hide behind the rock and shoot it (the outline flashes); the NPC behind the pillar (thinner). Try `Tune` > Occlusion colours and widths, and day and night.

**Next:** OC3 (the halftone cut).

## OC3: the halftone cut (2026-11-26). `plans/occlusion.md`.

- **`fx/depth.gdshader`** gets an occlusion block, off by default (`occ_on`): `occ_holes[2]` (x, y, radius in framebuffer pixels, amount), `occ_dot`, `occ_angle` (45°). Inside a hole the drawing (fill and lines alike) is kept only inside dots on a turned grid, shrinking to nothing at the centre (`fwidth` anti-aliasing), × the amount. Uses `SCREEN_UV / SCREEN_PIXEL_SIZE` for the pixel, so it's right whichever way the framebuffer is flipped.
- **`HALFTONE` / `BOTH` occluders** give each target its own copy of the depth material (a new one, or a duplicate of the one it had) with `masked` on, so `Area` keeps its layer look and light up to date (new `Area.keep_look(item)` for items made after `apply_air`). Targets changing (`base_over`) get theirs too. `NONE`, `OUTLINE` and `FADE` targets keep the shared layer material. **Not done:** these own materials don't get the area's lamp uniforms (plans/light.md L3), so lamps don't light a halftoned rock. Fine for now; say if it shows.
- **The manager** feeds up to 2 holes per cutting occluder, one per player whose centre is within `radius` of it, at the occluder's eased player amount, in framebuffer pixels (base-resolution point and `radius` through the viewport's final stretch, `Occlusion.to_framebuffer`); `occ_dot` = `Tune.occlude_dot` (10 px) × the stretch, so it's the same size at any window size and zoom. GDScript twin: `Occlusion.halftone_keep`.
- **Playground:** the rock is now `BOTH`; the sprite on the `200 rocks` layer is `HALFTONE` (a hand-added Occluder on a scaled layer).
- **`test_atmosphere`'s shader test** now lists the uniforms the depth shader really has (it was already failing: `grid_origin` and `grid_scale` were missing; the `occ_*` ones are added).
- Tests (`tests/test_occlusion.gd`, now 19): `halftone_keep` keeps all outside the radius, nothing at the centre, more further out; the hole's radius and centre follow the stretch; a `HALFTONE` target gets its own cut material (not the shared one, look kept, registered as masked), an `OUTLINE` one doesn't. Checked with a render: behind the rock the fill breaks into dots shrinking toward the player, with the outline in the hole.

**To try:** the playground, **Fly**, behind the rock (dots and outline) and the high sprite top left (dots only, on the front layer). Tune `occlude_dot` and the rock's `occlude_radius`.

**Next:** OC4 (Surge, full-screen UI, two players, area changes, tuning, tagging pieces, how-to).

## OC4: edge cases and tuning (2026-11-26). `plans/occlusion.md`.

- **Surge:** while the wash shows, the outline's colours swap toward its palette (`Occlusion.surge_color`: light colours toward ink, ink toward paper, by the wash's `_look`). I picked swapping over turning it off: a render during OC2 showed the wash goes paper-coloured, where a paper outline would vanish. Check it with a Surge behind the rock.
- **Talk, pause, death screen, changing areas:** they all pause the tree. The manager keeps running while paused (`PROCESS_MODE_ALWAYS`), finds nothing covered, and lets every outline, fade and cut ease out; they ease back in when play resumes.
- **Two players:** nothing assumes one. Each player within an occluder's radius gets its own hole (up to 2), each character its own outline.
- **Areas changing:** outlines are children of their character's `Occludable` and go with it; `Occluder.all` / `Occludable.all` drop nodes leaving the tree; alpha bitmaps stay cached by texture.
- **Tuning:** all in `Tune` > *Occlusion*, each with a line on what it does: `occlude_ease` 0.15 s, `occlude_fade_alpha` 0.35, `occlude_dot` 10 px, colours by kind, `occlude_line_px` 2, `occlude_rim_px` 1.5. The radius stays per piece (`occlude_radius`, 120). These are first picks; I haven't played them.
- **Tagged:** `areas/terrain/float_rock_001` and `float_rock_005` (the pieces with `Front` art) → `OUTLINE`; rail's rocks use them. `float_rock_002` has no front (left `NONE`). Nothing else in the areas is a TerrainPiece yet. **If either scene is open in the editor, reload it from disk before saving** (edited on disk).
- **How-to** at the top of `areas/pieces/occluder.gd`: which mode for which art, and when to add an Occluder by hand.
- Tests (`tests/test_occlusion.gd`, now 23): Surge colours at 0 and 1; two players give two holes; a paused world eases everything out; characters coming and going leave no outline nodes behind. Full run: 317 cases, 7 failures, none from this plan: `test_light` (town night), `test_afterimage` (warm-up), `test_world_editor` (side panel) and `test_sfx` (game music) were already failing; `test_terrain_piece` float_rock_001 (`CollisionPolygon2D` moved under `Base` in the last commit before this plan); `test_waves` starter wave (`content/waves/starter.tres` has uncommitted edits).

**To try:** rail: fly behind the top-right rock's bone (outline). Playground: a Surge behind the rock; talk to the NPC while behind something (everything eases out). Then tune in `Tune` > Occlusion.

**Next:** occlusion plan done.

## Demos in rail (2026-11-26)

The wisps and occlusion examples were only in the playground; now they're in `areas/rail.tscn` too, every node named `Demo_…` so they're easy to find and delete:
- **Near the start (x 600–950):** `Pieces/Demo_spirit` (Wanda wearing `spirit`, wandering, still 3 s in every 8) and `Enemies/Demo_taken_drifter` (wearing `taken`; shoot it, it comes back still wearing it).
- **Occlusion row (x 3300–4300, between the rock at 3142 and the land rock):** on `0 play`: `Demo_occlusion_rock_BOTH` (dots and outline), `Demo_occlusion_pillar_OUTLINE`, two overlapping `Demo_occlusion_canopy…_FADE`, `Demo_occlusion_vines_NONE`; on the `200` layer: `Demo_occlusion_front_HALFTONE` (a hand-added Occluder on a front layer, with parallax); a drifter (`Enemies/Demo_occlusion_drifter`) by the rock and the test NPC (`Pieces/Demo_occlusion_npc`) behind the pillar. Plus the existing `float_Rock_001` (now OUTLINE: fly behind its bone).
- Checked with renders of both spots (lit by rail's own light) and a headless load (no errors).

## RN1: the rain shader and the bench (2026-11-26). `plans/rain.md`.

- **`fx/rain.gdshader`:** streaks in a sheared hash grid in world space (cells 9 × 90 px, one drop per cell at most). Each column falls at its own speed (0.85–1.15 ×), each drop has its own spot, length (±30%) and brightness; a dash tapers at both ends and is fullest toward the head; ink core with a paper-coloured edge; thinner than a pixel gets fainter, not thinner. Uniforms: `density`, `fall`, `fall_speed`, `shutter`, `thickness`, `slant`, `shear`, `center`, `parallax`, `ink`, `edge`, `edge_width`, `opacity`, `pattern_seed`, `cell`.
- **`WeatherDef`** (`defs/weather_def.gd`; `content/weather/steady-rain.tres` has the defaults): drop size = `rain` ^ `size_curve`; fall speed (500 → 1400 px/s), thickness, opacity and drift (1 → 0.5: fine drops take more of the wind) go from fine to big with size; density = `density_max` × `rain` ^ `density_curve`; streak length = speed × `shutter` (1/30 s; 1/40 looked too short in rail). Splash rate (RN4) and haze add (RN3) are there already.
- **`RainLook`** (`game/rain_look.gd`, static): `rain` → every setting, and the slant: atan(wind across × drift ÷ fall speed). So the lean is never a setting; with rail's 45 px/s wind it's only 1–4°, more in drizzle than a downpour.
- **`Rain`** (`areas/pieces/rain.gd`): a quad covering the view, one band at the play layer. `intensity` (for testing until RN3), `def`, `cell`, `pattern_seed`. Reads the area's wind at the view's centre once a frame. Stays in the world: `shear` follows the camera (`Rain.follow_shear`), and `fall` is added up each frame (so changing the intensity doesn't scramble the drops) and wraps after a whole number of pattern periods (no jump).
- **Rail:** a `Rain` node (z 150: over the play layer and the player, under the `200` layer), intensity 0.
- **Debug keys:** `-` / `=` step the rain by 0.1 (debug builds); F1 shows it and the settings.
- **Workshop:** a **Weather** section; opening a weather gives the **Rain bench**: rain and wind sliders (strength, direction, gusts), a backdrop picker (light sky, dark sky, rail's art), "Wind from area", and the readout of what `RainLook` gives.
- Tests (`tests/test_rain.gd`, 9): dry gives no rain; density, size, speed, thickness and length grow with `rain`; length = speed × shutter; no wind no slant; leans downwind; drizzle slants more than a downpour; the play-layer band point is the world point; a drop's column stays put as the camera moves; `fall` wraps by whole pattern periods. Checked with renders of rail at 0.15 (faint short dashes) and 0.85 (dense long streaks).
- **Not measured:** the band's cost and the hitch baseline need a real play session (F1 for fps with the rain at 1 and at 0).

**To try:** rail, F1, `=` up to 1 and `-` back down; fly around (the rain should stay in the world). The Workshop's Weather > steady-rain: the curves in the inspector, try the dark sky and rail's art, push the wind up to see the lean.

**Decisions to confirm (from the plan):** one `rain` number drives everything; weather is the world's and exposure the area's; rain makes the wind; three depth bands; ink streaks with a paper edge, no halftone by default.

**Next:** RN2 (three depth bands, the wind row from `wind_at`, sheets, the storm's wind).

## RN2: depth bands, gusts and sheets (2026-11-26). `plans/rain.md`.

- **Three bands** (`RainBand`, `defs/rain_band.gd`; `Rain.bands`, empty = `RainBand.defaults()`): far -800 (fine, faint, dense, cells 7 × 70), mid -150 (cells 9 × 90), near +200 (thick, few, soft, darker ink, cells 16 × 160, opacity capped at 0.5). Each is a quad covering the view, parallaxing at its depth (the decor layers' maths, `Rain.band_scale`), with its depth's light and haze (`Area.track_look_at`, new). Each draws just in front of the deepest layer behind it (`Rain.z_for`): in rail the mid band is behind the play rocks, the near band in front of everything.
- **One wind:** each frame each band samples `Area.wind_from` at 24 points across the view at its depth (`Rain.wind_row`: wind x, wind y, gust factor) into a 24 × 1 texture. The shader leans each column by its own wind, so the rain's gusts are the smoke's gusts.
- **Sheets:** above `sheet_from` (0.55), density and lean × the gust factor, scaled by `RainLook.sheet_strength` (0 → `sheet_max` at rain 1). Drops fade in and out as a sheet passes instead of popping. A **veil** of the haze colour where a sheet is (`veil` 0.25); `veil_halftone` swaps the wash for dots (try both).
- **Rain makes the wind:** `Area.wind_with_weather(settings, weather, rain)` adds `wind_boost × rain` (120 px/s at 1) and `gust_boost × rain` (0.4). `Area.wind()` uses it while the area's `Rain` (`Area.weather_rain`, it registers itself) is raining, so smoke, motes, water chop and floaters lean harder in the storm. With no area wind, the weather's `wind_direction`, `gust_scale` and `gust_speed` are used. Rail at rain 0.95: 45 → 159 px/s, gusts 0.8 → 1.
- **Bench:** Far / Mid / Near toggles, **Gust passing** (one strong gust moving through downwind), the storm's boost included in the wind, readout of the sheet strength. The bench has no atmosphere, so the far bands get a stand-in haze of the sky colour. Sheet, veil and storm-wind settings are in the inspector (WeatherDef *Sheets* and *Wind*).
- Tests (`tests/test_rain.gd`, now 18): the row matches `wind_at`; flat without gusts; no sheets at or below `sheet_from`, growing above; the storm wind is nothing when dry, adds up with `rain`, doesn't change what's passed in; no area wind takes the storm's direction; the near band's opacity stays under its cap; bands parallax like layers; band z.
- **Cost (measured, vsync off, 1280 × 720, this Mac):** rail 5.2 ms a frame dry, 7.4 ms at rain 1: **about 2.2 ms for the three bands.** That's a big slice of a 120 FPS frame (8.3 ms). Ways down if needed: draw the far band at half resolution, skip the near band's empty cells sooner, or fewer bands at low rain.
- Checked with renders of rail at 0.4 and 0.95: the mid rain goes behind the play rocks, the heavy rain leans with the storm's wind, the veil tints the gusty parts. Sheets moving can't be judged from a still; that needs playing.

**To try:** rail, `=` up to 1: watch for sheets sweeping downwind and the smoke and motes leaning at the same moments; fly up and down (the near band should slide faster than the play layer, the far band slower). Bench: Gust passing, the band toggles, `veil_halftone` on and off.

**Next:** RN3 (weather over time: `WorldWeather`, phases, steady rain and storm, schedule, exposure per area, haze from rain).

## RN3: weather over time (2026-11-26). `plans/rain.md`.

- **`WorldWeather`** (`game/world_weather.gd`, static like `WorldTime`): stepped once a frame by the area you're in; its state is `Progress.weather` (`{ id, t, dry }`, saved and loaded with the rest; a new game starts with a dry spell). `rain()`, `wind_level()`, `size_bias()`, `current()`. `advance(state, delta, schedule, rolls)` is the whole rule, plain and static: the weather runs to its end, then a dry spell, then the next weather; the dry spell only counts down while nothing is running.
- **Phases** (`WeatherPhase`, `defs/weather_phase.gd`): `minutes` of real time, the `level` reached at its end, the storm's `wind` (-1: same as the level; it can lead the rain), `size_bias` (bigger drops than the level gives), `pulse` (× the weather's pulse), `ease` (smooth, linear, in, out). `WeatherDef.rain_at(def, t)` = the eased phases × (1 ± `pulse_amount` × slow noise, `pulse_minutes`), clamped 0–1. Also `wind_level_at`, `size_bias_at`, `length`, `phase_name`, `phase_end`.
- **Two weathers:** `steady-rain.tres`: 3 min onset to 0.25, 8 min steady at 0.3 ± 30% pulses (never reaches sheets), 4 min easing off; a light wind boost (60 px/s). `storm.tres`: a 21 s gust front (wind up, no rain), 30 s of big drops (rain 0.08, size bias 0.7), 1 min build to 0.8, 3 min peak at 0.85 with strong pulses (sheets), 2 min easing to 0.2, 4 min drizzle tail; wind boost 200 px/s, gusts +0.5. About 11 minutes in all.
- **Schedule** (`content/weather/schedule.tres`, `WeatherSchedule`): dry 12–30 min, then steady rain (weight 2) or a storm (weight 1). First picks.
- **Areas** (*Weather* group, after *Wind*): `rain_exposure` (1 outdoors, 0 indoors), `weather_override` (World / Fixed: `override_weather` at `override_rain` / Dry). `rain_now()` = `Area.area_rain(...)`: the world's rain × exposure, unless overridden; the storm's wind goes the same way (`wind_level_now`), and `wind()` uses it. `areas/room.tscn` has exposure 0; the template's description says to set it for rooms.
- **`Rain`** now shows the area's rain (no `intensity` export any more; `def` is an optional look of its own, else the weather's). Big drops use the phase's size bias.
- **The air:** the rain's haze (`RainLook.haze_add`: `haze_max` × rain², 0.25 at rain 1) goes on top of the day's look (and a zone's): more background haze and a little less colour (`RainLook.rained`), redrawn in steps of 0.01. A `darkness` input is there (0) for clouds later.
- **Debug keys** (debug builds): `-` / `=` set the rain by hand, `0` back to the weather, `9` the next weather now, `8` skip a phase, `7` weather time ×10. F1 shows the weather, its phase and time, and the rain here.
- **Bench:** **Timeline** plays the open weather instead of the Rain slider: scrub it or **Play ×10**; a strip draws the rain (blue), the storm's wind (white), big drops (gold), phase lines, the sheet threshold (dashed) and a marker.
- Tests (`tests/test_rain.gd`, now 29): rain is 0 before the start and after the end; each phase reaches its level at its end; the pulse stays in 0–1 (even at full strength); steady rain never sheets; the storm's wind leads its rain by over 10 s and its first drops are big; exposure 0 shows no rain; overrides win; save and load keep the weather and the point in it; the schedule never starts a weather during one, and picks by weight after the dry spell; the rain haze adds to the background without changing the base.
- Checked in rail at four points of the storm: gust front (wind 45 → 78, no rain), big drops (rain 0.05, bias 0.5), peak (rain 0.97, wind 235, haze +0.24: the far trees grey out), drizzle. The drizzle tail now eases in (it dropped too fast).

**To try:** rail, F1, `9` until it says storm, then `7` for ×10: gust front, fat drops, build, sheets, pulses, ease, drizzle, dry, with the haze following. Fly into a room mid-storm (dry) and back out (still raining, at the right point). Bench: open storm, Timeline, Play ×10.

**Next:** RN4 (splashes, rain on water, drips and `wet`, sound).

## RN4: splashes, water, drips and sound; rain stops at the water (2026-11-26). `plans/rain.md`.

- **Rain stops at the water surface** (your note): each band's wind row has a fourth channel, the water's surface under that column (`Rain.surface_under`, through `Water.surface_global`); the shader cuts the streaks and the veil there (2 px soft). The row is now 64 samples wide so the cut follows the waves.
- **Splashes** (`content/effects/rain-splash.tres`): a crown of droplets (3 per splash, ink outline) and a short splat on every **edge facing up** of the play layer's solids in view (`from_solids`, `edge_facing` -90 ± 40°). Rate: `splash_max` (6) per 100 px of edge per second × rain^1.5. **Mist** (`rain-mist.tres`): faint puffs along the same edges that drift with the wind, heavy rain only (from 0.6).
- **Drips** under overhangs (the existing `drips.tres` on edges facing down) follow **`wet`**: `WorldWeather.wet()` (saved) rises toward the rain over `soak_minutes` (1; moderate rain soaks fully) and dries over `dry_minutes` (4). So ledges keep dripping after the rain. `Area.wet_now()` = wet × exposure.
- **One cap** for splashes and drips (`Rain.SURFACE_CAP`, 160 a second): drips keep their share, splashes get the rest (`RainLook.surface_rates`). Water keeps its own `FxBudget` for rings.
- **Rain on water:** tiny pokes at random x in view (`water_pokes` 30 per 100 px per second at rain 1, each `water_poke_max` 0.25 px per step, never over `RainLook.POKE_LIMIT` 0.5), and 10% of them also a ring (`Water.particle_hit`, inside the water's drop budget). I didn't touch `water.gd`; the Rain node does it.
- **Sound:** three loops (`rain_light`, `rain_steady`, `rain_heavy`) crossfaded so their powers add up to one loudness (`RainLook.loop_gains`); up to 40% louder in a sheet near the player; on a **Rain** bus made at runtime (a low-pass, sent to SFX) that muffles when the area's `rain_exposure` is between 0 and 1. `Sfx` already had held loops (`hold` / `hold_gain`), so no new sound plumbing. **The loops are placeholders** I generated (filtered noise and random drop clicks, 6 s, seamless; WAV loop on): swap the WAVs in `content/sounds/wav/rain_*.wav` for real ones.
- `AmbientEffect` got `rate_scale` (× every emitter's rate; the rain sets it each frame) and `edge_length()`.
- Tests (`tests/test_rain.gd`, now 38): splash rate 0 when dry and growing (mist only when heavy); only edges facing up splash; wet rises in rain, stays wet a while, dries; drips follow wet; the cap drops splashes first; the loops' powers add up across every crossfade; pokes stay under the limit; the rain's cut sits at the water surface (NO_WATER off it); wet is saved.
- Checked in rail at the storm's peak and then dry but soaked: the rain stops at the surface; 28 splash particles alive at the peak and drips going on after the rain (more of them as wet: 1.8 → 4.2 × the drip rate); the heavy loop playing on the Rain bus.
- **Rail's solids:** the splashes need solid edges, and most of the rocks you see in rail are decoration without collision. Only the solid ones splash (and drip). If you want every rock to fizz, they need collision (or an emitter shape).
- **Not measured:** the cost at the peak, and how the loops sound (the run was silent).

**To try:** rail in a storm (`9` until storm, `8` to skip to the peak): splashes on solid ledges, the water roughening (does it stay calm, not jelly?), rain stopping at the surface; then `9`/`0` to end it and watch the drips carry on. Listen to the crossfade (placeholders).

**Next:** RN5 (tuning after playing, other "rains": snow, ash, spores, upward Ink rain).

### RN4 follow-up: regular splashes on the water (2026-11-26)

- While it rains, the water gets **regular small splashes**: small white dots that rise off the surface and fade (`content/effects/rain-water-splash.tres`, its own effect: drag slows them, a slight lift, no ring, nothing falls back in; first try used the water's splash and ring, which read wrong) at random spots in view: `water_splashes` (3) per 100 px of surface per second × rain, bigger with the drops (`RainLook.water_splash_power`; the storm's big drops make bigger ones). Their own budget (`Rain.WATER_SPLASH_RATE` 40 a second, 8 at once), so they don't eat the water's drip budget. They replace the occasional ring that rode on 10% of the pokes (`water_rings` is gone). Rail at the storm's peak: about 37 a second across the view.
- Test: the rate is 0 when dry and grows with rain; splashes get bigger with the drops.

## Smoke in the rain (2026-11-26; before RN5)

- **`RainResponse`** (`defs/rain_response.gd`), one shared resource for every smoke emitter: `content/effects/smoke-rain.tres`. Put it on an `AmbientEffect`'s new **`rain_response`** slot (rail's `Layers/-300/Smoke` has it). That emitter then eases its own `rain` toward the area's rain (`Area.rain_now`, so exposure and overrides count) over `ease_seconds` and rewrites a private deep copy of its effect from the original (`RainResponse.apply`, only when the eased rain has moved 0.005). The shared `smoke-column.tres` is never changed; at rain 0 the copy equals it.
- **What changes** (each with a `Curve`, empty = straight): the column's reach (rise × life) goes from 1 to `height_min` (0.4, never below); puffs' life to `life_min` (0.6) so the top fades sooner while the rate (the base) stays; the rise speed and lift are height ÷ life; the arc and radius × up to `spread_max` (1.8), wind and flow drift × up to `wind_max` (1.35); above `steam_from` (0.5) the colours blend toward `steam_color` (pale grey-white) up to `steam_max` (0.85) at the base and `steam_top` (0.3) × that at the top.
- I started with spread 2.2 and wind 2.0; at rain 1 the storm's wind on top broke the column into separate puffs, so I lowered them. Checked in rail at 0, 0.5 and 1: unchanged, leaning and low, pale and hugging the ground.
- Tests (`tests/test_smoke.gd`, +7): dry looks the same (every changed field and the gradient back to the original after rain); the original is never touched; the reach never drops below the floor (even with a steep curve) and equals rise × life; rain shortens life and spreads; steam only above 0.5, stronger at the base, paler; the ease takes seconds, not a snap; an emitter with a response works on a copy.
- **Preview:** effects don't run in the editor, so play rail from the editor (F6) and use the debug keys: `=` steps the rain by hand by 0.1 (five presses: 0.5, ten: 1), `-` back down, `0` hands it back to the weather. The smoke eases over ~4 s.

## WF1: the fall (2026-11-26). `plans/waterfall.md`.

- **`Waterfall` piece** (`areas/pieces/waterfall.gd`, `@tool`, shows and animates in the editor): its position is the middle of the lip. `width`, `spread` (wider by the bottom), `lip_push` (arcs out in a short curve, drop = 2.5 × push + 12 px, then straight; a negative x scale flips it), `length` (used when nothing is found), `find_bottom` (on: ends at the water under it, run 10 px under the surface so the water hides the end; terrain by a ray on the first physics frame; in the editor only water is found), `look: FallDef`. One strip mesh on an internal child with its own shader, lit through `Area.track_look`.
- **`FallDef`** (`defs/fall_def.gd`): tones (`base`, `light`, `dark`, `foam`; light/dark shares), `speed` and `accel`, streak width / length / fill, `edge_wobble`, `lip_band` + `lip_curl` (a light band and a thin dark curl under it), `foam_band` (a small ragged band at the bottom until WF2), **`crust`** (+ colour, size; off for water, there for lava), `outline` + `ink`, `glow` (skips the light), `refract` + `clear` (uses `fx/fall_refract.gdshader`, the same body with a screen read, so water pays nothing for it). `content/falls/water.tres`; the Workshop Library has a **Falls** section.
- **`fx/fall.gdshaderinc`:** the pattern is in the fall's own space (no swimming). Streaks ride the flow: drawn at (travel time to y − time), with v² = v0² + 2ay, so they speed up and stretch toward the bottom (≈4× longer at rail's bottom). Thin columns that fan out with the spread, set off at random so they don't read as a grid. Flat tones with hard edges; anti-aliasing only at the outer edge and the bottom. Ink is in screen px.
- **Rail:** `Layers/0 play/Waterfall` at (850, 585), off the right side of the tall peak of `RockLand3` (the big land rock at x 500), 46 wide, falling ~225 px into the water. It's just right of the start view: fly right a little.
- Tests (`tests/test_waterfall.gd`, 10): the tone function only gives the def's tones, the tone order (ink, foam, lip, curl, crust only when on), speed grows with distance by accel and travel time matches it, the arc starts at the lip and ends `lip_push` out (straight there), spread, the bottom is the nearest water/ground below, `glow` skips the light.
- The full suite has 8 failures that also fail on a clean checkout (light, terrain_piece, afterimage, world_editor, effect_timeline, atmosphere, sfx, waves); none from this.
- **Not done in WF1 (by plan):** foam, mist and spray particles and the pool (WF2), flying through it, wind sway, far falls, sound (WF3). Heat haze *above* the fall (lava) isn't there: `refract` only bends what's behind the sheet itself.

**To try:** rail, fly right from the start to the fall by the big rock. Does it read as flat cel water? Streaks speeding up, the lip band and curl, the wavering sides; try the ink on and off (`outline` 0) and other tones in `content/falls/water.tres`; move it in the editor (it re-finds the water). Check it at night (darker) and that it doesn't swim when the camera moves.

**Next:** WF2 (foam, mist, spray, the foam band on the water, the cel option on `Water`).

## WF1b: one foam field, see-through, white edges (2026-11-26). `plans/waterfall.md`.

- **The streak columns are gone** (`streak_width`, `streak_fill`, the light/dark shares, `lip_curl` and `dark` removed, no dead uniforms). Instead **one foam field**: up to three layers of tall value noise riding the flow (speeds ×1, ×1.12, ×0.9; sideways drift none, left, right by `layer_drift` px per px fallen; different offsets), **averaged**, plus white terms at the **sides** (`edge_foam`, a squared falloff, pinched to 30% at the lip over the first 40 px, wavering with `edge_wobble`), the **lip** (`lip_band`) and the **bottom** (`foam_band`, solid white at the end). White where the field is past `foam_cut`, hard edge. Because it's one averaged field, the bits join and smear into long shapes, and they still speed up and stretch toward the bottom.
- **See-through base:** between the foam it's `base` at `base_alpha` (0.35), fading to clear over `top_fade` (60 px) below the lip. Foam is opaque. The **silhouette** is cut from the same noise (the side pushed in and out by up to half of `edge_foam`), so the outside is ragged, not a straight line.
- **Under layer** (`under_alpha`, `light`, `under_speed` 1.6): a faster cut under the foam; off for water (0).
- **Ink** off (`outline` 0, now the default); still there.
- `foam_cut` 0.56 whited out most of the sheet (three averaged noises sit around 0.5); 0.64 was sparse; **0.6** in the defaults. Other defaults: `foam_layers` 3, `foam_width` 9, `foam_length` 40, `edge_foam` 7, `lip_band` 12, `foam_band` 22. `water.tres` only sets colours, so it follows the defaults.
- Tests (`tests/test_waterfall.gd`, 13): the field is in 0..1 and rises toward the sides, lip and bottom (solid at the end); edge foam pinched at the lip; one layer is the noise as it is; tones are only foam, base, ink or crust; base alpha is 0 at the lip and `base_alpha` mid-fall, foam opaque; the flow, arc, spread, bottom and glow tests as before.
- Checked in rail (screenshots in the rainy look): see-through, white sides joining the foam, the lip breaking into the flow. **The bottom band is mostly behind the rock in front of the fall** at its foot, so it's hard to judge there; WF2's foam goes on it.
- Lava still works through the same settings: `base_alpha` 1, crust on, its own cut.

**To try:** rail, the fall by the big rock. Tune `content/falls/water.tres` live in the inspector (it redraws as you edit): `foam_cut` (less / more white), `foam_layers` 1–3 (1 looks like separate blobs, 3 smears), `layer_drift`, `edge_foam`, `base_alpha`, `top_fade`, and try `under_alpha` ~0.3. Put the values you like in `water.tres`.

**Next:** WF2 (foam, mist, spray, the foam band on the water, the cel option on `Water`), after any more comments.

## WF2: where it lands (2026-11-26). `plans/waterfall.md`.

- **The bottom** (playing only): the `Waterfall` starts its look's effects at the bottom once it knows what's under it (first physics frame): **foam**, **mist** and **spray** on water or terrain, plus a **landing** splash on terrain; nothing when it ends in the air. Each is an `AmbientEffect` (internal child, so nothing is saved) with a copy of the effect whose box emitters are fitted to the bottom's width; rates scale with width (`BOTTOM_WIDTH` 60), each has a cap (`BOTTOM_CAPS`) and sleeps off screen. Foam, mist and the band draw just over the water (its z + 1); spray draws behind it, so drops falling back vanish into the water.
- **Effects** (`FallDef.foam_effect`, `mist_effect`, `spray_effect`, `landing_effect`, so lava can swap them):
  - `content/effects/fall-foam.tres`: churning circles from a box at the base, a white → grey gradient over life, **metaball** cut, **posterize** 3 (white and one grey: two flat tones), lit.
  - `fall-mist.tres`: big slow shapes rising and drifting with the wind (`wind` 1), metaball cut, at `mist_alpha` (0.5, the node's modulate, since the metaball cut is opaque).
  - `fall-spray.tres`: drips thrown up and out, falling back.
  - `fall-landing.tres`: a crown of drips off the ground (terrain only).
- **Foam band on the water:** flat white ellipses leaving the base both ways on `surface_global`, slowing a little and **shrinking away** (flat: no alpha fade), `band_rate` 10 per 100 px of width a second, `band_speed` 40, `band_life` 2.2 s, `band_size` 9; drawn with the depth shader so they take the layer's light.
- **The water stays calm:** `Water.stir(gx, width, amp)` adds **drawn-only ripples** (running outward from the base, fading over the width; `FallDef.stir` 1.2 px) through the same path as the wind chop. **The springs are never pushed** (tested).
- **`Water.cel`:** flat bands and a flat foam line (no halftone fringe; `band_edge` 0). I tried it on rail's water: clean flat bands, but every rock around is halftone and the see-through fall shows the water's look either way, so **rail's water stays halftone**. Turn `cel` on in the inspector to compare.
- **Rail's fall moved** to (800, 548): it now comes off the top of `RockLand3`'s peak and runs down the dark cliff face. At (850, 585) its base was behind the rock piece standing in the water in front of it, so the foam couldn't be seen. It lands clear of that rock now, ~263 px down.
- **Budget:** the bottom's particles use AmbientEffect's caps and sleep, not `fx_budget.gd` (they're steady loops, not bursts; the caps bound them).
- Checked in rail (rainy look) at ~3 s: 38 foam, 11 mist, 22 spray particles, ~13 band patches. Foam reads as one flat boiling shape, spray as flat drops over it. **Mist is subtle** against the dark cliff in the rain light; raise `mist_alpha` or the mist's size if it should show more.
- Tests (`tests/test_waterfall.gd`, now 20): the landing finds the water under it and none when the water ends before it; the landing never moves the springs (the ripples stay within their width and height); band patches move out and shrink to nothing; `Water.cel` gives only whole bands whatever the halftone cell; the look's effects are the ones played (and swapping one swaps it), ground adds the landing; fitting doesn't touch the original.

**To try:** rail, the fall by the big rock: the foam at the base, spray, the band spreading on the water, the water staying calm. Tune `fall-foam.tres` / `fall-mist.tres` and the band settings in `water.tres`. Try `cel` on rail's water. Day and night.

**Next:** WF3 (flying through it, front-layer occlusion, wind sway, sizes, far falls, sound).

## WF3: through it, size and sound (2026-11-26). `plans/waterfall.md`.

- **Parting:** the player and enemies on the sheet stamp gaps (every 0.03 s; up to 16) in the fall's own space; one body's stamps join into a **tunnel** along its path (the shader measures to the segment between them), each closing over `gap_close` (0.5 s, slowly at first) so the tunnel shuts from its old end. A white rim (`gap_rim`) edges it; `gap_size` 2.4 × the body's radius (1.6 hid under the player's sprite). Going in and coming out play `enter_effect` (`splash.tres`); **signals `body_entered` / `body_exited`** are the hook for lava damage later.
- **Shots:** `Area.falls` lists the falls; bullets call `Waterfall.shot_through(from, to)` each step and a shot crossing the sheet's edge plays `shot_effect` (`spray.tres`, small) and carries on (own budget, 8 a second).
- **In front of the player:** `occlude` FADE or OUTLINE makes an `Occluder` with the fall as its target. `Occlusion.screen_rect` now asks any target with an `occlusion_rect()` for its box (the fall gives its sheet's). HALFTONE/BOTH aren't supported on a fall (warning). **Not checked visually** (no front-layer fall in rail).
- **Wind:** the bottom sways with the area's wind at the bottom (`sway` 0.25 px per px/s, `sway_max` 60, eased; the lip stays put; storms give more since `Area.wind()` adds the weather). Rail's fall sways ~16 px.
- **Far falls:** `detail` AUTO = far on any back layer (FULL / FAR to force). Far: the shader alone, no bottom particles, no parting, no roar; a flat **mist dome** drawn in the shader at the bottom (`far_mist` 36 px, foam colour at `mist_alpha`), hazed by its layer. Checked with one placed on `-300` from a script (not saved in rail).
- **Wet:** with `Area.wet_now()` up, the fall is up to `wet_width` (20%) wider and runs up to `wet_speed` (30%) faster. The speed runs the shader's clock faster rather than changing `speed`, which would jump the pattern.
- **Sound:** a looping roar (`waterfall_roar`, flat, on SFX) at `roar_gain`: 0 past `roar_range` (900 px, × √size), rising to beside the sheet; bigger falls louder and heard further; ×0.35 with the player under water. **Placeholder:** 6 s of generated rumble + hiss (`content/sounds/wav/waterfall_roar.wav`, loop on). Not muffled indoors.
- **Sizes (how to set the piece, no presets):**
  - *Trickle:* `width` 8–16, `spread` 0–4, `lip_push` 4–8; in the look lower `speed`/`accel` or leave; foam_band small; no mist effect; `roar_volume` low or the size keeps it quiet.
  - *Medium:* `width` 40–80, `spread` ~20 (the old rail fall).
  - *Big:* `width` 200–500 (your 470 in rail), `spread` 0–40; bottom effects and rates scale with width; add the mist effect back for spray clouds; the roar carries further on its own.
- Your WF2 tuning is kept (`water.tres`: no mist effect, under layer 0.23, 2 foam layers, etc.); I only added `enter_effect` and `shot_effect`. The WF2 test now uses its own look (it assumed the mist).
- Tests (`tests/test_waterfall.gd`, now 31): a gap is there and gone after its close time; the radius curve; the cap; a body's gaps join into a tunnel (another body's don't); a far fall plays no particles; AUTO is far on a back layer; the roar falls with distance and is 0 past range (bigger: louder, further); wet widens and speeds; sway (none at the lip, capped); shots splash crossing in or out, not inside or past or when far; the occlusion box covers the sheet. Water, bullets and occlusion suites pass.
- **Not measured:** the cost (hitch log); I didn't get a playtest run with the hitch log in this session.

**To try:** fly through rail's big fall (the tunnel behind you, splashes in and out), shoot through it, stand near and far for the roar (placeholder). Put a small fall on a back layer for the far look; a fall on layer 200 with `occlude` FADE/OUTLINE. Rain on: wider and faster.

**Next:** your review; then the lava parts go to `plans/underground.md`.

### WF3 follow-up: blocking instead of tunnels, constant splash, uncuttable top (2026-11-26)

- **Your notes:** the splash should keep going while in the fall; the cut only under the player, like it's blocking the water; the top bit not cuttable.
- **Splash:** while a body's in the fall, `enter_effect` plays off its top every `splash_every` (0.08 s, smaller); the bigger splash going in and out stays.
- **Blocking:** the tunnels are gone (`gap_close` removed). A body in the sheet blocks the water: the gap is exactly the water that would have passed the body's height while it was there (`FallDef.blocked`: a parcel at y now passed y_block at time − (travel(y) − travel(y_block))). So it hangs straight down below a body that holds still; once it moves or leaves, the water above falls back in and the cut-off gap falls away with the flow, speeding up like the foam. A block ends when the body moves half a radius; it remembers where the body was then, and the gap slides from the start to the end position over the block's time, so a moving body cuts **one smooth band** (the first try left a white staircase). Up to 24 blocks; they go once their gap leaves the bottom. `gap_size` is now the half width × the body's radius (1.1); the white rim stays.
- **Top:** nothing is cut in the top `cut_from` px (40); a body up there still splashes.
- Tests (now 32): blocked water is below the body, falls away after it leaves; a gap only under it (not above or beside), refilling once it leaves and gone later; the top isn't cut; blocks are capped and one stays open per body; a moving body's band is between where it was, not at the ends.
- Checked in rail: holding still, a clean gap straight down; flying across, one diagonal band falling away behind.
- **Tapered gap** (your note: the cut under a moving body was a straight band with a flat end): the water closes back in below a body. The gap's half width narrows on a curve (`FallDef.gap_width`: r × √(1 − below / `gap_reach`)) and shuts `gap_reach` (140 px) below it in a rounded point; the white rim thins with it. The rim used to be a fixed 4 px, which hid the narrowing on a small body (the player's radius is 6), so `gap_size` is up to 2.0. Measured while flying across: 23 px wide just under the player → 6 px at 130 px down. Lower `gap_reach` for a shorter, rounder cut; raise it for a longer one. Test: narrows, shuts at the reach, still wide halfway (a curve, not a V).
- **Smooth cut** (your note: it curved but stair-stepped): the hole and its white rim were hard-edged (a thin diagonal line aliases into steps, more so scaled up) and the rim was roughened with the foam noise (stretched tall, so it stepped along a diagonal). Both edges are now anti-aliased and the rim has no noise. That showed white "rungs" where one block handed over to the next, so a block now knows when the same body's next block carries straight on, and those shared ends are pushed out a little along the same line (no edge there). `gap_reach` doubled to **280** (the cut goes twice as far down before it closes).

## Select box: one 2D select tool (2026-11-26). `addons/select_box`.

- **What**: an editor plugin replacing Select / Move / Rotate / Scale with one box around the selected Node2D(s). Drag inside to move (Shift: one axis), corners and edges to resize (Shift: keep aspect, Alt: from the middle), the knob above the top to rotate about the middle in 1° steps (Shift: 15° steps, Alt: about the origin). Esc or right click mid-drag cancels; every drag is one undo step. A click inside the box without dragging selects the smallest thing under the mouse (so pieces inside a big selected node stay pickable); clicks outside, and Shift/Ctrl/Alt clicks, go to Godot as before.
- **Resizing**: pieces with a `size` (Exit, ZoomZone, Area) get a new size and position (no scale); everything else (sprites, polygons, terrain pieces, groups) is scaled. Nodes with nothing drawn (Marker2D, Entrance) get a small box: move and rotate only. Several selected: one screen box around them all. The scene root can't be dragged from inside its box (it covers the level), only resized from its handles. Godot's lock is respected.
- **Try**: it's enabled in Project Settings → Plugins (reload the project if it isn't ticked). Stay in Godot's Select mode (Q). The **Box** button in the 2D toolbar turns it off.
- Not yet: grid/smart snapping (Godot's snap settings aren't reachable from a plugin), resizing Water (left/right) and Waterfall (width/length) as boxes. Test: `tests/test_select_box_math.gd`.

## Waterfall gap: a path, not blocks (2026-11-26). `plans/waterfall-gap.md`.

- **Why it stepped:** the gap was a union of blocks, each with its own top edge and its own taper start; wherever two met there was a corner (and any up/down movement left a step). Smoothing the rim couldn't fix a step in the shape.
- **Now:** the gap is the body's **path in the flow's own space**. Each parcel of water only falls, so its phase `travel(y) − time` is fixed; the parcel passed the body's height when the body's own phase was the same. Each body keeps a **trail** of samples `{ x, y, t, s }` (a new one after 1 px or 1/30 s; the newest is the body *now*, frozen when it leaves; up to 24, a full trail drops every other sample of its older half; old samples whose water has left the bottom go). The gap at a pixel is the trail at the pixel's phase, by **Catmull-Rom** (one smooth curve, no kinks at samples), measured **sideways** (straight walls under a still body), **widened** by half the x the body swept while the water passed it (a fast pass isn't a thin sliver), tapered over `gap_reach`, closed above the newest sample (not reached yet / fell after it left) and before the oldest. Phases are clamped to keep falling (a body diving faster than the water just closes that bit). Up to 2 bodies (the player first).
- **Edges:** no rim. The gap's distance is merged into the fall's **edge** before the silhouette and the foam field, so its walls get the same noise-wobbled outline and white border streaming down as the sides (full `edge_foam`, no lip pinch). `gap_rim` and the "smooth edges without noise" special case are gone, as are blocks, `BLOCK_MOVE`, `block_ends`, the hand-over patches, `FallDef.blocked` / `gap_width`.
- **One deviation from the plan:** no separate `trail_end` uniform; the newest sample is frozen when the body leaves, and its phase is the end phase (the same maths, one array less). `trail_start` / `trail_count` are int arrays (not `ivec2`).
- **Twin:** `FallDef.catmull`, `gap_center(trail, sp)`, `gap_distance(...)`, `clamp_phases`; `Waterfall.gap_at` / `gap_distance` use them.
- Tests (replacing the block tests; now 36): a still body cuts straight down (same x at every depth, not above or beside, closed past the reach); moving sideways the centre changes smoothly (1 px steps down, no jump over 1.5 px, no kink); moving up and down the same for x and y; a fast pass is at least 2r × the taper wide; after leaving, the water just under its last place falls back in while the cut-off water below is still cut, then it's gone; a fast dive keeps phases falling with no NaNs; `cut_from`; the trail and body caps; `gap_at` matches the twin.
- Checked in rail flying across with an up-and-down wobble: one smooth curve trailing behind and falling away, white wobbly edges like the sides, no steps.
- **Arched top** (your note: closing after leaving the top was a straight line): the gap's top arches down toward the walls by `gap_round` (1.0) × its half width. While a body is in, it hugs the body; after it leaves, the falling top keeps the curve, so the water closes in from the sides first. 0 gives the flat top. Test: after leaving, the walls' top is lower than the centre's (flat with `gap_round` 0). Checked in rail flying up out of the top.
- **Foam on the player** (your note): while a body is in the fall, `FallDef.body_foam_effect` (water: `fall-foam.tres`) churns on its top, fitted to 4 × its radius, drawn **over it** (z = the body's own z + 1, absolute) and following it; when it leaves, it stops making foam and goes after 1.2 s. The splashes carry on as before. Test: the foam is the look's effect, over the body's z, on its top, follows it, stops on leaving. Checked in rail: a white foam cap churning on the player's top, over the sprite.
- **Body foam in front** (your note: it drew behind the player): it used the body node's own z + 1, which tied with the player's rig parts (their own z 1) and lost. It now goes one above the highest z of anything visible in the body (`Waterfall.top_z`, rechecked every 0.5 s). In rail: foam z 2 over the player's top z 1, drawn over the sprite. Test: over a child part with a higher z than the body.

## Underground UG1–UG2: depth looks, the player's light, light zones (2026-11-26). `plans/underground.md`.

- **UG1, depth instead of time:** `Area.time` has a fourth mode, **Depth**. The area's `Depth` group holds `depth_keys` (`DepthKey`: a world `y` and the area's own atmosphere or an overlay on it by `weight`, like the day cycle's keys), `depth_follow` (player or the view's middle), `depth_ease` (1.2 s) and `depth_preview` (the height the editor shows). The followed height eases; the look is remade only when the blend between two keys moves 1 % (`DEPTH_STEP`), so no redraw every frame. The clock is ignored. New overlays: `content/atmospheres/cave.tres` (dim, cool, glow 0.6) and `deep.tres` (dark, glow 1, so lamps and the player's light are fully on).
- **UG2, the player's light:** `PlayerLight` (`areas/pieces/player_light.gd`), a LampLight that follows the player with a little lag. Not always on: its brightness is the look's glow, so it's off on the surface, half in the cave look and full in the deep. No halo or terrain shadows (they'd rebuild every frame).
- **UG2, light zones:** `LightZone` (`areas/pieces/light_zone.gd`), a LampLight whose texture is a rectangle (`size`, `centre`) with `spill` px of falloff past it. The node is where the light comes from (rims face it); inside, it dims by `inside_fade` away from the node. `kind` Crystal or Lava sets a starting look (crystal: cool, rims, colour-held lines; lava: warm, red held lines, strong fade, so it reads as light from below). Always on. Glints, embers and haze are AmbientEffects placed with it.
- **AmbientEffect + heat haze:** ambient effects ignored refract layers (only played effects used them), so heat haze drew as white puffs. They now get the refract material. New effects: `embers.tres` (rising, flowing, unlit) and `lava-haze.tres` (a wide box of haze).
- **Down (`areas/down.tscn`)** is now the underground test area: time Depth, keys own at 500 / cave at 1400 / deep at 2700; a crystal shelf at y 1600–1830 on the left with a Crystal zone and glints; a lava lake stand-in at the bottom (a flat glowing polygon between two banks) with a Lava zone from the surface, embers and haze; a PlayerLight. Rain exposure 0.
- Tests: `tests/test_underground.gd` (12): key lookup clamps and blends, look at and between keys, easing, a depth area follows its height not the clock and redraws only in steps; the player light scales with glow and follows; zone falloff inside and out; zone kinds; the baked texture covers the rectangle and spill; an ambient haze gets the refract material.
- Checked with screenshots: the crystal shelf lit cool with halftone fringes; the bottom dark with the banks lit orange from below, embers rising and the lava edge wobbling under the haze.

**To try:** fly down Down slowly and watch the look darken from the start ledge through the cave to the deep; your light grows as it does. Sit by the crystals and by the lava. Tune `cave.tres` / `deep.tres` and the zones' `strength`, `spill`, `inside_fade`.

**Next:** UG3 (lava falls and pools) is still "to plan". The oil-and-tears plan follows.

## Oil OS1: the slick (2026-11-26). `plans/oil-and-tears.md`.

- **The film:** `fx/oil.gdshaderinc` (`film_thickness`, `film_step`, `film_color`, `oil_film`): domain-warped fbm (two warp levels, each drifting at its own slow rate) as the film's thickness; near-black where thin, a gold-brown band just above, then a cosine rainbow. With `tones` > 0 the thickness is cut into that many flat steps **before** the colour, so there are exactly that many colours (no anti-aliased edge in the end; hard steps). Called with world positions and `TIME` everywhere, so oily water and slicks line up.
- **Noise:** moved into `fx/noise.gdshaderinc` (guarded with `#ifndef`, so including it twice is fine); `fx_common.gdshaderinc` includes it. Nothing else changed for the other shaders.
- **`OilFilmDef`** (`defs/oil_film_def.gd`): `scale`, `speed`, `warp`, `bands`, `phase`, `dark`, `gold`, `tones`, `stretch`; `apply(material)`; the GDScript twin (`hash12`, `vnoise`, `fbm`, `thickness`, `stepped`, `color_of`, `film_at`). `content/oil/slick.tres` (scale 120; the rest default, tones 5).
- **On water:** `Water.film` / `film_amount` (0.85) / `film_depth` (40 px). On the **piece**, not the feel: the colours and cel are on the piece already, the feel is only motion. The film covers the bands `film_amount` of the way at the surface, fading out over `film_depth`, and hides what's behind it a little.
- **On its own:** `OilSlick` (`areas/pieces/oil_slick.gd`, `@tool`): outline from its first Polygon2D child (hidden while playing, up to 48 points), drawn by an internal child with `fx/oil_slick.gdshader`: the film, a soft edge that wobbles inward (noise on the distance to the outline), lit and hazed by its layer's look (darker at night). Shows in the editor.
- **Down:** an oily pool on the right ledge (y 2252, x 700–1084; the ledge is a basin now) and a floor slick on the left floor at y 1140 (a thin lens). The deep key moved to y 3000 so the pool isn't fully in the dark.
- Tests: `tests/test_oil.gd` (10): with tones the film has exactly that many colours; smooth has many; steps keep their middles; thin is dark; speed 0 is still, speed > 0 moves; thickness in 0..1 and varied; water and slick get the same film uniforms and both shaders call `film_thickness(world, TIME)`; plain water has no film; the share at the surface and its fade; long outlines thinned.
- Checked with screenshots: banded marbled film on the pool's top and on the floor slick.

**To try:** the floor slick at the left floor (y 1140) and the pool at the right ledge (y 2250). Flip `tones` to 0 on `slick.tres` for the smooth look and say which reads better (the plan's open question). Try `phase` (0, 0.33, 0.67) for the full rainbow, `stretch` (3, 1) for streaks.

## Oil OS2: oil falls and oil pools (2026-11-26).

- **`FallDef` Oil group:** `film` (null: none, so water falls are unchanged), `film_strength`, `creep_height` (0.35 of the length, from the bottom), `creep_fingers` (how far the fingers dip **below** the line, so the film never shows above `creep_height` + its 24 px band), `creep_speed`, `seam`.
- **`fx/fall.gdshaderinc`:** the film on the fall at (world x, flow × 0.25), so it's stretched down the fall and dragged by the flow; a ragged, breathing creep line (two noises across the width); in the bottom `seam` share it blends into the pool's top computed at the same world point. Twins: `FallDef.creep_line`, `film_share`, `seamed`.
- **The pool's top is one function,** `oily_top()` in `fx/oil.gdshaderinc`, used by the water and by the fall's seam: the film, broken up and darkened near a **churn** (where a fall lands; full to half its radius, gone at the radius) with slow ripple rings bending the film out to twice the radius. Drawn only; the springs are never pushed. `Water.set_churn(gx, radius, strength)`; the fall sets it (radius 3 × its bottom width) when an oil look lands in water with a film, and clears it.
- **`Waterfall.pollution` / `set_pollution(0–1)`:** the creep is the look's × p and the pool's film is its own `film_amount` × p (remembered the first time). Tween it to make the slick climb or recede. No gameplay on top.
- **Content:** `content/falls/oil.tres` (slow: speed 55, accel 220; near-black base, dark-brown foam only past a high cut, glossy grey under layer as the light streak, ink 1.5 px, no roar, film on), `content/water/oil.tres` (a thick feel: stiff damping, little interaction, almost no chop), `oil-blob.tres` (glossy blobs welling up: metaball, 2-level posterize, outline) and `oil-drips.tres` (heavy drips) for the bottom.
- **One deviation:** the plan's `oil.tres` water "with near-black tones, cel, film on" can't be one resource, because a water feel is motion only; the pool is a `Water` with feel `oil.tres` and its colours and `film` set on the piece. Use the **same** `OilFilmDef` on the fall and the pool so the seam matches (both use `slick.tres` here).
- **Down:** an oil fall from a lip on the right wall (x 975, y 1945; flipped to fall left a little) into the oily pool, which now has the oil feel.
- Tests (oil suite now 17): at the very bottom the fall is the pool's colour, above the seam it's the fall's; the creep line is never above `creep_height`, the share is 0 past it + the band and 1 at the bottom; the creep wanders; the churn is full near the landing and 0 past its radius; water looks have no film, the oil look does; an oil fall into an oily pool feeds the seam and churns the pool (cleared after); pollution 0 / 0.5 / 1 moves the creep and the pool film together.
- Checked with a screenshot: the dark sheet with the banded film creeping up its lower part, black glossy blobs at the base, the pool dark round the landing and filmy further out.

**To try:** the oil fall at the right wall, y 1950–2250. With the game running, change `pollution` on `Pieces/OilFall` in the remote inspector (0 → 1) to watch the slick climb and the pool's film come back. Tune `creep_fingers` and `creep_speed`.

## Tears TR1: the tear (2026-11-26).

- **`fx/tear.gdshader`** (from `metablob.gdshader`): up to 8 drifting balls melted into one field, times `1 + wobble × (noise − 0.5)` with the noise crawling, so the edge is ragged and moves. The fringe is halftone dots on the **world grid** (rotated by `angle`); each dot is a **hole** onto the other side. Dot radius grows through the edge band (`edge_softness` × the field level wide) and passes 0.71 of a cell well inside, so the dots merge solid. A thin rim where they merge; fringe dots tinted toward the rim colour (`fringe_tint`).
- **The other side, in screen space** (aspect-correct `SCREEN_UV` + `parallax_offset`): domain-warped fog in `fog_tones` flat tones between `fog_a` and `fog_b`; up to 3 star layers (a hashed grid, one star per lit cell, random offset, size and colour between cool white and pink; deeper layers more, smaller and shifted less by the parallax), twinkling; rare four-point sparkles flashing (a high power of a sine).
- **Open and close:** `open` maps to the field level the edge sits at, `threshold / open²` (0: never reached, nothing drawn), so a small opening is a scatter of dots at the balls' cores that grows into the whole tear.
- **`Tear`** (`areas/pieces/tear.gd`, `@tool`): `def`, `size` (the rect it draws in, centred on the node), `start_open`, `open_amount`, `open()` / `close()` / `toggle()` tweening over `open_time` (1.6 s), `parallax` (0.04: the other side shifts a little as the camera moves). In the glow group. **T** opens and closes every tear in debug builds (`debug_key`).
- **`TearDef`** (`defs/tear_def.gd`) + `content/tears/warp.tres` (the defaults). It already carries the TR2 fields (halo, leak effect, hum).
- **Down:** a Warp tear in mid-air at (560, 820), between the start ledge and the cave.
- Tests: `tests/test_tear.gd` (6): dots are nothing outside, grow through the band and merge inside; open 0 shows nothing at any field, 1 the full shape, a small opening only the cores; the other side is screen space and the parallax depends on the camera only (two tears anywhere get the same); open / close / toggle; a tear can wait closed; the def reaches the material.
- Checked with a screenshot: a wobbly pink-rimmed hole with a halftone fringe, banded violet fog and stars inside.

**To try:** fly to y 820 in Down; press T to close it into dots and open it again; move around it and watch the inside stay put (shifting slightly) while the dots stay on the print. Tune `wobble` / `wobble_scale` for a more ragged edge.

## Tears TR2: the tear in the world (2026-11-26).

- **Bent space:** the tear shader is now `fx/tear.gdshaderinc`, included by `fx/tear.gdshader` and `fx/tear_halo.gdshader` (defines `HALO`, reads the screen). With `TearDef.halo` > 0 the Tear uses the halo one: outside the edge, out to `halo_reach` × the edge's field level, what's behind is sampled offset along the field's gradient, so it's pulled toward the tear (strongest at the edge). Off: the plain shader, no screen read. On for the Warp look (7 px). Twin: `TearDef.halo_bend`.
- **Glow in Compatibility:** the project has no HDR 2D, so colours past 1 are clamped; `brightness` > 1 only pushes the inside and rim toward white. What makes it the brightest thing at night is that it's a glow node (it skips the light) while the scene around it darkens. Real bloom would need HDR 2D and a glow pass; not done.
- **Warp motes:** `TearDef.leak_effect` (`warp-motes.tres`: pink motes from a circle, drifting on a flow field and the wind, unlit); the Tear carries it as an AmbientEffect whose rate follows `open_amount`. Hook for later: `Tear.open_near(tree, point, reach)` (how open the most open tear nearby is), plus `opened` / `closed` signals and the `tear` group, for the upward Black Ink rain when RN5 exists. No story logic.
- **Hum:** `TearDef.hum` (`tear_hum`, a placeholder: a low beating drone generated as a 4 s seamless loop, `content/sounds/wav/tear_hum.wav`), by distance within `hum_range` (700 px), times how open it is. `TearDef.hum_gain`.
- **Cost:** GPU timing reads 0 in Compatibility, so measured as uncapped frame time in Down at the tear (380 × 380 rect, 1920 × 1080 window): closed 4.99 ms (200 fps), open with halo 5.37 ms (186 fps), open without halo 5.94 ms (168 fps, a noisy run). So about 0.4 ms for an open tear this size, give or take the noise; no low-res inside needed. A quality hook is there anyway: `Tear.quality` (0–2, a static for a settings menu later) drops star layers (`TearDef.star_layers_for`).
- **Occlusion:** `Tear.occlude` FADE or OUTLINE adds an Occluder targeting it (like the Waterfall), and `occlusion_rect()` gives the occlusion manager its box.
- **Workshop library:** new kinds Oil (`content/oil`) and Tears (`content/tears`), so the library test covers the new content.
- Tests (tear suite now 13): the halo bends nothing when off (and is strongest at the edge, gone at its reach); the halo shader only when on; the hum falls with distance and is 0 past its range and when closed; lower quality draws fewer star layers; the motes follow the opening; `open_near` and the signals; a front tear gets an occluder and its box.
- **Whole suite:** 452 cases, 8 failures and 2 errors, the **same 8 tests that fail on the commit before this work** (light town night, terrain float_rock, afterimage, world editor side panel, effect timeline, atmosphere backdrop, sfx room music, waves starter); none are new.
- Checked with a screenshot: the tear with motes leaking out; the halo shows as a slight bend in the rock lines round its edge.

**To try:** at the tear (y 820): fly round it for the halo and the hum, T to close and open. Raise `halo` on `warp.tres` for a stronger bend.

**Next:** your review of UG1–UG2, OS1–OS2 and TR1–TR2 in Down. Open: UG3 (lava falls and pools) still needs planning; tones vs smooth for the film; real bloom if wanted.

### Tear follow-up: black print, solid rings (2026-11-26)

- **Your note:** halftone black, the glow ring solid instead of a gradient and black, then a solid magenta ring inside it.
- The fringe dots are black (`dot_color`; no longer holes onto the other side). Where they merge: a solid black **rim** (`rim_width` each side of the merge, in field-level units), then a solid magenta **inner ring** (`inner_width`, `inner_color`), then the window. Hard, anti-aliased edges. `fringe_tint` is gone. Twin: `TearDef.band_at` (test added).
- **Your note:** only black; the innermost ring should vary or pulse more than the outer ones. The inner ring is black now too (all three bands black). Its width pulses (`inner_pulse` 0.6 × its width at `inner_pulse_speed` 2.2, phase shifted round the shape so it doesn't breathe all at once) and crawls along the edge with its own faster noise (`inner_wobble` 0.8, `inner_wobble_scale` 4), so the window's edge is lively while the dots and rim stay steadier. Twin: `TearDef.inner_width_now` (test added). The stars and leaking motes are still pink-white.
- **Your note:** the inner ring more volatile, bits of blob breaking off. Inside the inner ring, lumps of noise drift toward the middle (in the shape's own space) and are cut by a level that's low at the ring (lumps still joined, a ragged edge) and rises past 1 by `break_reach` (1.4 field-level units), so they pinch off, travel inward and shrink away. `break_scale` (5; higher: smaller bits), `break_speed` (0.9). Twin: `TearDef.break_cut` (test added). First try tied the noise to the field level and gave streaks and moiré rings; dropped.
- **Your note:** the in-between streaky version (brush strokes along the curve) was better than lumps drifting to the middle. `TearDef.break_style`: **Streaks** (default; the noise follows the field's level, so bits are strokes along the curve) or Lumps (the drifting blobs). `break_reach` back to 0.9. The streaks are only computed within the reach, which also removes the faint moiré rings the first version drew near the blob centres.
- **Your question:** can the blobs vary in size? Yes: each ball now has its own radius. `size_spread` (0.45: fixed differences up to ± that share of `ball_radius`, from a hash of the ball's index) and `size_pulse` (0.3: a slow swell and shrink, ± that share, at `size_pulse_speed` 0.6, each ball at its own rate and phase). 0 / 0 is the old look. Twin: `TearDef.ball_radius_at` (test added). In Down it now shows uneven lobes (a big lobe and a smaller one) that change over time.
- **Your question:** could they be septagons? Each ball's field now uses a polygon distance (`TearDef.poly_len`: level lines are regular n-gons) instead of a round one. `sides` (7; 0 = circles), each ball turned its own way and spinning slowly (`ball_spin` 0.15 rad/s, each its own direction). Where balls merge the corners still melt together. In Down: faceted heptagonal lobes with straight edges and corners, joined smoothly. Test added.
- Tried pentagons: `sides = 5` on `warp.tres` (the code default stays 7).
- **Your note:** 3 pentagons, 2 heptagons; now and then spin 2–4 of them faster. `TearDef.ball_sides` (sides per ball; `warp.tres`: 5, 5, 5, 7, 7; missing or 0: `sides`). The balls' turns are now stepped by the Tear (`ball_rot` in the shader) so they can change speed: each spins at `ball_spin` its own way, and every `spin_burst_every` s (4, ± half) `spin_burst_min`..`max` (2–4) random balls spin up to `spin_burst` × (10) and back, easing over `spin_burst_time` (1.4 s). In the editor they hold still at their starting turns. Tests: sides per ball, the burst envelope and speed, picks of 2–4 different balls, bursts happen when stepped.
- **Your note:** the spin longer; spin, slow down, spin the other way. A burst now lasts `spin_burst_time` 4 s and follows `sin(2πu)·sin(πu)` (scaled to ±1): up to `spin_burst` × one way at about a quarter, slowing to a stop at the middle, up the other way at about three quarters, settling back to the slow spin at the end. Smooth throughout. Tests: one way first, stopped in the middle, the other way after, peaks ±1, the reverse really reverses.

### Oil follow-up: a plain black fall (2026-11-27)

- **Your note:** the first pass looked muddy; simplify it, more like a regular waterfall with black water and purple edges and drops.
- `content/falls/oil.tres` is now the water look's settings (speed, foam, under layer, band) with a near-black base (alpha 0.85), purple foam (`#9e57e0`-ish) and a dark purple under layer. No film, no creep, no outline; the roar is back. New purple copies of the water effects: `oil-foam`, `oil-spray`, `oil-splash`, `oil-shot-spray`.
- The Down pool: black water (cel) with a purple surface line; no film, calm feel. The film, creep, seam, churn and pollution code stay (a look with `film` set still uses them; tests now build such a look themselves). `oil-blob`, `oil-drips`, `water/oil.tres` and `slick.tres` are unused for now.
- In Down the purple is dimmed by the depth look; raise `foam` brightness on `oil.tres` if it should pop more.
- **Your note:** no foam or particle splash; solid black. `oil.tres`: base pure black at alpha 1 (no top fade), no under layer, purple only on the sheet's edges (and lip/bottom bands). No bottom effects, no foam band, no stir, no enter / body / shot effects. The purple-foam effect copies stay in `content/effects` unused.
- **Your tuning** (kept): black foam, deep purple base, speed 30, and a second fall in Down.
- **Halftone on the base:** `FallDef` Halftone group: `dots` (the biggest dot as a share of a cell; 0: off), `dot_color`, `dot_size` (grid px), `dot_angle`, `dot_scale` (noise patch px), `dot_speed` (drift), `dot_flow` (0: the noise stays put; 1: it rides the flow). A dot grid in the sheet's own space; each dot's size follows two octaves of smooth noise drifting slowly, so patches of dots swell and fade. Base tone only (not the edges). `oil.tres`: dots 0.7 in a lighter purple (black dots on the deep purple barely showed, especially under the deep look). Twin: `FallDef.dot_radius` (test added).
- **Your note:** black halftone, slowly moving upward. `dot_color` black on `oil.tres`; `dot_speed` is replaced by `dot_drift` (px/s; default (0, −12): the noise patches rise slowly; the finer octave moves at 40 % of that so patches change as they travel).
- **Your note:** denser halftone noise, or controllable. New `dot_density` (0 sparse patches, 0.5 the old look, 1 nearly all the base): it moves the noise level where dots start. `dot_scale` is the noise's patch size (smaller: finer, busier noise). Twin and test updated. (With a black base, black dots don't show: give the base a colour or the dots a lighter one.)
- **Your note:** a fixed twinkling starfield in the falling smears, like the warp's but just stars. The tear's star code moved to `fx/stars.gdshaderinc` (`star_field`, shared). `FallDef` Stars group: `stars`, `star_layers`, `star_density` (per screen height), `star_cool`, `star_pink`. Drawn in the base, fixed to the screen (so the fall pours past them), under the halftone dots. `oil.tres`: stars on, density 28 (12 showed only a couple in a narrow fall). Test added.
- **Your note:** a brushy streak on the outside edge. `FallDef` Brush group: `brush_width` (how far strokes reach in from the edge), `brush_out` (how far they reach out past it), `brush_thin` (stroke width), `brush_long` (stroke length), `brush_fill` (how solid at the edge: 0 a few, 0.5 broken strokes, 1 a solid band). Strokes are thin, long noise riding the flow, cut by a level that rises away from the edge, in the foam colour; they also apply to the gaps' walls. The sheet's mesh is padded by `brush_out`. Two fixes on the way: the noise's position down the fall now uses the fall's average speed (the flow's own px are squeezed on a slow fall, so the first try gave endless vertical stripes), and its contrast is stretched (averaged noise sat near 0.5, so medium settings drew nothing). `oil.tres`: width 32, out 12, thin 6, long 90. Twin: `FallDef.brush_cut` (test).

### Selecting water, falls and tears in the editor (2026-11-27)

- **Your note:** couldn't select the oil pool to move it. Water, Waterfall and Tear draw through internal children, so Godot only picks them by clicking near their origin (the pool's is the area's top-left corner), and the select box didn't know their extent.
- Pieces can now say where they are with `edit_rect()` (Water: left..right × surface..depth; Waterfall: the sheet's box plus its ragged edge; Tear: its rect). The select box uses it for their box, and a click outside any box whose smallest hit is such a piece selects it (anything else is left to Godot, as before). A Tear is scaled by the box, not resized from its corner. Test in `test_select_box_math.gd`.
- Needs the Box tool on (the 2D toolbar's Box button) and the plugin reloaded: disable and enable Select Box in Project Settings → Plugins, or reload the project.

### Oil pool: stars and halftone (2026-11-27)

- **Your note:** the pool should have the fall's stars and halftone, with the stars refracted. The stars and halftone moved into `fx/space.gdshaderinc` (uniforms + `space_stars` / `space_dots`), used by the fall and now the water. `Water.space_from` (a FallDef: the pool takes that look's Stars and Halftone settings, so it always matches the fall pouring into it; `FallDef.apply_space`) and `Water.star_refract` (how much the water's refraction bends the stars; 1: as much as what's behind). The halftone grid sits in the water's own space; the foam line stays on top. Down's OilPool: `space_from = content/falls/oil.tres`. Test added.

### Tear: a black border where its halo cuts falls and water (2026-11-27)

- **Your note:** near falls the tear cuts out the whole fall (foam and base); it looks good, but needs a thick black border at the intersection. The halo shows the screen as copied before the falls (and water) were drawn, so inside it they vanish. Now a black border (`TearDef.cut_border`, 8 screen px) runs along the halo's outer edge wherever it's over a fall's sheet or a body of water: the Tear looks up the area's falls and waters near it every 0.25 s and passes their world boxes (up to 6) to the shader. Over a plain background there's no border (nothing to cut). In the editor the falls aren't drawn into the screen copy either, so the cut shows there too. Twin: `TearDef.on_cut_border`, `Tear.cut_box` (test).
- **Your note:** the cut didn't happen with the tear near the screen's edge. Godot makes the screen copy at the first thing that reads the screen: with the pool on screen that's the water (drawn before the falls, so they're cut); with it off screen it's the tear itself (after the falls: nothing cut). The tear now adds a BackBufferCopy just under the lowest z of the falls and water its halo crosses, so the copy is taken before them every time (hidden when nothing's under the halo).
- **Your note:** bring back the radial burst, ink drawn toward the tear, for the border. Inside the cut, ink streaks radiate from the border toward the tear and are drawn in (`TearDef.cut_streaks` 0.7 amount, `cut_streak_count` 14 around, `cut_streak_speed` 0.6, `cut_streak_reach` 0.8 of the halo's band): thick at the border, thinning toward the tear (the same streak trick as the inner ring). Twin: `TearDef.streak_cut` (test). Checked with the tear near the left edge of the screen: the fall is cut, with a black border and ink claws reaching in.
- **Your note:** the star fields should move up at twice the halftone's speed. `FallDef.star_drift` (2.0): the stars move with `dot_drift` × this (on falls and pools that use the look), converted from world px/s to the screen-fixed field's units, so with your `dot_drift` (0, −30) they rise at 60 px/s. 0 holds them fixed to the screen.
- **Your note:** give the oil fall the water's star refraction, and more of it on both. `FallDef.star_refract` (14 screen px): the fall's stars are seen through the flow, bent by noise riding down with it. The water's `star_refract` default is up from 1 to 2.5 (× its 6 px refraction: about 15 px).
- **Your note:** the same outer streaks on regular waterfalls. `content/falls/water.tres` gets the oil fall's brush settings (width 32, out 12, thin 6, long 90): white strokes reaching in from and out past the sides. Checked on rail's big fall.
- **Your note:** the under layer ran far too fast; slower than the foam. `water.tres` `under_speed` 2.7 → 0.6 (× the flow; the foam is 1). `FallDef.under_speed` can now go down to 0.1.
- **Your note:** waterfall refraction, maybe a vertical shear. `FallDef.refract_shear` (0: the old round wobble; 1: what's behind dragged up and down in thin columns riding the flow, barely sideways). With refract on, the see-through parts now draw the base over the **bent** background (before, alpha blending showed the real background through them, so the bend only showed on opaque parts). A refracting fall adds a BackBufferCopy (whole screen) just before its sheet: effect groups (CanvasGroups) use the same back buffer, so without it the fall read an effect's drawing (blue smears). A rect-sized copy came back black in Compatibility, so it's the whole screen (one copy per refracting fall on screen). `water.tres`: refract 10, shear 0.8 (left uncommitted with your base_alpha / top_fade edits there).
- **Your note:** going into a waterfall turned all water on screen opaque. Same cause as the blue smears: entering spawns foam and splash effects drawn through CanvasGroups, which use the back buffer the water reads as "what's behind". Each Water now adds a whole-screen BackBufferCopy right before its body. Checked in rail with the player inside a fall: the river stays see-through. (One screen copy per water body on screen.)

### Sky over the ocean: SK1–SK7 in one pass (2026-11-27)

Done in a single pass at your request (no stop between milestones), one commit. All of it is in `areas/biome_ocean.tscn`.

- **SK1 clouds.** `CloudDef` (`defs/cloud_def.gd`; presets `content/clouds/bank`, `streak`, `heap`), `CloudShape.build` / `outline` (`game/cloud_shape.gd`): flat base (wobble and the odd step by `flat_base`), a faceted top (value noise every `facet` px joined by straight lines, under an envelope that's blunt at the head, domes over the body and falls into a long tail), tail strands as wedges, stacked tiers each with its own flat base. `Cloud` (`areas/pieces/cloud.gd`, @tool, Reroll button) draws it as one triangle array through an internal child with **its own shader**, `fx/cloud.gdshader` (separate from `fx/depth.gdshader`, with the same look uniforms so `AtmosphereDef.set_look` feeds it through `Area.track_look`): bands by height (underside, body, lit top; halftone dots in the cloud's own space where they meet), a rim strip inside each edge lit where it faces the light, ink outline none / thin / heavy.
- **SK2 field.** `CloudField` (`areas/pieces/cloud_field.gd`): weighted defs, `cover` × `max_count`, a y band, min gap at spawn, drift = wind × layer `drift` × per-cloud variation, wrap to the upwind side off-screen with a new seed, slow `creep` reshaping, tails stretching with the wind. Its x span covers what a far layer shows (`layer_span`). The ocean has wind 40 px/s (light gusts) and three fields: streaks and banks far (no ink), banks and heaps at -600, 2–4 big ones at -300.
- **SK3 sun and moons.** `Progress.day` (saved; `WorldTime` bumps it at midnight, resting past midnight too). `SkyBodyDef` (`content/sky/sun`, `moon`, `small_moon`), `SkyBody.place` (setting only, drift per day, wraps past midnight), phases. The Backdrop has `bodies`, `horizon` (0.78 here), `open_sky`, `bodies_aim_light`, `preview_day`, and a **sky pass** (`fx/sky.gdshader`, an internal ColorRect between the gradient and the picture, untinted). Sun: flat disc, banded halftone halo, reddens and squashes low, halo widens along the horizon, clipped by the horizon. Moon: maria, phase terminator, opaque earthshine dark side at night, thin ink outline, amber low. Small moon: bite with straight broken walls and a dark wall band, 4 trailing fragments. While a body is up `Area.aimed` → `SkyBody.aim` points the look's sun from it toward the screen's middle (after the cycle), and the `sky_light` shader global (new `[shader_globals]` in project.godot) carries it to clouds.
- **SK4 clouds through the day.** `AtmosphereDef` Clouds group: `cloud_under`, `cloud_tint` (added: whole-cloud multiply so night clouds go to silhouettes; the plan only had under and rim), `cloud_rim`; all blend in `look_at`. Dusk lights the undersides brighter than the tops; night: navy silhouettes with moonlit rims. Silver lining: rims get stronger near the brightest body (per pixel, toward it). `WeatherPhase.cloud_cover` (−1: follows the rain) → `WorldWeather.cloud_cover()`; a field takes the more of its own cover and the weather's.
- **SK5 stars.** In the sky pass (`sky_stars` in `fx/stars.gdshaderinc`; the old `star_field` is untouched): brightest first, from the top down to `star_fade` × strength, ~1 in 40 with a 4-point glint, cool / warm / rare pink, optional halftone faint layer and a faint band (`star_band`, off), thinned near a lit moon and dimmed at full moon. **Your note:** the field stays static (fixed to the screen): no wheel with the hour, no camera parallax. `AtmosphereDef.stars`, `star_fade`, `sky_glow`, `sky_glow_height`. Night: stars 1, darker zenith, a navy horizon glow; dusk: stars 0.15, a warm glow. **Only backdrops with `open_sky` on show stars, glow and meteors**, so rooms and other areas are unchanged at night.
- **SK6 shooting stars.** `ShootingStars` (`game/shooting_stars.gd`): `next_after`, `make`, `streak_at`, `step` (max 2), drawn in the sky pass with a tapering tail, a smoke trace on big ones and fireballs (~1 in 15) breaking into 3 near the end. Backdrop `meteor_rate` (3 a minute at full night), `fireball_chance`, `meteor_angle_range`, `spawn_meteor()`. No sound (later: a faint fizz for fireballs).
- **SK7.** The ocean's own base atmosphere: a bright open sea day (blue gradient sky, pale sea-blue haze). Presets: `areas/pieces/sky/open_ocean.tscn`, `overcast.tscn`, `clear_night.tscn` (a CloudField each; drop into a depth layer, set the band). Checked open_ocean in rail's -600: loads and runs, but rail's art covers it. Not done: the water glitter path (the ocean has no Water yet).
- **Sky bench** (Workshop → Clouds / Sky): gradient + sky pass + three rows of clouds through the cycle's look on the ocean's day; hour and day sliders, Aim light, Hold phase, Sun dir (when not aiming), Reroll, Flip wind, Shooting star. Clouds' defs edit live from the inspector.
- **Cost:** uncapped frame time 14.5 ms in the ocean at night (about 30 clouds, two moons, stars) vs 13.9 ms in rail, on this Mac at the default window. Within budget for now; the cloud shader is cheap, the sky pass is one full-screen quad.
- **Tests:** `tests/test_sky.gd` (41: outline, field, bodies, phases, day count, aim, silver lining, cloud_under blend, weather cover, stars, glow, shooting stars). Four failures elsewhere were there before (terrain_piece float_rock_001, afterimage warm-up, effect_timeline rain_response, town Rest_inn).
- **Try:** ocean, `[` / `]` through 13:00 → 06:00: the sun comes down and reddens into the horizon at 18:45, cloud undersides glow, stars come out from the top at ~19:30, the Moon (day 0: full) and the small moon come down the night. Change days (rest, or Progress.day) for phases and the Moon's later set.
- **Open questions** (defaults used): thin ink on near clouds and both moons, none on far clouds and the sun; phases follow the day count (Moon 8 days, small moon 3); fragments on (the bite's story is yours).
- **Next / tune:** cloud shapes still read a bit mesa-like (big flat bodies); try `lumps`, `facet`, `head` per preset in the bench. The small moon's bite is small at its size; `bite_size` / `size` on `small_moon.tres`.
- **Your note:** the moons much larger. `moon.tres` size 24 → 120 (5×), `small_moon.tres` 12 → 48 (4×); halos, fragments, bite and star thinning scale with it.
- **Your note:** triple the sun; halftone for the moons' phase blacks. `sun.tres` size 30 → 90 (halo reach left at 95 px). The moons' shadow is now halftone: across a wide terminator, dark dots on a grid riding with the disc grow until they merge into the dark side (`fx/sky.gdshader`, cell about r / 16).
- **Your note:** 45° halftones. `dot_r45` in `fx/light.gdshaderinc` (the dot grid turned 45°); the sky's halftones (moon phase dots, sun and moon halos) and the clouds' band dots use it.
- **Your note:** big puffy Moebius-style clouds. `CloudDef.style` PUFFY (bank and heap; streak stays FACETED): round puffs along the dome on a flat base, merged into one outline, then painted back to front (higher puffs behind, lower in front), each a disc with a shadow crescent on its lower right in the underside colour (so it goes warm at dusk, navy at night) and a broken ink arc on its upper edge; the outline's rim and ink go on last. New fields: `ink_color` (grey-blue on the puffy presets), Puffs group `puff_size`, `puff_fill`, `shade`, `inner_lines`. Bank: height 0.3, heap: 0.6 (taller), `under_h` 0.12. Puffy clouds don't creep (rebuilding them is costly); they still drift and wrap. Frame time about the same (~15.5 ms uncapped). Tests: 46 in `test_sky.gd`. **Try:** the ocean at 13:00, 18:40 and 23:00; tune puffs per preset in the Sky bench.
- **Your note:** no horizon in the backdrop (the horizon is art). `Backdrop.horizon` is gone: the sky pass covers the whole screen (no clip, the sky gradient runs to the bottom), the sun and moons travel down past the bottom edge (`Backdrop.BODY_SET` 1.25 screen heights, so they leave whole; art in front hides them first) and the glow (`sky_glow`) rises from the screen's bottom edge. The ocean no longer sets it. The sun's reddening still follows its way down, so it is deep red by the time it leaves the screen.
- **Your note:** more varied puff sizes. `CloudDef.puff_vary` (0: all about `puff_size`; 1: from a third of it to nearly three times it, skewed so most are small and a few are big; `CloudShape.puff_r`). Bank and heap at 0.9; big puffs are still capped by the cloud's height there.
- **Your note:** a horizon in the backdrop again, now in the area (not the screen). Backdrop `horizon_on`, `horizon_y` (area px in the play layer's space; the ocean: 826, the water surface) and `sky_arc` (how far above the horizon the bodies' paths start, in screen heights, 0.78). The horizon moves with the camera like the water does; the sun and moons run from `sky_arc` above it down onto it, so at sunset the sun sits on the water line wherever that is on screen. Nothing of the backdrop is drawn below it (sky colour, picture and sky pass are cut there; underwater is the area's art), and the gradient runs one screen tall down to it (the top colour above), so the horizon colour always meets the horizon. The glow rises from it. The editor draws it as a dashed blue line across the area. Without `horizon_on`: as before (the whole screen, bodies down past the bottom edge). Tests: 48.

### Painted clouds CA1: the pipeline, the art shader, one cloud at noon (2026-11-27)

- **Files.** The drawing is `img/clouds/src/cumulus.png` (`src/` has a `.gdignore`, so Godot doesn't import the 3840 px original); the packed image is `img/clouds/cumulus.png`. The three duplicates in `img/` are deleted. `img/clouds/README.md`: format table, painting rules, the command.
- **`tools/pack_cloud.py`:** `--tone-feather` (geodesic: the tone grows through white only, never across an ink line into the next puff), `--max-width` (2048; Lanczos per channel as floats, after the channels), and it **crops to the silhouette** (+4 px) so the image's width is the cloud's and its bottom row is the base. **The feather default is 40 source px, not 12:** at the default sizes 12 px came out about 3 screen px, less than one 5 px dot, so most tone edges still read hard. Needs numpy / Pillow / scipy (the Homebrew Python here has no scipy; I used a scratch venv).
- **Import:** `cumulus.png.import` is lossless, mipmaps, Fix Alpha Border, detect 3D off. Godot 4 has no per-folder import defaults: for a new packed image copy that `.import` (without its `uid` / `path` lines), or set the options in the Import dock and save them as a preset ("Preset… → Save as default for Texture" would change *every* texture, so don't).
- **`CloudDef`:** `Style.ART`, `ArtTail` (`LEFT` / `RIGHT` / `NONE`), an **Art** group: `art`, `art_scale` (0.5), `art_tail`, `rim_px` (12), `tone_bias`. Preset `content/clouds/cumulus_art.tres` (tail right, `under_h` 0.12).
- **`fx/cloud_art.gdshader`:** the look uniforms copied from `fx/cloud.gdshader`; tone as anti-aliased halftone by dot size (45° grid in the cloud's own space); white = `body`, tone = `under`; the underside by height in the art with a halftone fringe; × `cloud_tint`; light step; rim; ink; haze. **The rim's direction is the gradient of B, not A** (A is flat 1 a few px inside the edge, so its gradient is zero where the rim is; B is the distance field). `channel` uniform for the bench's channel view.
- **`Cloud`:** ART draws one quad (base on y = 0, centred), the seed's image, flipped by `flip_for`. `width()` / `art_size()` from the image; `reshape()` only sets the tone bias (± `CloudArt.BREATHE` 0.08 by `sin(creep / 2)`). `CloudField._box` uses `art_size()` for art clouds.
- **`game/cloud_art.gd` (`CloudArt`):** `tone_value`, `tone_cover`, `under_k`, `compose`, `rim_facing`, `pick_art`, `flip_for`, `art_width`.
- **Sky bench:** a **Channels** menu in the toolbar (normal / ink / tone / rim / alpha); art clouds show at 0.4 × the row scales (2048 px × 0.5 is big).
- **Memory:** 2048 × 1225 RGBA, lossless + mipmaps: about 13 MB of GPU memory per packed image. Fine for a few drawings; for the web build, `--max-width 1536` (about 7.5 MB) is the first lever.
- **Checked:** rendered the cloud at noon outside the editor (depth 0 and -600): black lines, white body, grey areas as halftone fading out at their soft edges and stopping at lines, nothing see-through inside, no dark fringe, the flipped copy trails the other way. **Not checked in the Sky bench itself** (it's an editor panel).
- **Tests:** `tests/test_cloud_art.gd` (10, including the packed image: no ink outside the silhouette, a feathered tone). `test_sky.gd` still passes (48).
- **Try:** Workshop → Clouds → `cumulus_art`, hour 12; the Channels menu to check the packed image; Flip wind.
- **Your note:** the bench needs zoom. Sky bench: the wheel zooms the clouds around the mouse (25%–800%), dragging pans, **Reset view** in the toolbar with the zoom % beside it. **Laptop:** pinch zooms, two-finger scroll pans (with Cmd / Ctrl it zooms), and − / + buttons in the toolbar. The sky stays put; halftone dots grow with the zoom (they're in the cloud's space).
- **Next:** CA2, the art cloud through the day (sunset gradient, sky bleed, night ink, rim).

### Painted clouds: the generated clouds removed (2026-11-27)

At your request ("remove the old clouds and any settings, we only need the image based settings"), CA3's deletion done now, ahead of CA2.

- **Deleted:** `game/cloud_shape.gd` (`CloudShape`), `content/clouds/bank.tres`, `heap.tres`, `streak.tres` (your uncommitted edits to bank and heap went with them), the old triangle-array `fx/cloud.gdshader`, and the 18 outline / puff tests in `tests/test_sky.gd`.
- **Renamed** `fx/cloud_art.gdshader` → `fx/cloud.gdshader`. This also fixes a CA1 bug: `AtmosphereDef.set_look` only sends the cloud fields (`cloud_under`, `cloud_tint`, the rim) to a material whose shader path is `fx/cloud.gdshader`, so under the old name the art cloud never got them. Dusk's underside glow and tint now reach it (checked with a render at 19:00).
- **`CloudDef`** is image only: Art (`art`, `art_scale`, `art_tail`) and Look (`body`, `under`, `ink_color`, `under_h`, `dot`, `dot_edge`, `tone_bias`, `rim_px`). No `style`, no shape, puff, `top` or ink-width fields.
- **`Cloud`:** no `ink` override, no `tail_k`; `reshape(creep)` only sets the tone bias. Default def: `cumulus_art`.
- **`CloudField`:** no `ink` setting, no tail stretch with the wind (`TAIL_MAX` / `TAIL_WIND` gone); a cloud's box is its image × scale.
- **`ShootingStars`** has its own `hash01` (it borrowed `CloudShape`'s).
- **Presets** `open_ocean`, `overcast`, `clear_night` all use `cumulus_art` now (weights and scale ranges otherwise unchanged; overcast and clear night had ink forced off, which is gone). More drawings go in CA4. The ocean itself had no cloud fields in its current state, so it wasn't touched.
- **Sky bench:** its three rows all show `cumulus_art` when opened on a sky body.
- **Tests:** `test_cloud_art.gd` 11 (new: a cloud's size and breathing), `test_sky.gd` 30, both pass. Full suite: 9 failures and 2 errors, none in clouds or sky (sky gradient in `test_light`, `test_sfx` music, `test_waves`, and the ones already listed under SK1–SK7).
- **Close and reopen** any scene with clouds in the editor so it drops the old script state.
- **Your note:** tone opacity. `CloudDef.tone_opacity` (0–1, default 1, Look group): how strongly the grey tone covers the white, fading it toward `body`. The cloud itself stays opaque (the sky never shows through). In the shader, `CloudArt.compose` and a test.
- **Your note:** three buttons, night / day / sunset, to edit each state in one place and see the transitions. Sky bench, a **State** row:
  - **Day / Sunset / Night** jump the hour to that state (Day: the middle of the cycle's longest base span, 12:30; Sunset: the evening dusk key, 18:30; Night: the night key, 21:00; all read from `content/day_cycle.tres`) and put that state's atmosphere in the Workshop inspector beside the bench. Edits show live in the bench (the Clouds group, light, haze, sky).
  - **Cloud** puts the cloud def back in the inspector.
  - **Play** runs the hour on at 1.5 h a second; stop it, or press a state, to edit.
  - **Saving:** Sunset and Night are `content/atmospheres/dusk.tres` / `night.tres`; the Workshop's Save saves them (they're the game's dusk and night for every outdoor area, not just the ocean). Day is the ocean's own atmosphere, stored inside `areas/biome_ocean.tscn`: with the ocean open in the editor the bench edits that scene's copy and marks the scene unsaved, so **save the ocean scene (Cmd+S)**. Without it open, Day edits are on a copy and get lost.
  - The Workshop's Save now refuses a resource stored inside a scene (it used to reload the scene from disk and save that over the file) and says to save the scene instead.
- **Your note:** three states for the cloud too (different colours each); label the rows Cloud and Sky.
  - **`CloudLook`** (`defs/cloud_look.gd`): `body`, `under` (tone and underside), `ink`. `CloudDef` has a **States** group, `day`, `sunset`, `night` (one CloudLook each, saved inside the def); its old `body` / `under` / `ink_color` are gone. `cumulus_art` starts with all three at the old colours (black ink).
  - **`AtmosphereDef.cloud_sunset` / `cloud_night`** (Clouds group, 0–1): which cloud state a look is. `dusk.tres` has sunset 1, `night.tres` night 1, the ocean's day both 0; they blend with the cycle like any light field, so clouds move between their colour sets as the hour runs (19:45, halfway from dusk to night: half each). The shader mixes the three sets by them (`CloudArt.state_mix`). Dusk's and night's `cloud_tint` / `cloud_under` still multiply over the cloud's own colours: set them to white (or alpha 0) if the state colours should be the whole story.
  - **Sky bench:** two rows in one group. **Cloud:** Settings (the def), Day, Sunset, Night (that state's colours in the inspector; Save saves the def). **Sky:** Day, Sunset, Night (the atmospheres, as before). Each jumps the hour to its state. Opened on a sky body, the Cloud row edits `cumulus_art`.
  - Tests: `state_mix`, the cycle's cloud states at noon / dusk / night / between, a def making a missing state. Only `night.tres`'s new line is committed; your other edits in it are still uncommitted.
- **Your note:** the sky must be anchored to the horizon so parallax doesn't misalign it (water and horizon level; move up and there's dead space under the sky). Cause: the ocean's water is in layer `200`, which parallaxes faster than the play layer, but `horizon_y` was a fixed height in play-layer space, so the sky's bottom edge and the water drifted apart as the camera moved. **`Backdrop.horizon_anchor`** (a NodePath): the horizon rides that node, and `horizon_y` becomes an offset in the node's own space. Each frame the sky ends where the anchor is on screen, layer parallax included. The sun and moons set onto it too. The backdrop now runs after the area has placed its layers (`process_priority` 1001), so the horizon doesn't lag a frame behind. The editor's dashed horizon line follows the anchor. Test: `test_horizon_rides_its_anchor`. **The ocean:** `-1000 sky` has Horizon Anchor `../Layers/200/Water`, Horizon Y 0 (set on disk after you closed it; not committed, since the ocean scene also holds your own uncommitted work). Checked in game: at the waterline the sky ends on the water; 250 px higher the water leaves the bottom and the sky fills the screen, no gap.
- **Your note:** stars and the sun / moons out of sync; the stars should scroll up and down, not stay in screen space. The bodies ride the horizon but the star field was fixed to the screen. Now the stars (and their fade line from the top) shift by how far the horizon is from the screen's bottom edge (`Backdrop.star_shift`, `star_offset.y` in `fx/sky.gdshader`), so stars, moons and water move together. No horizon: fixed to the screen as before. Checked in the ocean at 23:00: moving the camera up 250 px moved the stars down 373 screen px and the Moon about 409 (it was also setting during the move). Shooting stars stay in screen space (they're brief).
- **Your note:** what sets the backdrop's size; no horizontal scroll in the ocean but lots of vertical (too much?). The ocean's backdrop has no picture, only the sky; anchored to the near water in `200` it moved more than the play layer. Now:
  - **A far sea:** `FarSea` in the ocean's `-1000 backdrop` layer (a Water, surface at 826, wide and deep, coarse springs, a small idle wave). The sky's horizon is anchored to it (Horizon Y 826, its surface). The near Water in `200` stays in front and covers it below; with the camera up you see a band of far sea between the near water and the horizon.
  - **`Water.interactive`** (default on): off is scenery only, out of the water group, so swimming, splashes, wakes and waterfall pools ignore it. The far sea has it off.
  - **Stars drift sideways** with the anchor (`Backdrop.star_drift`), the same far-layer rate as up and down. The sun and moons' x still comes from the time of day.
  - Measured in the ocean (the canvas is drawn at 2×, 1080 px high): camera up 246 world px → play layer 492 px, horizon and stars 308 px; camera right 594 px → stars 742 px. Both are 0.625 of the play layer, the `-1000` layer's rate (`Tune.parallax` 6). For a sky that moves less, the far sea and anchor could go in a deeper layer.
  - The ocean scene (far sea, anchor) is changed on disk but not committed, with your other work in it.
- **Your note:** the horizon shows when underwater; a copy of the water with more opacity would hide the big head; a water background drawn over the backdrops, gradient dark → light → darker. **`WaterBackdrop`** (`areas/pieces/water_backdrop.gd`, `fx/water_backdrop.gdshader`): a gradient from a Water's surface, wherever it is on screen, down past the bottom edge, across the screen. It goes in the `-1000 backdrop` layer **after FarSea**, so it covers the far sea's horizon and the sky under the near water, while `-600` and nearer (the big head) still draw in front. Settings: `water` (the near Water), `gradient` (default dark `#1f3d55` → light `#3e7189` at 35% → darker `#0a1524`), `depth` (900 px: how far down the gradient runs, then its last colour). It takes the time of day's light (darker at night) but not the far layer's haze. Checked in game just under the surface: the far horizon line is gone, the head still shows. Test: `tests/test_water_backdrop.gd`.
- **Fixed:** the far sea (non-interactive Water) was still in `Area.waters`, which shots, rain, particles and tears use; non-interactive water now stays out of it too.
- **In the ocean:** `Layers/-1000 backdrop/UnderwaterBackdrop`, right after FarSea, hanging from `Layers/200/Water`, with the default gradient saved in the scene so it's editable. Checked in game just under the surface at 14:00 and 23:00: no far horizon, the head shows through, darker at night. (Earlier I wrote it into the file once by mistake while the ocean was open and put the file straight back; added for real after you closed it.) The ocean scene is still uncommitted with your other work.
- **Your note:** the far sea should be its own type (surface water; the water settings don't fit; long streaks; a sun / moon reflection). **`FarSea`** (`areas/pieces/far_sea.gd`, `fx/far_sea.gdshader`): a band from the horizon (`surface_y`) down `depth`.
  - **Look:** `gradient` (the base colour, horizon at the top to the band's bottom; any number of stops), a horizon ink line (`line_px`, `line_color`; your purple from the old far sea's ink carried over), `haze` (0.4: how much of its layer's haze it takes, so it keeps its colour at -1000).
  - **Streaks:** long thin tapered strokes in `rows` that crowd toward the horizon (perspective) and lengthen nearer; `streak_color`, `streak_amount`, `streak_length`, `streak_thick`, `streak_speed` (slow drift).
  - **Reflection:** a glitter column of denser short streaks under the brightest sun or moon above the horizon, widening toward you (`glitter`, `glitter_width`, `glitter_spread`), drawn over the haze. It reads **`Backdrop.glint()`** each frame (new `SkyBody.glint`): like `brightest` but with no fade as the body sets, so the path is strongest at sunset; its colour warms toward the body's low colour near the horizon. It goes when the body is below the horizon. (I didn't use the `sky_light` global: that fades out over the last 8% of the path, which suits rims but not a sunset glitter, and a new global would have meant editing `project.godot` with the editor open.)
  - **The ocean:** `FarSea` is the new type (same name, so the horizon anchor and UnderwaterBackdrop still work); the old Water copy is gone. Checked in game at 15:00, 17:45 (warm glitter under the setting sun) and 18:25 (sun down, no glitter). Not committed (your work is in the scene too).
  - Tests: `tests/test_far_sea.gd` (rows, glitter width, the glint keeps its strength as the sun sets).
  - **Next / tune:** the glitter is subtle at its defaults (try `glitter_width` 0.06–0.1); the sea doesn't pick up the sky's colours yet (sunset leaves it greyish under the light step); a "sky bleed" like the clouds' would tie it in. Small moon glitter is weak on dark phases by design (`lit_share`).
- **Your note:** the sun and moons fade in and out instead of popping. `SkyBodyDef.fade_hours` (0.75 h): after appearing they ease in over it, and before setting they ease out over it (`SkyBody.fade_at`); their light (rims, silver linings) fades with them. 0 turns it off. **Also:** the Moon's `drift_per_day` is now 0 (in `moon.tres`, uncommitted with your other sky edits): at 0.8 it rose 48 min later each day, so by day 21 it was up from about 13:18 to 21:48, with the sun.
- **Your note:** the sea's reflections fade with their body. `SkyBody.glint` (FarSea's glitter path) × the body's fade, so the path eases in and out over `fade_hours` with the sun or moon; it still keeps full strength down to the horizon otherwise. `test_far_sea`'s no-dimming check turns the fade off; `test_sky` checks the fade.
- **Your note:** bigger, exaggerated sea reflections (`FarSea`, `fx/far_sea.gdshader`). Under the glitter path, the body's mirror image: a bright column as wide as its disc (`column_width` × the disc radius; `SkyBody.glint` now gives `radius`), its edges warped by slow waves (`ripple`, `ripple_speed`; each side on its own, so the shape warps like heat or refraction instead of stacking rectangles), soft ripple lines across it (`ripple_rows`) that only break it near the horizon, fading out at `column_length`; a soft glow around it; a hot near-white core tinted by the body's colour (orange at sunset, cool under the moon). It fades in and out with the body like the glint.
- **Your note:** a solid reflection without ripples. FarSea `ripple_lines` (the soft lines across the column; 0: a solid shape) and `sparkle` (the glitter streaks in the path, apart from `glitter`, the overall strength; 0: only the column). The lines fade out where they'd be thinner than a few px, so they don't flicker. For a solid warped shape: `ripple_lines` 0, `sparkle` 0, `ripple` > 0 and some `ripple_speed` (or `ripple` 0 for straight edges).
- **Your note:** the reflection takes the sun's colour. `SkyBody.disc_color` (the sky shader's disc colour as a twin: the sun warms past halfway and reddens into its low colour at the horizon; moons tint toward theirs) is the glint colour now, and the column is that colour only a touch brighter (it was 70% toward white). Pale yellow by day, orange at sunset.
- **Your note:** the reflection's width follows the body down. While high it is `column_width` × the disc's width; from 60% of the way down it widens to exactly the disc's width at the horizon (the sun's slight squash included). A moon mirrors only its lit part: `SkyBody.reflect_span` gives the lit part's middle and half width across the disc (a half moon: half as wide, under its lit half; new: nothing), and `glint` passes it with `t` to the sea.
- **Your note:** no reflection for a mostly dark moon. `SkyBody.REFLECT_MIN_LIT` 0.25: below 25% lit a body has no reflection on the sea, easing in from 25% to 33% (`reflect_k`; phases change over days, so it doesn't pop).
- **Your note:** new environment debug keys (debug builds; `ui/debug_hud.gd`, listed on the pause screen). **1 / 2** the clock slower / faster: `WorldTime.speed` steps through 0×, 0.5×, 1×, 2× … 64× (at 64× a 2-minute day takes about 2 s); the clock runs through every hour, so the sun and moons travel, fade and set as normal (the old [ ] hour jumps are gone). **3 / 4** the rain by hand (was - =). **5 / 6** the wind by hand (`WorldWeather.debug_wind`; before, the hand-set rain also set the wind). **0** puts rain and wind back to the weather; 9 / 8 / 7 as before. The F1 readout shows the day, the pace and the wind. (Your message said "4 5 wind"; 4 is rain, so wind is 5 / 6.)
- **Your note:** rain and wind in every overworld area. An outdoor area (`Area.shows_weather`: not a room, `rain_exposure` > 0, not Dry) with no Rain node adds one while playing (`_ensure_rain`), so the ocean, wave and town now rain with the weather and the 3 / 4 keys; rail, jungle, skyway and the moon already had theirs. The hand-set wind (5 / 6) uses at least the storm's wind boost (`Area.HAND_WIND`), so it blows even in clear weather, where the weather adds none. Checked by render: ocean, wave and town at rain 0.8, wind 0.8.
- **Your note:** upper_atmosphere has no weather: its Weather > `weather_override` is Dry (no rain, no storm wind, no Rain node).

## Planet core PC1: the looping area, the door and the landmarks (2026-11-28). `plans/planet-core.md`.
- **`areas/planet_core.tscn`** (id `planet-core`, hyphenated like the other ids; the plan said `planet_core`): 8640 × 3240 at view 810, peaceful, fixed time, dry, no debris, a deep warm-dark atmosphere (background `#210a0d`-ish at 70). The decor layers are left empty on purpose: CoreField draws at its own depths.
- **Looping (`Area.loop`):** the player wraps (`Area.wrap_player`, fposmod) and the area emits `looped(step)`; the camera shifts by the same step in the same frame (and isn't clamped in a loop), and shots, effects (particles, shapes, ribbons, playing effects), pickups, rig chains and afterimage ghosts shift with it (`loop_shift`, group `Area.LOOP_SHIFT`). So everything stays in the camera's frame and nothing jumps. `Solids.wrap` wraps points before the wall tests, so a shot or the player hits a shape from any copy (shapes near an edge must be added again shifted by the size; PC3 does that for the crossings). Pieces in the `loops` group and the children of layers off 0 show at their copy nearest the camera (`Area.nearest_copy`). The editor draws a looping area's bounds dashed, with "(loops)". The backdrop picture stays centred in a loop (its scroll would jump at the seam).
- Checked by a scripted run (player flown right across x and down across y): the player's screen position never moved more than a few px a frame through either seam.
- **The door:** skyway's `CoreTear` (a 900 × 900 warp tear, about 3× the usual, halo on) at x 2470, y 350, the far right end past the town door, with `Exit_planet_core` in its middle and `Entrance_from_planet_core` to its left. In the core, a 960 tear at (1200, 1620) with `Exit_skyway` ("Leave") and `Entrance_from_skyway`. Both linked in `content/world.tres` (on the World map up-right of skyway). **If the World tab was open, reload it before editing there**, or it may save its old copy over the links.
- **`CoreField`** (`areas/pieces/core_field.gd`): owns `seed` (+ Reroll) and builds at load and on any change in the editor; everything it makes is an internal child (not saved). The editor shows it from the area's first entrance.
- **Landmarks:** the three float rocks, `landmark_count` 22: most between -4500 and -200, 8% in front (150–400), 4 big anchors just behind the play layer (-160 to -60, ×1.4–2.0). Kept `landmark_gap` (700) apart round the loop; anchors and front ones keep `door_clear` (1100) from entrances and exits, so the way in is clear. Slow spin and drift. Collision taken off (decor). Each takes its depth's haze from the area (`track_look_at`).
- **Depth rule:** CoreField scales by a decor layer's rule, **Tune.parallax included** (6), so its things move like the layers. The plan's numbers left that out: with it, -3000 is ×0.45 and -15000 ×0.14, much deeper than the plan thought. Far things show twice across the view once their copies' spacing on screen (scale × size) gets smaller than the view; at view 810 that starts below about -6000 vertically. So landmarks stop at -4500 and the core's depth for the tendrils will be about -6000, not -15000.
- **Try:** skyway → the big tear at the far right → Enter. Fly any direction for a while; the big anchors come round again. Leave through the tear. Reroll on CoreField (the scene's `CoreField` node) to see other layouts.
- Tests: `tests/test_planet_core.gd` (nearest copy, wrap keeps the screen place, solids wrap, same seed same landmarks, gap, projection). Already failing before this, unchanged: test_light (town night), test_terrain_piece (float_rock_001), test_afterimage (warm-up alpha 0.004 ≤ 0.004), test_effect_timeline, test_sfx (game music), test_waves (3).

## Planet core PC2: the tendrils (2026-11-28).
- **`TendrilDef`** (`defs/tendril_def.gd`) + `content/core/tendrils.tres` (defaults in the def): 24 tendrils, radius 55–130 at the play layer tapering to 35% at the root, roots around depth -6000 (±12%), reach 1200–3200 px across, curl 900, half end in knobs (30% of those stay behind the play layer), the rest run out to depth +1600; 1–3 lumps per knob. Rings every 85 px; outline 4 px, rings 1.6 px, body alpha 0.4, back halves of rings at 0.22 (0 hides them); a warm palette (magenta, red, orange, gold) drifting 0.6 palettes a minute.
- **`CoreTendrils`** (`areas/pieces/core_tendrils.gd`): the static maths. Five control points per tendril (x, y, depth), Catmull-Rom through them, rings at even spacing along the curve (depth counted in world px the way the projection sees it, `depth_world()`: parallax × 2.7 / 50). A ring as seen: long axis the radius, short axis the radius × how much the tube points along depth, turned across its heading on screen: a circle head on, a line sideways. The near half of each ring is drawn solid, the far half faint.
- **Drawing (in `CoreField`):** per frame every ring is projected like a decor layer (scale about the camera); the body is the hull of the rings (two sides offset by each ring's projected radius), filled at body alpha, outlined in black; knobs get a disc cap with an outline round its outer half. **Depth fade:** the area's haze colour and strength, but reached at the root depth (-6000) instead of -1000 (the layers' full-fade depth; the tendrils run far deeper, and with -1000 everything past it looked the same). The outline fades toward the body's faded colour with depth (85% at the root), so far ones are almost outline-free. In front, the area's foreground fade as for layers. Tubes that come past the camera fade out between 1× and their front end's scale (about 2.8× at view 810), so they dissolve instead of ending in a hard edge.
- **Order:** each tendril is cut into segments, and segments go into 250-deep depth bands. One internal Node2D per band, its z from the depth (`CoreField.z_for`: behind the play layer -61 − depth/4, in front 61 + depth/4), so everything sorts back to front with the landmarks and the player (z 0; the play layer is z -60). Inside a band, segments sort by depth. DepthLayers are ordered by plain z (-200 … 201), which doesn't line up with this mapping; that's fine here because the core's decor layers are empty. If something is put on them later, it'll draw where its layer's z says, not by depth.
- **The copy round the loop** is picked by where a tendril is nearest the play layer, not by its root (the plan said root): picking by the root made the big front part pop across the screen when the copy changed. A lump uses its tendril's.
- **Cost:** about 2.5 ms a frame for everything CoreField does (debug build, the editor's Godot; `CoreField.place_usec`). Tendrils fully off screen are skipped; rings under 2.5 px aren't drawn, and dense far rings only every other one. Bodies are one triangle array per band, lines one multiline per band.
- **Try:** the core from skyway; fly past tendrils and watch them swing and foreshorten. Look settings in `content/core/tendrils.tres` (body alpha, back rings 0 vs 0.22, ring spacing, palette, drift). Reroll on CoreField for new layouts.
- Tests: ring axes (circle / line / tilted), the play-layer projection, back-to-front order, the curve through its points, same seed same tendrils, even ring spacing, the near fade.

## Planet core PC3: tendrils as obstacles (2026-11-28).
- **Crossings** (`CoreTendrils.crossings_of`): where a tendril's rings go from behind the play layer to in front (or back), the point between them and the ellipse the tube cuts there: the tube's radius across, radius ÷ how much it points along depth along its heading (a tube straight through cuts a circle, a slanted one a longer oval). 14 points (`crossing_points`). Lumps cross too.
- **Solid, through the existing solids path:** `Solids` has **moving shapes** now (`live`, `set_live`): not in the baked grid, tested exactly by `has_point_fast`, `has_point` and `push_out` (so shots end on them with the usual wall sparks, and the player is pushed out of them each frame). CoreField hands them over, plus a StaticBody2D with one CollisionPolygon2D each, so `move_and_slide` bumps the player off them like any wall. Shapes near an edge go in again shifted round the loop. They're "moving" from the start so PC4's swaying and swelling only has to hand over new shapes.
- **Spacing and stretch, in the generator:** each tendril (with its lumps) is tried up to 8 times until its crossings keep `crossing_gap` (280 px) edge to edge from all the others round the loop (each counted as a circle as big as its long half: on the safe side) and none is longer than `max_crossing_stretch` (3) × its width; after that it's made a knob that stays behind (no crossings). Any cut is also capped to `max_crossing_length` (700). Checked for seeds 1–8 in a test. **The retries use up random numbers, so the layout for seed 2811 is different from PC2's.**
- **Debug:** F10 (debug builds) shows the crossings' collision outlines (green); the editor always shows them, to help pick a seed. Listed on the pause screen.
- Checked in a scripted run: the player flown at a crossing stops at its edge (61 px from the centre of a 57 px tube).
- **Try:** weave through where the tendrils pass the play layer, bump them, shoot them (sparks, no damage). F10 to see the shapes. `content/core/tendrils.tres` > Crossings for the gap and stretch.
- Tests: one crossing at the right point; straight through is a circle; behind gives none; gap and stretch for seeds 1–8; solids hit moving shapes.

## Planet core PC4: slow motion and the pulse (2026-11-28).
- **`PulseDef`** (`defs/pulse_def.gd`) + `content/core/pulse.tres` (defaults in the def), on CoreField's `pulse`.
- **Sway:** each tendril's control points (not the root) wander on two slow waves each (`sway` 110 px at the far end, `sway_period` 16 s); the rings are worked out again from the moved curve each frame. Lumps ride on their tendril's tip, plus a little sway of their own.
- **The pulse:** waves travel out from the core along every tendril (`pulse_speed` 700 px/s, every `pulse_spacing` 1500 px, `sharpness` 8), carrying on into the lumps. Two looks, each with its own strength: **colour** (`color` 0.55: toward `hot`, a pale gold) and **size** (`swell` 0.22 of the radius; rings and outline swell with the body). Set either to 0 to see the other alone. The outline doesn't thicken (one width per depth band); say if you want it.
- **The big pulse:** every `big_every` 24 s (± 35%) a wave rolls out at 1700 px/s, 600 px wide, 2.2× the colour and swell, and the tendrils kick aside along their reach (`big_shift` 320 px at the far end), the kick reaching each part as the wave does and easing back over `big_ease` 4 s. `CoreField.big_pulse` is emitted at its start (PC5's globe follows it).
- **Crossings follow:** worked out again every other frame from the moved, swollen tubes and handed to the solids and the physics body (now convex shapes, an ellipse needing no decomposing). Swelling at a crossing is capped (`max_crossing_swell` 0.12). **A crossing moving into the player pushes it out:** the player already calls `solids.push_out` every frame, and that now covers the moving shapes, so nothing new was needed. Checked in a scripted run: flown at a swaying crossing, the player was never inside it; it slid round the edge.
- **Cost:** off-screen tendrils move every fourth frame only (staggered). Motion is 0.6–1.1 ms a frame (debug build) on top of 2.6 ms for placing and drawing: about 3.5 ms in all. Worth watching; a release build runs GDScript faster, and `plans/performance.md` is the place if it bites.
- **Try:** watch the waves run out along the tendrils; wait for a big pulse (24 s, the first one 16–32 s in) and watch everything kick. Compare `color` 0 / `swell` 0.22 against `color` 0.55 / `swell` 0, and both.
- Tests: the pulse moves outward (and the big wave's front), swell 0 leaves radii alone, sway 0 at the root, the big pulse's timer within its range, the kick out and back.

## Planet core PC5: the globe and low gravity (2026-11-28).
- **`CoreGlobe`** (`areas/pieces/core_globe.gd`, `fx/core_globe.gdshader`): a CanvasLayer (layer -9: in front of the backdrop's sky at -10, behind everything in the area) drawing a flat glowing disc with a soft halo over the screen: a hot gold centre to an orange-red rim, a red halo 1.8 radii out. Radius 0.2 of the screen's height, a touch above centre. It drifts very little as you circle (`parallax` 0.02 of the screen), by a sine of the camera's place in the area, so it's the same on both sides of the seam. A CanvasLayer isn't lit or hazed by the area (and it's in the glow group). On `CoreField.big_pulse` it flares (brighter face and halo) and swells 10%, fading over `pulse_fade` 1.2 s.
- **The changing effect:** still open. The slot is `look` (exported, passed to the shader as a uniform the shader doesn't use yet).
- **Gravity (`Area.gravity`, default (0, 900)):** there was no one down pull before: effect layers have their own `gravity`, shots `ProjectileDef.gravity`, hanging chains `Rig.GRAVITY` (900) × the chain's `gravity`. So `Area.gravity` is the pull for something tuned at today's normal 900 (`Area.NORMAL_GRAVITY`, = `Rig.GRAVITY`): a thing with gravity g gets `Area.gravity × g / 900` (`Area.pull`, `Area.pull_at`). At the default that's (0, g), exactly as before. Read from one place, `Area.gravity_at(p)` (constant for now), so later strength and direction changes only touch that. Used by effects (sparks, debris chips, everything with a layer gravity), shots (lobbed and bombs), the relic that aims lobs (it aims with the area's pull), and hanging chains. **Not the player** (its flight has no pull in it at all). Pickups don't fall anywhere, so nothing changed there. The plumbing went in with the PC1 commit; PC5 sets the core's.
- **The core:** gravity (0, 180), 20% of normal.
- `content/core/` is a Workshop Library section now ("Planet core"; the plain workspace).
- **Try:** watch the globe flare on a big pulse (every ~24 s). Fire lobbed shots and blasts: sparks and chips drift down slowly. Then tune with me: tendril count, radius, colour drift, pulse speeds, globe size, gravity.
- Tests: default gravity pulls as before (effects step exactly as they did), scaling scales the fall (and sideways), no area → straight down, the player doesn't read gravity, the globe's flare and seam-free drift.
- **Open (from the plan):** roots that stay put vs aim at the globe (as built: they stay put and fade into the haze), the globe's effect, gravity changes, heat, enemies / solid landmarks, objects from other areas, sound.

## Planet core: look pass 1 (globe and tendrils)

- **Globe:** much bigger and brighter. Its diameter is 60% of the screen width (`CoreGlobe.width`), it sits in the middle, and the new `brightness` is 1.6.
- **Tendrils:**
  - The rings are plain 2D circles (`TendrilDef.circles`, on). Crossings are circles too.
  - The deep part of every tendril is drawn toward the globe on screen (`pull`, `pull_power`; roots spread over `root_area` of the globe). They all reach out of the core whichever way you fly, and the play-layer crossings stay where they are.
  - The root end melts into the glow (`root_fade`).
  - The reach is shorter (400–1600).
- **Fading in:** a tendril fades in and out by how far its play-layer end is round the loop from the camera (`loop_fade`), so new ones fade in as you fly.
- **Try:** fly around and look for any tendril popping in or out. Tune `pull`, `root_area`, `loop_fade` and the globe's `width` and `brightness` in the inspector.
- **Next:** refining the tendril shape.

## Planet core PC6–PC7: strung roots, Chris's shapes, the plane, contour lines

These two landed together: the new paths can't be seen without the new drawing.

- **PC6 strung paths:**
  - Each tendril keeps a world crossing (kept `crossing_gap` apart round the loop). Its root is a local kinked shape (`CoreTendrils.grow_local`, the prototype's numbers), turned and scaled each frame from a point on the globe (A) to the crossing on screen (C).
  - Depth runs `root_depth × (1 − u)^1.6`.
  - Past the plane, the front walks on in the world from C along the root's end heading, with a little wander (`front_straighten` 0.08 stops it curling into loops), and is projected like a decor layer.
  - Behind-only tendrils (`behind_share`) end at a point behind the plane, in a closed summit.
  - `pull`, `circles`, the Catmull-Rom curve, rings and ellipses are gone.
- **PC7 shapes:**
  - `TendrilShapesDef` (`content/core/shapes.tres`) is baked from `img/svg/` by its Rebake button (`tools/core_shapes.gd`: SVG path reader, 64-ray profile, long axis to 0, blur).
  - Shape keys every `key_len` (behind the plane counted at `nominal_reach`, past it in world px), mirrored and flipped at random, twisted ±0.35, blended in the aligned frame. Calm blends into varied across the plane.
- **Drawing (the bench question):**
  - I went with neither A nor B as written. **The field is worked out per pixel in the shader** (`fx/core_tendril.gdshader`): every ring's dome, plus the dome swept along each segment, take the max. It's exact (no MAX blend needed), so lines of farther tendrils show through nearer see-through ones.
  - Tendrils are drawn as chunks (quads of 6 segments). Each chunk only draws the pixels whose highest dome is its own, so every pixel is drawn once. Ring data goes in a float texture each frame; cross-sections go in another, once.
  - B (a CPU grid in GDScript) would have cost tens of ms a frame, so I didn't build it.
  - Lines use the field's slope, so they're a steady width in screen px and blend into a tone where they crowd (the rim bunching the plan mentions).
- **Cost:**
  - Planet core at 1280×720, debug build: placing ~4.5 ms (about 1,200 rings, 220 chunks), crossings ~0.6 ms every other frame. Slightly over the ~4 ms budget.
  - The bench (8 tendrils): ~1.5 ms.
  - Not measured on its own: GPU cost. The game held ~55 fps while also taking screenshots.
- **Bench:** `tools/tendril_bench/tendril_bench.tscn` (Run Current Scene). A small looping core, 8 tendrils, starting in the black-and-white look.
- **Debug key F10** (debug builds) steps through: crossings' collision outlines → black-and-white look → paths as dots on white (red behind, black past, root and crossing ringed) → off.
- **Try:** fly round the core and the bench. Check that the roots fan out of the globe with uneven kinks and never loop or swing, the gray see-through roots behind the plane, and the bold varied shapes past it.
- **Review:**
  - Keep `behind_share` (0.3)?
  - The front is 3–5 × `key_len` 260 world px: longer than the previews' fronts.
  - The swell and pinch shows as lumps where a tube comes at you.

## Planet core PC8: the front end and its warp tear

- **The tear:** the tube's tip opens into a small warp tear (summit style). It's a teardrop on the summit that grows over the end of the last step (`tear_length` 0.35 of `key_len`) to `tear_size` 0.75 of the radius at the tip.
  - Inside is the starry other side. A black rim and a band of halftone dots (world grid, 45°) crawl slowly along its edge.
  - The contour lines fade out as they meet it, so it reads as a hole in the summit, not a patch on top.
- **Cut style:** `tear_style` 1 (the tube sliced open across, sides keep their outline) is kept as an option. Summit read better on the bench.
- Ring data no longer carries a separate line fade (`lines` is always 1; the meet fade does the job).
- **Try:** the bench (`tools/tendril_bench/tendril_bench.tscn`): fly to a crossing and follow the front out; check colour and F10 black-and-white.
- **Review:**
  - Most fronts still run off-screen before the tear, because they head out from the globe and 3–5 steps is long. Shorter `front_keys` (2–3) would show more tears.
  - Tear size and dot size.

## Planet core PC9: crossings, sway and pulse reconnected

- **Crossings:** each solid is the tendril's cross-section at its crossing ring: its blended profile at the ring's size, turned with the tube's heading there. It's split into convex pieces when a varied shape is concave. A pulse can swell it by no more than `max_crossing_swell`; the cap loosens over ~400 depth px either side of the plane.
- **Sway:** a root sways most at its middle; the globe end and the crossing stay put (weight sin(πu), scaled by depth). The front sways from the crossing out.
- **Pulse:**
  - Waves roll out along each tendril (`s`), swelling it and heating its colour.
  - The colour heats the fill and lines past the plane, and only the lines behind it (the shader's existing mix).
  - The big pulse kicks a root sideways (each tendril its own side) as the wave reaches each ring, then eases back. The front swings half as far at its tip.
- **Loop fade:** kept.
- **Clean:** nothing of PC2's rings, `circles`, `pull` or the old control points is left; `content/core/tendrils.tres` only carries the shapes.
- **Cost:**
  - Planet core: placing ~5–6 ms (was ~4.5; the pulse maths is inlined), crossings ~0.7–0.9 ms every other frame (they're rebuilt as the pulse swells them).
  - Over the ~4 ms budget. If it's a problem in play: fewer rings (`ring_spacing` 1.3), or the crossings every fourth frame.
- **Try:** fly round the core and wait for a big pulse (every ~24 s; the globe flares). The roots should swing aside and settle. Crossings should stay solid and turn with their tube (F10 once shows their outlines).
- **Review (PC6–PC9):**
  - Front length (fronts mostly run off-screen before the tear).
  - `behind_share` 0.3.
  - Sway and kick strength (`content/core/pulse.tres`).
  - Colour pulse vs swell.

## Planet core PC6 (ink string): the ink tendril in a bench

The plan was rewritten (the ink string replaces the strung paths and contour lines; parked: the SVG shapes). This is its PC6, built next to the old tendrils, which keep running in the core until PC7/PC9.

- **`InkTendrilDef`** (`defs/ink_tendril_def.gd`, `content/core/ink_tendril.tres`): every number from `step18.py`, grouped Path, Bursts, Spacing, Size, Deform, Look.
- **`InkTendril`** (`areas/pieces/ink_tendril.gd`): the maths, all static and tested:
  - `sprawl`: calm drift, bursts (curl, zigzag, hook), soft walls only when given a frame, smoothing.
  - `place`: positions and spacing.
  - `radius_at`, `deform_at`, `outline`: size, wobble, harmonics 2–6.
  - `make` and `mesh_of`.
  - It shows in the editor and has `seed` and Reroll.
- **Drawing:** one `ArrayMesh` per tendril. Each shape is an outline fan grown by half the line width, then a fill fan shrunk by half, in path order. Before the plane the colours are tinted halfway to the background (no veil). The last shape is the purple placeholder with a 5 px outline. Every vertex carries its shape's u in UV.x.
- **Bench:** `tools/ink_tendril_bench/ink_tendril_bench.tscn`. Four 1440 × 810 frames at half size, like the sheet, each clipped to its page. Seeds are 4, 7, 12, 21 to start, with a Reroll button. Edit `ink_tendril.tres` and the tendrils redraw. In play: R rerolls, W switches outlines, P prints the cost.
- **Cost:** about 300 shapes and 15k vertices a tendril, built in about 10 ms (GDScript, debug). Fine once at load; too slow to rebuild every frame.
- **Plan review (for PC7–PC9):**
  - PC7's `screen(u) = shape(u) + Δ × p(u)`, PC9's sway and the pulse swell change every shape every frame. Rebuilding the meshes each frame would cost ~10 ms a tendril. So these should go in a vertex shader, with Δ, time and the pulse as uniforms, `u` already in UV.x, and each vertex's offset from its shape's centre stored as well (for the swell). The meshes then stay built once.
  - PC7's split into behind and in front becomes two meshes per tendril, cut at the plane.
  - Lines aren't antialiased (Compatibility, no MSAA). At 1.2 px the white rings are a little stair-stepped up close; 2D MSAA could fix that if it bothers you.
  - The RNG differs from Python's, so seed 4 here isn't seed 4 there. The behaviour matches, not the exact paths.
- **Try:** run the bench and reroll a few times; compare with `Claude outputs/core_tendrils_ink/step18_sheet_whitelines.png`.

## Planet core PC7 (ink string): into the core

- **Motion, by real parallax:** each tendril is an `InkTendril` shape made once, starting on the globe and sprawling out a random way (no walls), its plane point (u 0.5) pinned to an anchor in the world.
  - `fx/ink_tendril.gdshader` moves every vertex by `delta × parallax(u)`: 0 at the origin, 1 at the plane, `front_parallax` 1.15 at the end. `delta` is how far the camera is from the tendril's reference view (`CoreInk.delta`).
  - The meshes are never rebuilt. Each vertex carries its shape's middle, u and tear in `CUSTOM0`, so PC9's sway and swell can also run in the shader.
  - Placing costs ~0.2 ms a frame (the old tendrils took ~5 ms).
- **Making them** (`areas/pieces/core_ink.gd`, `CoreInk.make`):
  - Origins sit within `root_area` of the globe's radius; the start fades in over `root_fade`.
  - Anchors are kept `crossing_gap` apart (edge to edge, round the loop) and `door_clear` from the doors. A tendril that won't fit after 10 tries is left out (24 asked, 24 placed with seed 2811).
- **Behind and in front:** two drawers per tendril, cut at the plane. The back one sits under the play layer, the front one over the player. Farther anchors draw under nearer ones.
- **Loop seam:** `loop_fade` (0.28–0.46 of the size) fades a tendril out before its anchor's copy flips at 0.5.
- **Obstacles:** the convex outline of the shapes in `solid_band` (u 0.48–0.52) round the anchor, handed to the solids and the physics body once at build (it's pinned to the world there).
- **Settings:** `content/core/tendrils.tres` is now an `InkTendrilDef` (the core's: `max_length` 1700 so anchors land ~500–1000 px out, faded toward the sky colour). `CoreField.tendrils` takes it, so `planet_core.tscn` didn't change.
- **Removed now** (it couldn't run any more): CoreField's old contour drawing, the old `tools/tendril_bench/`, and the old tendril tests. The rest of the old files go in PC9.
- **Debug (F10):** crossing outlines → white page → dots (each shown tendril's shapes, red before the plane, black past it, anchor ringed in blue) → off.
- **Try:** fly round the loop. The tendrils should swing round the globe like spokes, their black fronts staying put in the world, with no jump at the seam and solid where they cross the play layer.
- **Review:**
  - 24 tendrils is busy.
  - The faded halves go dark (toward the sky colour) over the bright globe. Lighter (`background`) would read more like the ink-on-paper target.
  - Front length.

## Planet core PC8 (ink string): the tear at the end

- **The last shape is an animated warp tear,** drawn by `fx/ink_tendril.gdshader` on the shape's own outline. The tendril's black ink breaks into halftone dots toward the middle (holes onto the other side, on the world grid), then a black rim, then the window: posterized drifting fog and stars, fixed to the screen so it reads as a hole. The edges crawl.
- **The `tear_before` (2) shapes before it** get weaker tears (smaller window, fewer dots), so the tube dissolves into it.
- Settings: Tear group in the def (`tear_window`, `tear_band`, `tear_dot`, `tear_crawl`, fog colours).
- **One material per tendril** (it already has one for its `delta`). The tear's strength rides in the vertex data (`CUSTOM0.w`, fill only).
- The standalone `InkTendril` uses the same shader at rest, so the bench shows the tears. The purple placeholder (`cap`) is gone.
- The tear end isn't solid (solids only come from the plane band).
- **Try:** the bench, then the core: fly to a front and watch its tear.
- **Review:** I took the tear's look from the Tear piece, simplified: no metablob wobble, the shape is the tendril's own outline. Window size and dots: `tear_window` 0.66, `tear_band` 0.3.

## Planet core PC9 (ink string): sway, pulse and clean-up

- **All in the shader** (`fx/ink_tendril.gdshader`, `content/core/pulse.tres`'s numbers). The meshes are still built once, and placing still costs ~0.2 ms.
  - **Sway:** slow offsets (`PulseDef.sway_at`), weighted by `CoreInk.sway_weight`: none at the origin, more toward the end, none within `sway_hold` of the plane (so the solid stays true).
  - **Pulse:** waves along s = u × the tendril's length swell each shape about its own middle. The swell is capped at `max_crossing_swell` round the plane, loosening over `swell_ease`. The waves also heat the colour toward `hot` (`heat_front` 0.4 past the plane, `heat_behind` 0.3).
  - **Big pulse:** a stronger wave plus a sideways kick (across each tendril, each its own side) that swings out and eases back. CoreField's clock drives it (`time`, `big_since`), and it stays still in the editor.
- **Clean-up (deleted):** `CoreTendrils`, `TendrilDef`, `TendrilShapesDef`, `CoreShapes`, `fx/core_tendril.gdshader` and `content/core/shapes.tres`. Chris's SVGs stay in `img/svg/`; the baking code is in commit 8b5b8e7 if they come back.
- `PulseDef` docs follow the new weights.
- **Try:** wait for a big pulse (~24 s). The pale wave runs out from the core, and the tendrils kick aside and settle. Crossings stay put.
- **Review (PC6–PC9):**
  - Sway 110 / kick 320 px, and colour pulse vs swell.
  - The heat turns the black ink pale yellow; is that the colour pulse you want?
  - Count (24).
  - The fade colour behind the plane.
  - The tear's size.

## Planet core: tendrils fade as they stretch (after PC9)

- A tendril now fades by how stretched it is, not by how far its anchor is round the loop. `max_stretch` (600–1300 world px of `delta`) replaces `loop_fade`: a tendril is never shown pulled far out of its shape, and it's gone long before the seam.
- Shorter tendrils: `max_length` 1200 (was 1700), so each sits nearer the globe.
- More of them: `count` 60 (57 fit with seed 2811), so about 7–11 show at once.
- **Try:** fly round. If they still read as stretched, lower `max_stretch` (with more `count` to keep the screen full); if the screen is too empty, raise it.

## Planet core: stripped down for testing the tendrils

- Undid "start at the plane" (reverted; it looked off).
- **Off for testing** (settings, easy to turn back on):
  - No landmarks: `landmark_count` 0 and `anchors` 0 on CoreField in `planet_core.tscn`.
  - No warp tear at the ends: new `show_tear` in the def, off in `content/core/tendrils.tres`; the ends are plain shapes.
  - No colour pulse: `color` 0 in `content/core/pulse.tres`. The swell, sway and big pulse's kick stay.

## Planet core: tendrils from their own spawn points (try)

- Each tendril starts at its own **spawn point** on the map instead of the globe's middle (`root_area` is gone).
- The spawn point is far back: it shows at `origin_parallax` (0.25) of the way with the world (`CoreInk.origin_at`), so tendril starts drift slowly across the screen like a far layer.
- The anchor is the spawn point + the plane point (pinned to the world as before), and the tendril shows as made with the camera on its spawn point.
- The stretch fade and solids are unchanged.
- In the 8000 × 8000 world, 60 tendrils (all fit with seed 2811) give ~7 on screen. Raise `count` for more.
- F10 dots: each start is ringed in red, each anchor in blue.

## Planet core: tendrils fade as one

- Fading (the stretch fade, and the start fading in) no longer makes each shape see-through, which showed every overlap.
- Instead the shader drops whole pixels on one screen-fixed halftone grid (45°, `fade_dot` 4 px), the same for every shape. The tendril fades as one, in the game's print look.

## Planet core: no stretch fade (`stretch_fade` off)

- Tendrils no longer fade in and out as they stretch. Each one shows in full until just before its spawn point's copy flips at the loop's seam, then it's gone.
- The start still fades in through the halftone (`root_fade`).
- Many more show at once (~42–47 drawn), and the back halves stretch long across the screen. Turn `stretch_fade` on for the old fade, or lower `count`.

## Planet core: warp tears on the ends, ink seeping at the play layer

- Each tendril's end now carries Down's warp tear (a `Tear` piece: warp.tres, open 0.75 over 1.35 s, no parallax). It follows the end as the tendril sways and kicks (`CoreInk.end_at`, the shader's maths). Its rect is `tear_size` (4.2) × the end shape's radius. `tear_piece` turns them off.
- Each tendril's solid now seeps ink: an `AmbientEffect` on its anchor that emits black drops off the solid's outline (`content/core/ink_seep.tres`, `seep` / `seep_cap` on the def).
- Each tear and seep draws over its own tendril, with nearer tendrils on top. Both are hidden and paused while their tendril is hidden.
- Try: fly past a few ends (T opens and closes every tear in debug builds), and watch the solids for the drops.

## Planet core: no big-pulse kick; end tears without their halo

- The big pulse no longer kicks the tendrils sideways (`big_shift` 0 in `content/core/pulse.tres`). Its swell still runs.
- The end tears' halo is off (`tear_halo`, off). The halo bends the screen behind it, but every tear read the screen as it was when the first tear drew. So tears cut away any tendril drawn after that, leaving white holes in the black. A screen copy under each tear didn't fix it in the Compatibility renderer. The tears now draw cleanly over the ink.

## Planet core: no one-frame tendril flashes

- On the frame a tendril came into range, it drew with the shader's old `delta` (from when it was last shown, or none yet). So it flashed unstretched near the screen before snapping into place.
- A tendril (with its tear and seep) now shows from its second frame in range, after its uniforms are already set. Over a 600-frame flight, the worst frame-to-frame flash dropped from 13,000–30,000 pixels to under 3,000, which is ordinary motion.

## Planet core: bigger end tears; ink seeps at the cutoff

- End tears are twice the size (`tear_size` 8.4 × the end shape's radius).
- The ink seep moved from the play-layer solid to where each tendril starts showing (the shape at `root_fade`, the cutoff). It's a circle of that shape's radius, far back and moving with the tendril (`CoreInk.cut_index`, `shape_at`), and it draws with the tendril's back half.

## Planet core: no pulse swell, no end tears

- The pulse no longer scales the shapes (`swell` 0 in `content/core/pulse.tres`, which also stops the big pulse's swell). Nothing on the tendrils pulses now; the colour pulse was already off.
- The end tears are off (`tear_piece` now defaults to off). The code stays, so turning it back on brings them back.

## Planet core: the globe doesn't pulse

- The globe no longer flares and swells on the big pulse. The new `pulse_flare` on CoreGlobe is off by default.

## PC6b: step 19 drawing tweaks

- **Scales down:** the bench's def (`content/core/ink_tendril.tres`) now goes from radius 80 at the start to 12 at the end, with `grow` 0.
- **Calmer end:** a new `deform_amount` (Deform group; default 1.0, 0.35 in the bench's def) multiplies the harmonics.
- **Pink metablob at the player layer:**
  - Built from one ball of 1.5 r on the plane shape and 5 of 0.6–1.0 r round it, seeded from the tendril's seed (`InkTendril.blob_balls`).
  - Contoured once per build with marching squares (`blob_contour`) and drawn into the mesh at the plane, after the faded shapes and before the full-strength ones.
  - Fill `blob_color` (#FF5CB8), outlined `blob_line` (4 px) in the line colour; `blob` / `blob_size` in the Look group.
- In the core it's on too (`blob` defaults on). It sits at the play layer (u = plane, parallax 1), drawn but not solid: the solid is still the `solid_band` hull. Core tendrils keep their own radii in `tendrils.tres`, so the blobs there are bigger.
- Try: the bench (Reroll, black/white outlines), then fly the core.
- Next: review, then decide whether the core's blob should be the solid.

## Planet core: tendrils taper past the player layer

- New `taper` / `taper_to` on InkTendrilDef. With `taper` on, the radius past the plane eases from what it is there down to `taper_to` (1.5) at the end, leaving out `grow`. The start-to-plane sizes are unchanged.
- The core's `tendrils.tres` turns it on, so the ends nearest the screen come to almost nothing. The bench is unchanged.

## Planet core: no size wobble

- The core's tendrils have `wobble` 0, so they scale smoothly from start to finish (no random swells or pinches).

## Tendrils: radius at the player layer

- New `radius_plane` in the Size group: the radius at the plane (the player layer). The radius now runs straight from `radius_start` to `radius_plane`, then to `radius_end`, plus `grow` × deform. Its default (53) is the old midpoint, so a def that doesn't set it looks the same.
- `taper` / `taper_to` are gone, since `radius_plane` covers them. The core has `radius_plane` 75.75 (what it was at the plane), `radius_end` 1.5 and `grow` 0. The bench has `radius_plane` 46.
- The core's layout is unchanged (same anchors).

## Planet core: a pink veil at the player layer

- CoreField draws a flat, screen-fixed light pink veil (`veil`, Color(1, 0.82, 0.9, 0.35); alpha 0 turns it off) at the player layer. It sits over everything behind (the globe, the tendrils' back halves and their seeping ink) and under the play layer and the tendrils' fronts.

## Tendrils: the metablob is animated

- The blob is now drawn by its own shader (`fx/ink_blob.gdshader`) on a quad at the plane shape, instead of being contoured into the mesh.
  - Its five outer balls drift round the middle one, each on its own phase: angle and distance swing by `blob_motion` (0.25) and size a little, at `blob_speed` (1.2 rad/s). So it slowly changes shape.
  - The edge and outline are worked out per pixel (field capped flat inside, so no marks at the balls' middles).
- `InkTendril.blob_spec` holds the seeded balls as (angle, distance, radius, phase). `blob_contour` stays for tests.
- Bench: the tendril draws its back mesh, then the blob, then its front mesh. Core: each tendril has a blob drawer on its anchor, just under its front.

## Tendrils: a broken-up last stretch, ink off the end

- New End group on InkTendrilDef. From `scatter_from` (0.8) on, more and more toward the end:
  - shapes go missing (up to `scatter_skip` 0.35 at the end);
  - shapes slide along the path (± `scatter_gap` 0.5 of the spacing, so the gaps vary);
  - shapes squash (up to `scatter_squash` 0.35) and turn any way.
- The last shape stays. The scatter has its own random numbers, so the rest of each tendril (and the core's layout) is unchanged. Set `scatter_from` to 1 for none.
- In the core, the last shape gives off ink (`end_ink`, `content/core/ink_end.tres`): 4 drops a second instead of the seep's 24. They're bigger (5–10), slower (8–30 px/s) and last longer (2.5–4 s), and follow the end as it sways.

## Planet core: a second veil at the cutoff

- The cutoff is where a tendril's start fade ends (`root_fade`) and its ink seeps out. CoreField now draws a second veil there (`cut_veil`, the same light pink at 0.35; alpha 0 turns it off).
- Each back half is split at the cutoff into two drawers: its faded start ("InkRoot") and the rest. Behind the play layer the order, from the back, is: globe, faded starts, cut veil, rest of the back halves with their seeping ink, player-layer veil.

## Tendrils: the fade halftone in world space

- The start fade's halftone dots now sit on a grid fixed in the world (`fade_world`, on; `fade_dot` 4 is now world px). So they move with the world as you fly instead of staying put on the screen. Off brings back the screen grid.
- A grid on each tendril's own shape (before the parallax) was tried first. It broke the dots into flakes, because each stacked shape is shifted by a different amount.

## Planet core: black metablobs at the cutoff

- Each tendril now has a black metablob at its cutoff, with the seeping ink. It's animated like the pink one, from its own seeded balls (`InkTendril.blob_spec(seed, r, "cut")`).
- Its size is `cut_blob_size` (1.0) × the cutoff shape's radius, filled `cut_blob_color` (black), with no outline; `cut_blob` turns it off.
- It draws with the tendril's back half, over the cut veil.

## Planet core: the cut veil screens

- New `cut_veil_mode` on CoreField: Mix (the old see-through colour, which greys black), Add, or Screen (default).
  - Screen works out 1 − (1 − under) × (1 − colour), `cut_veil`'s alpha of the way (`fx/veil.gdshader`, reading the screen). Black turns the veil colour and white stays white, so the faded starts go pink, not grey-pink.
  - With Screen, an alpha near 1 gives the cleanest pink (the scene has 0.35).

## Planet core: tendrils have hp and break

- Each tendril in the core now has `hp` (60) and can be hit anywhere on its solid at the player layer, by every weapon. It's a `TendrilTarget` (`areas/pieces/tendril_target.gd`): an Enemy that doesn't move or hurt, drops nothing and doesn't respawn.
- A hit flashes the tendril's pink metablob `hit_color` (white); the tendril itself doesn't flash.
- Killed, it breaks:
  - every shape, and both blobs, flies straight out from the screen's middle at `break_speed` (700 px/s, × 0.6–1.4 per shape) and fades out over `break_time` (1.4 s);
  - its solid goes, and its seep and end ink stop.
- The numbers are in the tendril def's new Break group.
- Try: shoot a tendril's crossing until it breaks.

## Planet core: tendrils let out darters and swarmers

- Each tendril now lets out waves by the midboss's rules (`TendrilBrain`, sharing `MidbossBrain.release`):
  - within `sight` (950) of its crossing, the first wave comes 2.5 s after you arrive, then one every `every` (6 s);
  - before each, a `tell` (0.9 s) swells its pink blob;
  - waves are a pack of darters (6) or a cloud of swarmers (10), by turns, never more than `most` (18) out.
- Instead of doubling below half health, the waves and the cap grow as it's hurt: × 1 at full hp, up to `max_mult` (2) near dead.
- They go in the area's Enemies node, drop nothing and don't respawn.
- Settings: `content/core/tendril_waves.tres`, set as the tendril def's `waves` (empty: none).
- Try: stand near a tendril's crossing, then hurt it and watch the waves grow.

## Eyeballs EY1: the eye

- New `Eye` node (`game/eye.gd`) drawn from an `EyeDef` (`defs/eye_def.gd`): a white with rim shading and an ink outline, an iris with its pupil, and a highlight on top (`fx/eye_white.gdshader`, `fx/eye_iris.gdshader`, shared bits in `fx/eye.gdshaderinc`).
  - The iris rolls toward you through a damped spring, flattens along the look direction near the edge (`squash`), twitches now and then (`saccade_every`, `saccade_size`) and goes round the side of the white rather than hanging off it.
  - Out of `sight` it drifts slowly back to the middle (or wanders with `idle_wander`).
  - The pupil tightens toward `pupil_focus` as you come close, snaps to `pupil_hit` on `hit()`, opens toward `pupil_tell` while `tell` is up.
  - The highlight stays fixed while the iris slides under it.
  - Placed straight in an area it watches the player itself; a host sets `fed` and feeds `target` / `has_target` / `tell` (for EY3).
  - Eyes take the area's light and haze (`Area.track_look`), so they darken at night and fade in far layers.
- Iris art: `iris_texture` (greyscale PNG, square, centred, transparent outside the iris, no pupil; 256 px, 512 for the boss; in `img/eyes/`). Black → `iris_dark`, white → `iris_light`, or `iris_ramp` for more tones. With no art: placeholder streaks.
- Not done: the pupil opening in dark areas (left out; can come with UG2's light zones later).
- New area **Death Valley** (`areas/death_valley.tscn`, id `death-valley`, on the World map but not linked yet: reach it with F8). It holds three small, two medium, one big and one far (layer -300) eye. Defs in `content/eyes/`: `basic` (r 40), `basic_small` (r 12), `basic_big` (r 130, amber).
- Tests: `tests/test_eye.gd`.
- Try: F8 → Death Valley, fly past the eyes, hang close to one and watch the pupil.
- Next: EY2, patterns on the white.

## Eyeballs EY2–EY5: patterns, watchers, death, the boss eye

Done in one go (Chris asked for a single pass), so one commit for all four.

- **Squash off:** `squash` now defaults to 0, so the iris and pupil stay round.
- **EY2, patterns on the white** (`EyeDef` Pattern group, `fx/eye_white.gdshader`):
  - `pattern_mode`: none, texture, veins, halftone, noise (marbled), stars (a window).
  - `pattern_space`: eye (bends round the ball and shifts with the look by `pattern_follows_look`), world, or screen.
  - Veins are always in eye space.
  - Looks: `content/eyes/bloodshot.tres`, `printed.tres`, `starfield.tres` (world space), `marbled.tres`.
- **EY3, eye creatures and decor:**
  - `EnemyDef.eye`: the enemy gets an `Eye` (no rig, no look), fed its target, tell and hits.
  - **Size:** the enemy's `radius` sets the eye's size. The eye is scaled to it, so the eye def's `radius` only matters for decor.
  - `WatcherBrain` (`behaviours/enemies/watcher.gd`): floats and bobs at home, stares, and after `stare` s winds up and fires one shot from its pupil. Leaving its sight resets the stare. It's harmless to touch. `vanish` is not built.
  - Decor `shy` (EyeDef): stay within `shy_near` for `shy_after` s and it looks away with a pinprick pupil (`content/eyes/shy.tres`).
  - Sounds `eye_look` (when it notices you), `eye_hit`, `eye_pop`: placeholders pitched down from existing wavs.
- **EY4, death** (`game/eye_death.gd`): the enemy hands its eye to an `EyeDeath` under the area. The pupils shut, the irises go, the X pops in (1.4 → 1), a growing shake, then it burns away with an ink burst.
  - All the numbers are in EyeDef's Death group.
  - `x_texture` takes Chris's x.svg. Until then the X is two ink strokes.
  - Changed from the plan: the dissolve is in the eye's own shaders (`fx/eye.gdshaderinc`), not `group_effect.gdshader` on a CanvasGroup. It's the same look and simpler.
  - Enemy die/respawn/once are unchanged; a respawn makes a fresh eye.
- **EY5, the boss eye:**
  - `EyeIris` (`defs/eye_iris.gd`) and `EyeDef.irises`, `thresholds`, `respread`, `pop_gap`, `spread_ring`.
  - Retinas go at even hp steps unless `thresholds` says otherwise, one at a time, `pop_gap` apart. Each swells and bursts into an ink splat, with a hit-stop and shake. The rest spread out with their pupils wide.
  - With no art, each retina is a lumpy placeholder blob (`blob`).
  - `EyeBossBrain` (`behaviours/enemies/eye_boss.gd`): it drifts, and each retina in turn winds up and fires a fan from its pupil. Each one lost speeds it up by × `rage`. The last-retina stare beam is not built.
  - Content: `content/eyes/boss.tres` (4 retinas), `content/enemies/eye_boss.tres` (hp 400, layer -1, relic_chance 1).
- **Death Valley** is now 4400 wide. From the start it has: the EY1 eyes and shy eyes on the floor near x 1100, the four pattern eyes at x 2300–2450, two watchers at x 2900 and the boss at x 3800.
- **Workshop:** an Eyes section in the Library (`content/eyes`).
- **Tests:** `tests/test_eye.gd` (EY2 added) and `tests/test_eye_creatures.gd`.
  - The other suites' failures (water, light, terrain, afterimage, effect timeline, atmosphere, waves) already fail before the eyeballs.
- **Try:**
  - fly right through Death Valley;
  - hover by the shy eyes;
  - sit in a watcher's sight;
  - fight the boss and watch the retinas pop and the X at the end.
- **Art waiting:** iris PNGs, blob retinas, x.svg.

## Eyeballs EY5 rework: melding retinas

- The boss's retinas are now procedural full circles in one field (`fx/eye_retinas.gdshader`, like the warp tear's balls): they meld where they come close, darker in the joins. Each has its own colours and streaks; the pupils are a layer above all of them.
- They orbit the middle (`orbit_speed`) and drift in and out (`breathe`, `breathe_speed`), so they keep melding and parting.
- No art for boss retinas (`EyeIris.texture` is for one-iris eyes only); the lumpy `blob` placeholder is gone.
- Popping: the retina swells in the field (pupil shut) and bursts into an ink splat in its colours (no piece falls off); the rest spread to `spread_ring` (0.48 on the boss) and keep orbiting.
- Up to 8 retinas.

## Eyeballs EY5: boss attacks

- **Rings:** every `every` (2.4 s) all its retinas wind up together (pupils open), then each fires a ring of `ring` (12) shots outward from its pupil, all at once. Fewer retinas, fewer rings. Each volley is turned half a step from the last, so the gaps move. The shot: `content/projectiles/eye_ring.tres`.
- **Summons:** every `summon_every` (7 s) the whole eye winds up, then lets out a ring of darter eyes (6) or swarmer eyes (10) by turns, never more than `most` (18) out. They drop nothing and don't respawn.
  - New enemies: `content/enemies/darter_eye.tres`, `swarmer_eye.tres` (the darter's and swarmer's brains, drawn as eyes: `content/eyes/darter.tres`, `swarmer.tres`).
- Both come faster with each retina lost: × `rage` (0.75) per retina.
- The old one-retina-at-a-time fan attack is gone.
- Try: stand within sight of the boss; dodge the rings, then hurt it and watch both speed up.

## Eyeballs: ring shots, alternating boss attack, cat's-eye pupils

- **Ring shots:** `ProjectileDef.ring` (line width, px) draws a shot as a ring round its `radius` with an ink edge, breathing a little. It still hits as a disc. `content/projectiles/eye_ring_big.tres` (radius 22, ring 6, 2 damage).
- **Boss shots now alternate** every `every` (2.2 s):
  - burst: the next retina in turn winds up and fires a ring of `ring` (12) small shots outward;
  - volley: all retinas wind up together, then each fires one big ring shot at you, `group_gap` (0.16 s) apart. Fewer retinas, fewer shots.
  - Summons and the speed-up per lost retina are unchanged.
- **Cat's-eye pupil:** `EyeDef.pupil_shape` Round or Slit. The slit is a vertical lens `slit_length` tall that opens wider as the pupil grows and closes to a line as it tightens. Works on single eyes and the boss's retinas. Example: `content/eyes/catseye.tres` (not placed in Death Valley yet).

## Boss health bars

- `EnemyDef.boss_bar`: the enemy's health bar is the HUD's big one, fixed near the bottom of the screen (half the screen wide, at most 720 px, 16 px tall, with its name over it), instead of the small one over it.
  - Shown while you're within its brain's `sight`, or within twice that once it's hurt. More than one stack upward.
  - A white trail shows what was just lost and catches up.
  - A boss eye's bar has notches at its retina thresholds.
- On for the midboss and the eye boss.
- The eye boss's def in this commit also carries your hp 1192 from the editor.

## Boss eye: roaming retinas

- `EyeDef.roam` (0–1) and `roam_speed`: each retina wanders its own random path round the whole white (two sines per axis at its own speeds and phases), so they cross over and through each other instead of circling a centre. At 1 they ignore their spots; under 1 they lean back toward them (the orbit and breathe still move the spots).
- The boss has `roam` 0.85. This commit also carries your other `boss.tres` tuning from the editor.
- The boss's pupils meld too: their own field over the retinas (round: r² / d²; slit: a pointed lens), so pupils that come close run together into one black blob and part again.

## Eye whites: marble styles

- `EyeDef.marble_style` for the marble (pattern_mode Noise): Soft (as before), Halftone (dots `marble_dot` px apart, bigger where the swirl is darker; they bend round the ball in eye space), Two-tone (a hard cut at `marble_threshold`: just the white and pattern_color), Lines (even-width contour lines of the swirl: `marble_lines` per step, `marble_line_width` px).
- Looks: `content/eyes/marbled_halftone.tres`, `marbled_two_tone.tres` (purple), `marbled_lines.tres`. Not placed in Death Valley; drop them on any eye.

## Eye whites: topographic pattern

- New `pattern_mode` Topo: contour lines of a smooth, slowly sliding height field (warped and rotated noise, so the rings are round, not boxy), even pixel width all over.
  - `topo_lines` (how many), `topo_width` / `topo_width_max` (px), `topo_drift`.
  - `topo_weight`: Even; Thin to thick (lines get heavier toward the peaks); Random (each line its own weight, swelling and thinning along it).
  - `topo_index`: every Nth line bold, like a map's index contours (0 off).
- Looks (brown on cream, like the reference): `content/eyes/topo.tres` (even), `topo_thin_thick.tres`, `topo_random.tres`. Not placed in Death Valley.
- Topo and marble-lines widths are now in the eye's own px: they zoom with the eye and the camera, so a line keeps its size on the ball at any zoom.
- Boss retinas can take the marble as their fill: EyeDef Boss group `retina_fill` (Streaks / Marble), `retina_marble` (its style), `retina_scale` (one swirl, eye px); threshold, dots and lines from the Pattern group's marble settings. The marble sits in each retina's own space (travels and turns with it), its light the base, its dark the swirl. On in `content/eyes/boss.tres` (soft, scale 260). The marble maths is now one function, `marble_mask` in `fx/eye.gdshaderinc`, shared with the white.

## Particle lab (2026-12-02)

- Added a standalone lab under `tools/particles/` with six editable Fx demos and four transparent textures.
- Try `particle_lab.tscn` with F6. Drag the source, reverse the wind, and compare the ink stream with **Show raw drips**.
- A headless smoke check exercised emission in all six demos, wind reversal, pause, keyboard selection and the raw-drip toggle. Next is a visual playthrough.

## Particle lab comic art (2026-12-02)

- Replaced the four painted particle textures with monochrome ink sprites and halftone shading. Leaves now draw at 4–10 stage pixels wide. Atmospheric dust uses wide, faint bands that drift with the wind.
- Try **Atmospheric dust storm** and **Windblown leaves** in the lab to judge their scale. Next is a visual check against a large area backdrop.

## Particle lab flipbooks (2026-12-02)

- Added four monochrome flipbooks with editable SpriteFrames timings: explosion puff, ink splat, electrical crackle and a ground-level explosion dome.
- Open the lab and press 7, 8, 9 or 0. Click to replay at a new position and use Space to pause on a frame.
- The headless check exercised all ten demos and flipbook playback controls. Next is a visual check of the artwork and timing.

## Metaball ink presets (2026-12-02)

- Added four editable ink presets to the particle lab: a moving slash with lingering flecks, a globby line, slowly rising ink and a splat that sheds drops.
- Pick a preset in the dropdown. Toggle **Show raw particles** to inspect the emitter layers, or pause on the moment a drop separates.
- Next is a visual pass in the Compatibility renderer to tune the merge threshold and ink silhouettes.

## Particle lab atmosphere studies (2026-12-02)

- Added four editable studies on a shared ruin backdrop: counterflow rain, halftone fog, counter-rotating residue ribbons, and a ground pulse that kicks up dust.
- Pick them from the lab dropdown. Compare the fog with **Show raw particles**, drag the ribbon source, and click near the floor to place the ground pulse.
- Next is a visual pass in Compatibility, including the size and opacity of the fog dots at gameplay zoom.

## Orbiting ink

- Added three looping ink lines that shed slow-rising metaball blobs from their moving tips.
- Pick **Orbiting ink** in the lab and drag the center. Use **Show raw particles** to inspect the ribbon and droplet layers before they merge.
- Next is a visual check of how the arcs and residue read at gameplay zoom.

## Particle lab weapon studies

- Added Needle strike, Ink bolt and Pulse shell with separate editable trail and impact resources. The lab plays each impact at the end of a preview projectile's flight.
- Click anywhere on the stage to aim and fire. Pause on the impact to compare the flash, fragments and residue. Next is a visual timing pass at gameplay zoom.

## Darting ink

- Added an Orbiting ink variation that pauses at a point, stretches into a dash, and reforms at the next point. Detached ink continues to rise.
- Pick **Darting ink**, let it cycle, then click to send it to a new point. Next is a visual check of the stretch and timing at gameplay zoom.

## Area travel and checkpoint recovery

- Failed area changes fade back into the current area and restore its pause state. The destination and carried health are applied when Godot accepts the change.
- Checkpoints are written and verified in a sibling temporary file before replacement. Windows retains a previous checkpoint for recovery during replacement.
- Headless checks verified failed travel, normal travel to a named entrance, checkpoint replacement, and recovery from a missing or damaged primary. Next is a normal playthrough across an area boundary and a Windows export check.

## Inspector visibility

- Eye, effect layer, projectile, sky body, Water and Backdrop now hide controls that do not apply to the selected settings. Hidden values stay in saved resources.
- Try the eye pattern, particle type and projectile activation fields first. Water's reflection toggle remains visible, and its Inspector filters cover cel, noise and interaction settings.
- The six targeted suites passed all 113 cases. A headless check inspected the filters and reloaded a hidden saved value. Next is a visual pass through the Inspector.

## Shared boss iris pattern

- Added **Shared Marble** to the boss eye's Retina Fill menu. It samples one pattern in eye space across the combined iris silhouette and uses a shared dark and light palette.
- Try **Boss → Retina Fill → Shared Marble** in `content/eyes/boss.tres`. Change **Retina Scale** and watch the pattern stay continuous as the shapes meet and separate. Next is a visual pass in Death Valley.

## Boss iris and pupil outlines

- Added separate inside outlines for the merged boss iris and pupil shapes. Widths default to zero. Raise either width in **Boss** to show its color control.
- For the Halftone retina style, change **Pattern → Marble Dot** for the dot grid spacing. Try both outlines with Shared Marble and check their silhouettes in Death Valley.

## Pupil outlines for all eyes

- Moved pupil outline width and color into **Pupil**. The controls apply to round and slit pupils and to the boss's merged pupils. Existing saved boss pupil outlines load through the new controls.
- Try a small positive width in a single-eye resource and compare it with the boss. Next is a visual check at gameplay zoom.

## Boss eye ink border

- Enabled an uneven black border all around the boss eye. Small drops peel off and travel radially outward before shrinking away.
- In Death Valley, try **Body → Ink Border** and **Ink Shed Interval** on the boss eye resource. Headless checks verified the boss settings and expanded bounds. Next is a visual pass for lobe size and shedding at gameplay zoom.

## Moon exit HUD fix

- The HUD now tracks boss health trails by instance ID and removes entries when the boss is freed. The old typed loop raised an error before reaching its cleanup check.
- Reproduced the logged error by showing a boss bar on the Moon and travelling to Skyway. The same headless route now finishes and clears the cached bars. Next is an editor playthrough of that route.

## Particle Lab stylized flame

- Added a procedural flame with layered heat colors and rising cutouts, inspired by [Saturn’s Mind’s fire tutorial](https://www.patreon.com/SaturnsMind/posts/tutorial-fire-175439401).
- Pick **Stylized Flame** in Particle Lab. Drag the base, sweep the wind slider, and use Space or R to pause or restart. Next is a visual review at the lab’s normal preview size.

## Particle Lab flame demo match

- Ported the supplied fire demo’s shape, animation, and orange material to the 2D Particle Lab. The flame starts with neutral wind so its default motion follows the demo.

## Particle Lab flame sizes

- Added a flame-only size picker with full, half, quarter, eighth, narrow, and wide settings. The base stays anchored as the dimensions change.

## Particle Lab fire variations

- Added blue fire and two fast orbiting ember trails. The trails use three flat bands with progressively shorter, narrower cores. In **Stylized Flame**, try **Amber orbit** and **Blue orbit** at Half and Quarter size.

## Flame materials in depth layers

- Depth layers preserve explicitly assigned child materials when parent material inheritance is off. The flame shader now draws in foreground and background layers.

## Fixed stars and slow ocean cloud bands

- The sky stars and their fade now use screen coordinates. The moving sea horizon still clips the sky.
- Biome Ocean has two long procedural cloud banks with a flat fill, thin broken black edges, slow drift, and lobes that stretch and separate. Fly along the ocean at night to check the stars, and watch the clouds for a minute to see their shape change.

## Full-width ocean cloud bands

- Each band now has a level base that runs edge to edge. The lobes above it still drift and change shape.
- The sky stars have fixed positions. The small moon moves sideways with the day clock and carries a wide patch of dimmer stars across the field.

## Tentacle demo: live arms

- **`tools/tentacle_demo/tentacle_demo.tscn`** (F6): one screen, 10 live tentacles, after [Smitner Studio's Tentacle Arm showcase](https://github.com/Smitner-Studio/tentacle-arm-showcase) (MIT, license beside the scene). Nothing existing was changed.
- **`TentacleArm`** (`areas/pieces/tentacle_arm.gd`) + **`TentacleDef`** (`defs/tentacle_def.gd`). `InkTendril` is a mesh built once; this solves every joint each frame (FABRIK, a bend limit, momentum, a wave laid on top), so it can reach, coil and be hit. It sizes you up, rears back (a hot pulse runs up it), lunges, loses interest; shot, it curls up; out of hp it shoots into its hole and regrows.
- **Drawing** (`fx/tentacle.gdshader`): one MultiMesh per arm. Looks: ink rings, flat flesh, printed halftone, all black. Any of them can have an uneven width (`vary`, `vary_count`; the arm's `seed` picks its swells). No suckers: if they come, they'll be sprites that ride on the arm without deforming, like the eyes. Optional halftone shadow. Eyes are `Eye` nodes.
- **Hits:** `TentacleTarget`, an `Enemy` whose `parts` follow the joints, so shots, blasts and statuses work.
- **Cost:** about 2 ms a frame for all 10 (solving and filling, measured on a Linux test machine).
- **Try:** T (follow you / mouse / nobody), E and Q (eyes), V (joints), H (panel). The panel edits copies; save numbers in the `.tres` files beside the scene. In the editor, set an arm's Target Node and drag that node.
- **Found, not changed:** `show_hud` off does nothing in areas that use `game/play.tscn` (`ui/hud.gd` expects the Area to be Combat's direct parent).
- **Next:** Chris plays it. Then maybe an enemy or boss made of these, or the Tentacles special drawn with them.

## Vine and wire comparison

- Open `tools/vine_wire_test/vine_wire_test.tscn` and press F6. Drag the green handle to compare the vine's delayed reach and traveling wave with the wire's pinned ends and gravity-driven sag. Press R to reset.
- The headless check exercised dragging, release, reset, and both chains' endpoints. Next, play the comparison and tune the motion by eye.

## Ink, smoke, and lightning comparison

- Open `tools/ink_smoke_lightning/ink_smoke_lightning.tscn` and press F6. The three panels show a pressure-varied ink stroke, a widening smoke column, and a branching arc between two fixed points. Adjust Width variation, use Pause to inspect a frame, or use Strike to generate another arc.
- Headless checks covered the width control, pause and resume, strike timing, and fixed arc endpoints. Next, play the demo and tune the presets by eye.

## Outlined smoke

- Open the ink, smoke, and lightning demo and compare both smoke columns. The new column has a flat blue-gray fill and a black outline that fades with the tip. The Width variation slider and Pause apply to both columns.

## Billowy and steady-width smoke

- The effects demo now shows two more flat-color smoke columns with black outlines and soft tip fades. Compare the large rolling lobes of Billowy smoke with Steady-width smoke, which sways with very little change in thickness. Both use the existing pause and width controls.

## Smoke controls and studies

- The effects demo opens on Smoke studies. Rise speed, Sway, and Fade start adjust Billowy and Steady-width together. Fade start is measured from the base, and 0× rise holds the current shape. Compare against the new Corkscrew, Fanning, and Pulsing presets.
- Use Show ink, smoke, and lightning to return to the original comparison. Headless checks exercised slider scope, pause, rise speed, and both views.

## Ink, vine, and new effect studies

- Open `tools/effect_studies/effect_studies.tscn` with F6. The gallery has three ink treatments, three vine motions, and six new effects. Use Speed, Variation, Pause, and Reset to compare them, and drag the ring in Reach to move the vine's target.
- Headless checks exercised the three tabs, variation extremes, vine dragging, pause, and reset. Next, play the gallery and pick the effects to develop further.

## Energy and material effect studies

- The effect studies gallery now has Energy and Materials tabs with six studies each. Use the existing Speed, Variation, Pause, and Reset controls to compare them.
- Headless checks exercised all five tabs and variation extremes. Next, play the two new tabs and pick effects to develop further.

## Layered line studies

- Open `tools/line_studies/line_studies.tscn` with F6. Nine line-only studies compare organic tangles, webs, and membranes with mechanical weaves and energy networks. Layers, Bend, and Speed apply across the scene.
- Headless checks exercised all nine studies at the layer and bend extremes and checked speed, pause, and reset. Next, try the scene in the editor and pick the line treatments to develop further.

## Salt reaction playground

- Open `tools/salt_reaction_playground/salt_reaction_playground.tscn` and press F6. Compare surface crystals that pop into dust with faster pockets behind translucent salt. The other studies show traveling veins, expanding rings, falling chips, and upward dust.
- Use Salt opacity to reveal the interior, then slow or pause the reaction to inspect a burst. Godot checks covered all six studies and the playback and opacity controls.

## Solid salt particles

- Surface and interior reactions now grow angular salt chips with shaded faces. Bursts scatter fine grains, and Salt spall also throws larger chips.

## Surface bloom close-up

- Turn on Surface close-up to inspect the same bloom at 2.65× with only surface particles. The salt chips now have white faces and light blue edges.

## Individual salt effect sections

- The Salt Reactions playground opens on Surface Bloom. Select any of the six effect buttons to see that study at full size with the shared playback and opacity controls.

## Windborne Vein Chain

- Vein Chain now uses the larger Salt Spall burst. After the initial scatter, the chips and dust lift and drift to the right while the reaction continues along the internal seams.

## White salt particles

- All six studies use flat white chips, dust, and rings. The angular chip silhouettes and windborne bursting motion carry the effect.

## Blue salt art

- All six playground studies use the updated `img/blue-salt.png` sprite. Particle placement is sampled from the new silhouette.

## Salt cliff art

- All six reaction studies now sample surface and interior particle positions from `img/salt-cliff-1.png`.

## Blue salt interior studies

- Active Interior and Vein Chain use `blue-salt.png`. Surface Bloom, Rind Rings, Salt Spall, and Dust Wicking use `salt-cliff-1.png`.

## Salt reaction draw order

- Active Interior draws its particles behind the translucent salt sprite. All five other studies draw their particles over the sprite.

## Area refinements

- The three blue-salt crystals in Salt Flats use an unshaded material. Connected edges emit cool motes that brighten as you approach. Their trigger spans the full edge and reaches 200 units inward, with top and bottom exits taking priority at corners.
- In Particle Land, boost past any of the sample flames to see a stronger, lingering gust, or fly through a smoke plume to cut a rounded gap into the plume. The cut keeps the smoke fill and outline, and the edges slowly reconnect.
- Take the core tear in Skyway or choose Planet core arena from F8. The new arena uses three Line2Ds per tendril behind combat and runs a 65-second spawning phase. The original Planet core is still in F8 for comparison. Next review the visual tuning and wave difficulty in play.

## Planet core 2: Line2D tendrils

- Pick `planet-core-2` in F8 (`areas/planet_core_2.tscn`). It's the planet core with the same seed, layout, motion, solids, tendril targets and waves, ink and blobs, but each tendril is drawn as three Line2Ds: the faded start far back, the back half behind the play layer, and the front half over the player. The lines are plain ink with no outline. Their width comes from the shapes' radii and billows like the smoke column, with waves of swelling and pinching rolling out from the core. Skyway's core tear still goes to the arena.
- The new `drawing` setting on CoreField switches between Shapes and Lines (`areas/pieces/ink_line.gd`, `fx/ink_line.gdshader`). Take 2's tendrils use their own copy of the def (`content/core/ink_tendril_lines.tres`); its Lines group has the billowing settings. The lines are built once; the shader moves them and changes their width, so nothing is rebuilt per frame. Rebuilding each frame cost about 2 ms.
- Moving solids (the tendril crossings) are now bucketed by 256 px cells, so a shot only checks the crossings near it instead of all of them every frame. This applies to both cores.
- Measured in a Linux VM with software rendering: 200 → 134 ms a frame at the same spot. CoreField's CPU time is about the same as before (+0.3 ms). Try a fight in both cores on the Mac to compare. Next: tune the billowing by eye (variation, wave length, speed, lobes) and decide whether the end should keep scattered ink drops, which the line tapers off instead.

## Dungeon runs (DR1–DR3)

- Pick **New dungeon run** at the top of F8, or on the P screen. A dungeon is two fight rooms and a boss. The doors open when a room is clear, and the last few enemies are pointed at from the edge of the screen. You start with Crystals and Charge shards. Plan: now part of `plans/dungeons.md`.
- The boss leaves three random weapons or summons and you keep one. You have three weapon slots and three summon slots, and copies stack in a slot (×2). With full slots, a new kind opens a screen to choose what it replaces, and that whole stack goes. This applies outside dungeons too: the P screen has a count for each weapon.
- Each dungeon has 15% more enemy health and more enemies at once. The mid-boss and a lighter eye boss take turns. Dying starts over at dungeon 1. Quitting brings you back to the start of the dungeon you were in.
- All the numbers are in `content/dungeon/dungeon.tres`. The rooms are plain shapes for now, with no painted art.
- Try: clear two dungeons, stack a summon twice, then swap it away. Next: tune the difficulty by playing, more fight rooms, and a third boss.

## SA1: super attacks from bombs and drills (2026-12-27)

`plans/super-attacks.md`. Built on the three-slot loadout with stacks.

**What changed**

- **R at a full meter fires a super attack** made from the specials you hold (`SuperRecipe`, `SuperAttack`). Bombs make a bombing run, drills a giant drill; hold both and each takes on the other's effect. Two or more copies of the base make it bigger: a second pass, a second drill coming back. The HUD row names it.
- **Copies set how far you can charge:** all your specials' copies added up, to 7 at most, so the start charges to 1. `Tune.charge_extra` loosens that.
- The super's own hits don't fill the meter, the pink star fills the meter instead of firing, and nothing fires in a peaceful room.
- **Surge is still there:** `Tune.super_attacks` off brings it back, and R still does it when you hold no bomb or drill. All the numbers are in Tune → Super.
- A special's cooldown and state now go with the special, not its place in the list, so a swap can't hand them on.

**What to try**

1. P screen: hold Bomb, Ink bomb and Drill launcher. F7 fills the meter, R fires.
2. Then Drill launcher, Drill spears and Bomb. Does it feel like a different attack? Can you tell what each one added?
3. Stack copies with + on the P screen and hold K: is charging to 1 at the start too flat?
4. Watch the frame rate (F1) with a super in a full wave; it hasn't been measured on real hardware.

**Next:** SA2 with the dungeon runs (boss choices, the replace screen), then SA3 takes Surge out.

## Dungeons joined: maps, enemies, chained runs and supers (DG5, 2026-12-27)

The `dungeons` branch and the chained runs with super attacks are now one game. Plan: `plans/dungeons.md`, "How a run works now".

- Runs use the generated layouts, map, new enemies, hazards and eyeball guardians, with the chain, loadout, offers and supers on top. The four hand-made chain rooms are gone.
- A combat room's passages are blocked by rubble until you win its first fight, then stay open for good.
- Dungeon 1 is much emptier and grows from there. No shielded enemies until dungeon 2.
- Try: **New dungeon run** from F8 or P. Clear two dungeons. Is dungeon 1 too quiet now? Does the first shield in dungeon 2 come at the right time? Watch F1 with a super in a full room.
- Next: tune by playing, then a way in from the world.

### Tuning after Chris's play (2026-12-27)

- Phantoms fire one diagonal cross (12 shots, was 24). Pinwheels fire 28 shots a volley (was 56): `gap` 0.32 (was 0.16), same rhythm.
- The player's heavy strikes make no sound of their own; hits, blocks and reflected shots still do.
- Hazards have no red area before they go off: their animations are the warning. The arc's ends now crackle further out as it charges, since it had the smallest cue.

## Charge, supers and summon drops (SA3, 2026-12-27)

- **Charge** starts at 3 and goes up by one at 3, 6 and 9 summons in total, copies included. Tune → Kit.
- **Summons come faster from dungeon 2:** winning the arena leaves three to pick one from, as well as the guardian's three. Each set has a copy of one you hold, or stacks would hardly grow once your slots are full.
- **Surge is out.** R always fires a super. `Tune.surge_pickup` brings Surge back as what the pink star does.
- **Crystal barrage** is the default super, whenever you hold no bomb or drill: six crystals round you that break shields, bigger and longer-lasting with each summon level.
- **Bomb and drill supers hit harder:** ×3.5 damage (was ×2), 16 bombs a pass (was 10; 20 at size 2, was 14), and a drill 60 px in radius (was 42).
- **HUD:** your summons with their levels and your relics, one a line on the left, and the total the next charge comes at.
- Measured on six dummies 70 px away: one bomb 303 damage (was 175), one drill 388 (was 112), the barrage 147. At 200 px: 152 (was 43), 130 (was 68), 147.
- Try: a run to dungeon 3 or later. Is charge 3 a good start? Is the barrage worth a full meter? Is carpet bombing (two bombs or more) now too strong?
- Next: the summon organization pass (which types there are, how they combine, what each super does).

### Things to break in the dungeon rooms (2026-12-27)

- Urns, crystals, ink sacs, hanging pods and fire pots along the terrain of every dungeon room but the guardian's, more in the entry, vaults and rest room. They give ink and a little of the super's meter. `plans/dungeons.md`, "Breakables".
- **Try:** start a dungeon run and shoot up the entry; break a fire pot beside other things or enemies.
- **Next:** survival wave rooms, after Chris has played this. Enemy counts were left alone.

## Title screen (2026-12-27)

- The game opens on a title screen: **Explore** (the world, where you left it) and **Dungeon Run** (a new run from dungeon 1). With a run saved, **Continue** comes first and goes back to the start of its dungeon.
- Exploring keeps the saved run. Dungeon Run asks once before it replaces one. Starting from F8 or the P screen replaces it without asking, as before.
- The P screen has **Title screen**, and the death screen's Return goes there too.
- "The Black Warp" is a placeholder name. The scene is `ui/title_screen.tscn`: the art, the tear and the music are set there.
- Try: start a run, press P, go to the title screen, Explore, then come back and Continue. Next: the final name and title art.

## Busy fights: slowdowns, and white shots with a pink edge (2026-12-27)

**What was slow** (from `reports/hitches.log` on Chris's Mac, then `tools/perf_bench`): not the GPU and not the bullets, which were already pooled (packed arrays). The slow frames came with blasts, even in an empty entry room, and it fed itself: physics runs 120 times a second, a late frame runs up to 8 ticks to catch up, and each tick stepped every effect particle **and redrew everything**, because the engine draws what a tick marked with `queue_redraw()` before the next tick.

**What changed**

- **`Redraw.once(item)`** (`game/redraw.gd`): in `_physics_process`, use it instead of `queue_redraw()`. Drawn once a frame. In `_process`, `queue_redraw()` is still right.
- **Effects step once a frame** (`Fx._process` → `Fx.step`), and so does filling the shots' MultiMesh.
- **Catching up stops at 4 ticks a frame** (was 8; `project.godot`). Under 30 fps the game slows down instead of stuttering.
- Enemy shots that only fly straight take a short path; enemies look for their own kind in a list made once a tick.
- **Pinwheel and phantom shots are white with a pink outline:** `outline` and `outline_color` on ProjectileDef, for any plain dot. The hit size is the same.

**Measured** on the cloud machine (no graphics card, so script and drawing calls only), a frame at 60 fps with 30 blasts a second: 40 enemies 17.9 → 9.3 ms, 80 enemies 26.3 → 13.6 ms (16.7 is the limit). 40 breakables add about 0.3 ms.

**Again:** `godot --headless --fixed-fps 60 res://tools/perf_bench/perf_bench.tscn -- foes=80 blasts=30 breakables=40 low=1` (settings at the top of `perf_bench.gd`).

**To try:** a full charge of bombs into a wall, then a full arena. If it still slows, `reports/hitches.log` has the frames. Next if needed: drawing and stepping the particles, about 5 ms of those frames.

## Tutorial (2026-12-28)

- **Tutorial** on the title screen opens a level of ten short lessons in six chambers: fly, boost, shoot, turn round, break things, charge a summon, smash a shield, take a summon, fire a super, then a small fight. Rubble blocks the way on until a chamber's lessons are done, and a tear at the end leads to a dungeon run or the title screen.
- What to press comes from the input map, for the keyboard and mouse or the pad, whichever was touched last (`ui/input_names.gd`). The "O  Take" bubble uses it too, so it says Y on a pad.
- Dying starts again at that chamber with what you carried. Health refills after each lesson. A saved dungeon run and your place in the world aren't touched. Ink you pick up counts, as anywhere.
- **To change it:** open `areas/tutorial/tutorial.tscn`. Each lesson is a `TutorialStep` under `Tutorial`: its title, text and goal are in the inspector, and its enemies, rings and entrance are children you can move. The dashed line is where it starts.
- **Try:** the whole thing with the mouse, then with a pad. Is the last fight too easy? Is anything missing?
- **Next:** the heavy lesson changes when punch combos are built. (Done, see Punch combos.)

## Busier boss rooms (2026-12-28)

- **Enemies come out of tears all through the guardian's fight:** 8 at once in dungeon 1 (hardly more than before), 16, 28, 42, then 54 in dungeon 5. Shooters and big ones join in from dungeon 4. When the guardian dies, the rest go with it.
- **Tune it** in `content/dungeon.tres`, group "Guardian's fight".
- **Measured** on the cloud machine (no graphics card), dungeon 5, one layout, all weapons and supers firing, about 20 enemies on average: 8.6 ms a frame in the middle, 15.5 for the slowest 5% (16.7 is the limit). Without the new enemies: 6.5 and 11.4.
- **Try:** `tools/dungeon_bench/dungeon_bench.tscn`, F6, then 1 to 5 for that dungeon's guardian. It replaces a saved dungeon run, as flying a layout from the bench does. Is 4 crazy enough? Does 5 stay smooth on the Mac (`reports/hitches.log`)? Does the guardian live long enough for the room to fill up?
- **Next:** punch combos.

## Mid-size enemies (2026-12-28)

- **Four new ones,** with attacks that cover an area instead of many shots: Weaver (a web that closes round you, from dungeon 2), then Toller (a circular wave with gaps), Kiln (a cone of fire) and Discus (throws its shield) from dungeon 3. The last three are shielded. `plans/dungeons.md`, "Mid-size enemies".
- **Measured** with `tools/perf_bench` on the cloud machine (no graphics card), 54 enemies, blasts and supers: 10.3 ms a frame with them in the mix, 10.5 without (16.7 is the limit).
- **Try:** a run to dungeon 3, or the dungeon bench's 4 and 5 for guardian fights. Is the Toller's gap reachable in a crowd? Is the web too easy to leave? Do Kiln and Discus stay open long enough?
- **Next:** punch combos.

## Punch combos (2026-12-28)

- **The heavy you start with is now the Punch,** not the Swipe, and it's quick: every 0.18 s (the Swipe was 0.32), left and right in turn. Taps during the cooldown or hitstop aren't lost. Any one hit still breaks a shield; it still makes no sound of its own.
- **Tap on after two punches and the combo builds,** each move bigger and stronger than a punch: Swipe, Uppercut, Long swipe, Shockwave. Each joins once it's found, in that order whatever order you find them in. A miss doesn't break the combo; a gap of about half a second does. The HUD's HEAVY row shows a box for each strike.
- **Where they are in Explore:** Swipe in `rail-2`, Uppercut on the moon (bottom left, away from the eyes), Long swipe in the desert (top left), Shockwave over the ocean (right). Learned for good and saved at once; dungeon runs have them too. New game clears them.
- **Measured,** tapping for 10 s, damage a second to one dummy in front: Swipe before 11.6, Punch 15.0, with all four 18.8 plus 6 to 10 to each of three others around you.
- **Tune it:** `content/heavies/punch.tres` (its Combo group has the order, punches first and the gap allowed) and `content/combos/`. To hide one somewhere else, move the `Combo_…` node under the area's Pieces.
- **Try:** P screen, "Punch combos found" switches each on and off. Is the base quick enough? Does the Uppercut's hop get in the way? Is the Shockwave worth reaching?
- A dungeon run saved before this keeps the Swipe; start a new one.
- **Found on the way, not changed:** `rail`, where a new game starts, has no exit, and in `rail` and `down` the Play node is offset, so you're drawn away from where you are (499 px and 995 px). No combos are hidden there for that reason.
- **Next:** the summon organization pass.

## Enemy test scene (2026-12-29)

- **Every kind of enemy, a batch at a time, and you can't die.** Open `tools/enemy_test/enemy_test.tscn` and press F6. Kill a batch and the next kind comes; after the last (41 kinds) it starts again.
- **Keys:** N next kind, B back, H straight to the mid-size ones, P for weapons and relics (Respawn there starts the same kind again).
- Order: small to big by their cost in `content/dungeon.tres`, then the bosses one at a time. New files in `content/enemies/` join by themselves. Batch size: `budget` on the scene's root.
- What a broken one leaves counts too: a batch isn't over until the pieces and broods are dead. No ink or scrap drops, so your real level stays as it is.
- **Fixed on the way:** when an enemy wearing an effect (the Taken drifter) died for good, every effect in the area stopped moving from then on (`game/fx.gd`).
- **Try:** H, then each mid-size one. Are two at a time right?

## Five boss tests (2026-12-29)

- **In the enemy test scene** (`tools/enemy_test/enemy_test.tscn`, F6): **B** from the first kind goes back to the last, and the bosses are at that end. Only one of the dungeon's eyes is left there; the others are still in the game (`SKIP_BOSSES`).
- **Bone Dragon:** the skull is side on, always turned to you, and only tips a little. It breathes a sweep of fire, lunges, and comes apart: each bone of the tail flies out and fires.
- **Fire Worm:** out of reach under the floor. It bursts out in an arc as high as you are, or rears up and spits lava. Where it breaks the floor, it burns.
- **The Warded Eye:** six wards shield it. Break them all and it's open for 8 s, then they grow back. A beam, rings with a gap, and wards flung wide.
- **The Idol:** a mask and two hands. A fist drops on you, the hands clap, the fingers fire. Two fists below half health.
- **Moth Queen:** curtains of scales with a gap, swoops that leave scales hanging, and a gale that pushes you.
- They share `BossBrain` (`behaviours/enemies/boss_brain.gd`): one attack at a time, shorter rests below half health. Numbers are in `content/enemies/<id>.tres`. They aren't in dungeon runs yet.
- **Try:** each to the end. Which ones stay? Is the health right with a real loadout?

## New regular enemies (2026-12-29)

- **Eight new ones,** each a file in `content/enemies/` (its numbers are in its Brain) with its script in `behaviours/enemies/`:
  - **Tumbler:** Roller and Hopper in one. Rolls round the terrain, squats, leaps at you, fires three shots at the top, rolls on from where it lands.
  - **Squib:** kamikaze. Weaves in, lines up, darts and goes off. Shot down first, its blast hurts the enemies round it and not you.
  - **Lasher:** a floating shell that whips one long tentacle through a wide arc, there and back.
  - **Delver:** a bulb on the ground that digs its tentacles in; they burst out of the ground nearest you.
  - **Firewheel:** the fire pinwheel. Three flames, whipping back and forth, with a gap between each two.
  - **Forge:** the Kiln's shell and rules, with a very wide laser.
  - **Reaper:** a fast walker on two legs with scythe arms; each cut throws a crescent.
  - **Calliope:** a low walker on six legs; organ pipes fire a fan of beams, then again into the gaps.
- The two walkers have the Strider's weak leg joints.
- **Only in the enemy test scene for now,** not in dungeon runs (`content/dungeon.tres`).
- **Try:** `tools/enemy_test/enemy_test.tscn`, F6, then G for each new one in turn.

## Enemy fixes from Chris's notes (2026-12-29)

- **Enemy attacks use plain dots and rings only:** the halftone dust and melting smoke are gone from the Burrower, Lancer and Strider. A test keeps shader effects out of `behaviours/enemies/`.
- **Every enemy shot has a dark edge** (`Bullets.FOE_RIM`, 3 px), outside its own outline if it has one. Your own shots are as they were.
- **Warden:** in the test scene one comes with a Bulwark, two Orbiters and three Chasers (`COMPANY` in `enemy_test.gd`). Dungeon rooms already mix it with other kinds.
- **Kiln:** shut, no shot, blast, status or super gets in. Punches (any heavy) crack the shell, open or shut; the third breaks it for good (`shell`).
- **Discus:** its shield breaks after damage worth half its owner's health (`disc_health`), in its hand or in the air; it cracks and reddens on the way. A heavy still smashes it at once. Then it's furious: 2.4 times as fast, one dash after another, a fan of shots after each.
- **Strider (the walker):** takes 35% of the damage while it's up (`armour_takes`). Its glowing leg joints are the weak spot: enough hits (`joint_health`; the white arc fills) drop it for 4 s (`stun`), and then everything hurts it in full.
- **The Taken drifter is gone.** Its effect (`content/effects/taken.tres`) stays.
- **New:** `EnemyPart` (`game/enemy_part.gd`), a piece of an enemy that's hit apart from its body, and `Enemy.is_foe()`.
- **Try:** `tools/enemy_test/enemy_test.tscn`, F6. Is the Strider too tough without its joints? Is the angry Discus fair?

## Six more mid bosses (2026-12-29)

- **Six new ones:** Clasper (two long tentacles that clap together round you), Torcher (a flamethrower that sweeps like a hose and sets terrain on fire), Conductor (four helpers that circle it and shoot you), Anvil (drops on you, spikes run out along the ground), Gulper (sucks you in, swallows your shots and spits them back) and Scribe (writes a line behind you that then burns). `plans/dungeons.md`, "Mid-size enemies".
- **In dungeons too:** the first four from dungeon 2 (Clasper, Torcher, Conductor, Gulper), the shielded two (Anvil, Scribe) from dungeon 3. There are ten mid-size kinds now, so each is picked less often: about as many in all as before.
- **Try:** `tools/enemy_test/enemy_test.tscn`, F6, then H for the next mid-size kind (two at a time). Can you get out of the Clasper's arms in time? Is the Gulper's pull too strong? Is the Scribe's line clear enough to avoid?

## Enemy pass 2, part 1: regular enemies (2026-12-29)

- **New:** Gun Turret (small; a long burst of tracers) and Heavy Turret (big; four large shells while it follows you). `turret-gun.tres`, `turret-heavy.tres`. Enemy test scene only for now.
- **Fire is loose pieces now** (`FoeFlames`): they swell, drift up and burn out. The Torcher and Firewheel use it; the Firewheel turns two full times.
- **Webs slow you, and stack** (`PlayerWebs` on the player): inside a Weaver's web, and for each one you're caught in.
- **Splitter:** its last pieces chase you and burst. **Gemini:** farther apart, and every second beam is a big wide spin. **Mortar:** a launcher that stays where it stands. **Tumbler:** no legs. **Hive:** nine swarmers at a time, 27 at most.
- **Lasher:** the whip gathers speed, goes past its end and comes back (`FoeArm.whip`).
- **Strider:** one leg at a time, and a second turret under its body. **Calliope:** one leg from each side at a time.
- **Turning round is instant, what it carries eases after it** (`FoeKit.turn_to`, `trailing`, `carried`).
- **Try:** `tools/enemy_test/enemy_test.tscn`, F6, then G for each changed one in turn.
- **Next:** the mid bosses, two hoverboard soldiers and the bosses from the same notes.

## Attack names: Fast, Heavy, Beast (2026-12-29)

- **Fast** is the basic attack, **Heavy** the three charged ones (was Summon), **Beast** the melee (was Heavy). Changed everywhere the player sees them: HUD, P screen, dungeon offers and swap screen, tutorial, title screen, Workshop, playground.
- **Code:** the melee is now `beast` throughout (`BeastDef`, `BeastSlot`, `content/beasts/`, the `beast` input, `beast_*` sounds). Fast and Heavy keep `primary` and `special` in code, so `heavy` never means two things. A hit that breaks shields is `HitSource.breaks_shields` (was `heavy`).
- Saves from before the change still load. Notes above this one, and the plans, use the old names.
- **Try:** the tutorial (its wording is new), then a dungeon fight for the offers and the swap screen.

## Ripper (2026-12-29)

- **A new attack for the charge slot.** It claws the air open at the nearest enemies: a cut, then a tear that stays open and hurts whatever touches it. One rip per charge, shared among the enemies in reach; more on the same enemy land as claw marks. With nothing in reach it rips in front of you.
- **More charge:** longer rips, a harder cut, and tears that stay open longer (2.5 s to 4 s). Tears stay where they were made and add up. At most 24 are open; past that the oldest closes.
- **Numbers:** `content/weapons/ripper.tres` (its Behaviour). Code: `behaviours/specials/ripper.gd`, `game/rip_tear.gd` (the tear), `fx/rip.gdshader` (its look).
- **Measured** on one dummy that stands still, let go as often as it can: about 107 damage a second at 7 charges (Bomb 107, Tentacles 28), 47 at three (Bomb 36), 13 on a tap (Bomb 18). Enemies that move out of the tears take less.
- **Dungeons offer it** like the others. It counts toward the super's level, but has no super of its own yet (`plans/super-attacks.md`).
- **Try:** P, pick Ripper, then hold and let go near a group. Do the tears last long enough to matter against fast enemies? Should they also slow or hold what's in them?

## Triggers set facing: a controller scheme to compare (2026-12-29)

- **P, "Triggers set facing"** (under Controller; off at first, and remembered). On: LT faces left, RT faces right. A tap turns; a hold also boosts, 0.15 s after the turn, or at once if you already face that way. The boost follows the stick, so you can back away from an enemy while facing it. Off: LT boosts, RT flips, as before.
- **Both held:** the last one pressed counts; let it go and you face the other way again. The boost carries on through the change. No flip cooldown on the triggers (the mouse has none either).
- **Super is on either bumper**, in both schemes. Keys and mouse are unchanged.
- **Number:** `Tune.trigger_boost_hold` (Flight). Code: `game/trigger_facing.gd`.
- **Try:** a fight with it off, then on. Do quick turns ever boost by accident (raise the hold), or does the boost feel late (lower it)?

## Enemy pass 2, part 2: mid bosses, soldiers and bosses (2026-12-29)

- **The Maw** (new boss, `maw.tres`): breathes in and drags you toward its teeth from anywhere on the screen, with five tentacles that whip at you. Its throat takes more damage while it does.
- **Cannoneer and Gunner** (new, mid-size): soldiers on hoverboards that always face you. A shoulder cannon with the Forge's beam and an energy back blast that burns; a gatling with an ammo tank, a stream of level bullets at varied heights.
- **Bone Dragon:** each bone can be shot to pieces (it hurts the dragon as much) and leaves a small smoky ghost that does nothing.
- **Warp Wyrm** (was Fire Worm): black and purple, comes out of and goes into any terrain, however thin.
- **Idol:** spikes on the ground (`IdolSpike`). A fist that lands on one is stuck and the Idol stunned for 3.6 s, taking more damage. It brings its own unless the area has some. **Six-Handed Idol** (`idol-six.tres`) is the second kind.
- **Moth Queen:** lays larvae that chase you; left alive for about 6 s, or touched, they burst and wrap you in silk.
- **Scribe:** draws in ink, starting nearer you than itself; a line that closes on itself opens a `WarpAnomaly` that pulls you in. Several draw side by side. It turns up more often in dungeons.
- **Conductor:** helpers go through terrain, and by turns fence you into a square of beams. **Gulper:** a tongue lash if it draws you close. **Forge:** turns slower, commits earlier, and its beam crosses the whole screen, through terrain. **Jumbo Wyrm:** darts past you, then eases back into roaming. **Reaper:** long strides instead of stomping; comes back beside you after 2 s off screen.
- **Midboss is gone.**
- **Enemy test scene only for now:** The Maw, the two soldiers, the Six-Handed Idol and the two turrets are not in dungeons yet.
- **Try:** `tools/enemy_test/enemy_test.tscn`, F6, then G for each changed one in turn. Can you outfly the Maw's pull? Is it clear that the spikes are for the fists?
- **Next:** sort the enemies into types and factions, before art.

## Ripper is a horizontal shot (2026-12-30)

- **One claw of a shot, straight ahead.** Where it hits an enemy the air tears open and rips on the same way, cutting what it reaches; the tear stays and hurts whatever touches it. A miss leaves nothing, and terrain stops the tear. The claws at the nearest enemies are gone.
- **Charge:** from a tap to 7 charges the tear goes from 130 to 520 px long, 22 to 72 wide, 2 to 12 damage a second, open 2.5 to 4 s. The shot grows too.
- **Measured** on one dummy that stands still: 13 damage a second on a tap (Bomb 19), 40 at three charges (Bomb 37), 78 at seven (Bomb 98). With three in reach, about the same as the Bomb.
- **Numbers:** `content/weapons/ripper.tres` (its Behaviour), the shot in `content/projectiles/ripper.tres`.
- **Try:** P, pick Ripper, line up a few enemies and let go. Is a full-charge tear too big, or not big enough?

## Quill: the Scribe's line as a Heavy (2026-12-29)

- **A new Heavy.** While you charge, ink trails behind you. Fly it across itself and it makes a loop. Let go: the line burns from start to end, and each loop tears open into a warp that drags enemies and their shots in and hurts them. It never hurts you.
- **More charge:** the same loop makes a bigger warp (up to 2.4 times), which also hurts more and stays open longer (2 s to 3.5 s). A closed loop swells as you charge, to show the size its warp will be. Up to three loops in one line.
- **Forgiving:** a loop that's nearly there closes by itself as you let go; a dashed line shows when it will. Without having flown anywhere, it strokes a short burning line in front of you.
- **Teal, not purple,** so your warps don't look like the Scribe's. A second copy draws the same again beside it. The Scribe itself hasn't changed.
- **Numbers:** `content/weapons/quill.tres` (its Behaviour). Code: `behaviours/specials/quill.gd`, `game/quill_line.gd`, `game/quill_warp.gd`.
- **Measured** on one dummy inside the loop: about 62 damage a second at 7 charges, one loop each time (Bomb 107). It should gain on that against groups, which it pulls together.
- **Dungeons offer it** like the others. No super of its own yet: it shares the Ripper's type (`plans/super-attacks.md`).
- **Try:** P, pick Quill, then hold and circle a group. Is drawing a loop at charging speed (half speed) too slow? Is the warp big enough at three charges?

## Triggers set facing is the default (2026-12-30)

- **On from the start** for everyone who hasn't turned it off. The old controls (LT boosts, RT flips) are still there: P, untick "Triggers set facing".
- **The tutorial** says "LT faces left, RT faces right" on a pad while it's on.

## Enemy pass 3: Chris's second notes (2026-12-30)

- **Lasher:** the whip is one continuous motion, three swings back and forth without a stop (`FoeArm.swing` and `flow`: each link does what the root did a moment ago). It isn't thrown back any more when it hits you.
- **Gulper:** the tongue shoots straight out from further away and stops at terrain. If it gets you, it reels you in and chews (`game/player_grip.gd`): press any buttons 9 times to get out, or wait 4.5 s.
- **Heavy Turret:** long shots in quick bursts of 9. **Gunner:** no screen shake; a shield on its gun stops hits from the front, and a Beast attack breaks it. **Cannoneer:** always fires level, stays closer and follows you up and down until it commits. The test scene brings two, one each side.
- **Warded Eye:** helpers have about 40% less health.
- **Warp Wyrm:** 40 segments. It sweeps past you, off the screen and back, three times (four when angry) before it goes in again.
- **Warp Wyrmling** (new, `warp-wyrmling.tres`): darts past you and leaves a tear (`WarpTear`) that opens, hurts for about 2 s and closes. Enemy test scene only for now.
- **Idol hands and Maw tentacles** can be shot off and stay gone; the boss feels the damage too. An Idol with no hands bellows shots; a Maw with no tentacles bites and spits.
- **Try:** `tools/enemy_test/enemy_test.tscn`, F6, then G for each changed one in turn. Is 9 presses right? Do the hands and tentacles break too soon (`hand_health`, `tentacle_health`)?
- **Next:** sort the enemies into types and factions, before art.

## Punch combos, faster (2026-12-30)

- **The whole combo is about a third shorter.** First punch to Shockwave: 0.8 s of cooldowns, was 1.22 s. Through to the next punch: 1.12 s, was 1.77 s. (Hitstop on hits adds a little, as before.)
- **Cooldowns:** Punch 0.14 s (was 0.18), Swipe 0.16 (0.26), Uppercut 0.18 (0.3), Long swipe 0.18 (0.3), Shockwave 0.32 (0.55). The drawn strikes are shorter to match, and the Shockwave's ring grows in 0.2 s (was 0.3).
- **Unchanged:** damage per hit, so tapping flat out does more damage a second.
- **Shorter window (Chris):** once a strike is ready you have 0.3 s to carry the combo on (was 0.4), so 0.44 s from one punch to the next. `chain_window` in `punch.tres`.
- **Numbers:** `cooldown` in `content/beasts/punch.tres` and `content/combos/*.tres`.
- **Try:** tap L flat out with all four found. Is it quick enough? Is it now too strong?

## The boost opens with a burst (2026-12-30)

- **Like a dodge:** a boost starts at 3× normal speed and eases down to the usual 1.5× over 0.3 s, about half as far again in that time. A tap gives the whole burst. The way it goes is the way you steer. No invulnerability.
- **One burst every 0.6 s:** boosting again sooner is a plain boost, so tapping isn't faster than holding. Boosting while still saves the burst for when you move.
- **All controls.** With "Triggers set facing" on, the trigger for the way you already face bursts at once; the other one turns you first and bursts after its 0.15 s hold (`trigger_boost_hold`).
- **Numbers:** `boost_burst`, `boost_burst_time`, `boost_burst_cooldown` in `game/tune.gd` (live: Remote → Tune).
- **Try:** dodge shots with it. Far enough? Does the 0.15 s get in the way when you turn and dodge?

## Cannoneers keep to the sides (2026-12-30)

- They stay out by the left and right edges of the screen, however wide the view is (`edge`: 160 px in from it). Two take a side each; one that has to cross goes over or under you.
- Each follows your height loosely: its own delay, and up to 95 px above or below you, another spot every 1 to 2.4 s. The beam is still level.
- **Numbers:** `content/enemies/cannoneer.tres` ("Following"). **Try:** `tools/enemy_test/enemy_test.tscn`, F6, G to the Cannoneers. Do they miss too often if you stay still (lower `off_by`)?

## Flicker and stray shots (2026-12-30)

`plans/flicker-speed-tests.md` FS1.

- **Stray shots:** the shots share one pool, and the engine smoothed each draw slot from its last place, which could be another shot's. We now place each shot between its own last two ticks (`Bullets.shown_at`). Drawn frames with a dot where no shot was, 30 enemy shots about: 42 of 310 before, 0 of 310 now.
- **Phantoms, burrowers, reapers and anything else that jumps:** a move of over 40 px in one tick (`Enemy.JUMP`) isn't smoothed, so nothing shows for a frame between the two places.
- **Warp Wyrm:** every shot turned all of it white, a third of all frames while you held Fast. Now a shot lights only the part it hits and a little of the ones next to it, and a blast lights all of it faintly (`FoeKit.lit_of`). Its body, holes and dashed path no longer shake against the terrain.
- **The other wyrms too** (Wyrm, Wyrmling, Jumbo Wyrm, Warp Wyrmling), at Chris's ask.
- Tests: `tests/test_flicker.gd`. The full run has the same 8 failures as before (FS2).
- **Try:** `tools/enemy_test/enemy_test.tscn`, F6: the Phantoms, then the Warp Wyrm, holding Fast. Can you still tell when you're hitting the wyrm?
- **Next:** FS2, the failing tests.

## Dungeon hearts: a test scene (2026-12-30)

`tools/heart_test/heart_test.tscn`, F6. N next, B back, G breaks its shields, H next layer, P weapons. You can't die in it.

- **Every heart:** break its shields its own way, then hit the bare heart for 14 s; three rounds, each a layer deeper and harder. The view is pulled out (1480 px high, 1230 while it's open) and leans toward the heart.
- **Gravity:** each heart bends it: a direction, a pull in or out, a swirl. The motes and the dial (top right) show the way and strength. Debris streams along it, and lobbed shots bend with it. Shots push and break debris, a punch launches it; it bumps you but doesn't hurt.
- **The Boiler:** shoot off the pistons; gravity lurches toward each one lost.
- **The Tidewheel:** stand on the plates until they're charged; gravity swings side to side.
- **The Storm Organ:** let the lightning shock you, then punch a coil before it goes off; it breathes you outward.
- **The Glass Heart:** hold Beast to block the beam and turn it into the lenses.
- **The Rooted Heart:** shoot the knot sliding along each cable; everything falls to the heart.
- **The Glutton:** punch the glowing ore into its mouth; gravity swirls.
- **The Music Box:** punch the bells in the order they played; each right note flips gravity.
- **The Black Sun:** carry embers to the cold lamps; they're heavy, and it pulls hard.
- **Files:** `behaviours/hearts/`, `content/hearts/` (numbers; also in the Workshop's Library). Shared code: `Area.camera_guide` (where the camera heads), and a fix for changing the atmosphere after something lit has gone.
- **Checked:** `tests/test_hearts.gd`, and a bot beat all eight. The bot jumps to each spot and shoots nothing itself (the Boiler's and Rooted Heart's pieces were broken for it), so how hard they are to play is untested. The full run has the same 8 failures as before (FS2).
- For FS2: `test_demo_bench.gd` leaves the Chaser's radius at 9, which fails `test_foes.gd` when it runs after it.
- **Try:** which ways of breaking the shields are fun? Is the gravity strong enough to feel, or a nuisance? Is 14 s right?
- **Next:** pick the keepers; then one at the end of a dungeon run.

## Second enemy test batch (2026-12-30)

**What changed**

- `tools/enemy_test_2/enemy_test_2.tscn`: 65 new kinds, the same way as the first test scene (which has 61). 45 small ones in five factions (the Loud, the Overgrowth, the Cold, the Fleet, the Odd), 10 mid-size, 10 bosses. Brains in `behaviours/enemies/batch2/`, resources in `content/enemies/batch2/`; none of them are in the dungeons, and the first scene doesn't pick them up.
- Most bodies stay upright and only face left or right.
- Shared pieces: `SonicWave` (sound you can see, with quiet parts), `HeldLook` (ice block, vines, bubble, claw over the grab and mash), `BossZoom` (a boss moves the camera in or out through a `ZoomZone`), `FoeHazard` (mines, clouds, ice, thorns), `FoeArt`, `CycleBrain`.
- The first test scene got a few functions the second one overrides. A MASH label no longer stays up when whoever held you is removed.

**What to try**

1. Open `enemy_test_2.tscn`, F6. N / B next and back, H next mid-size, G next boss, P weapons.
2. The Dreadnought and the Skywhale pull the view out. Old Knucklehead: break the shell, the view goes in, punch the heart ten times with your Beast.
3. The Gunship Platform: guns along the bottom, five troopers and two captains on the deck.
4. Grabs: Cryomancer, Hoarfrost and Old Winter (ice), Snapper, Three Mouths, Leech, Grappler, Bubbler, the Claw, Mawrose, the Puppeteer.

**Not done:** the numbers (health, damage, timing) are first guesses, checked by running and by pictures, not by playing.

**Next:** Chris picks which to keep; then tune those and give them a place in the dungeons.

## Scenery kits: a terrain-edge test scene (2026-12-30)

`tools/scenery_test/scenery_test.tscn`, F6. Seven biomes side by side, one screen each: snowy mountain, crystal cavern, bone forest, weird jungle, fog swamp, alien ruins, seabed. N next, B back, L names each bit, G grows it all again. You can't die in it.

**What changed**

- **A bit** (`SceneryBitDef`, `content/scenery/<biome>/<bit>.tres`): one small drawing and its rules: size, how much the size varies, floor / wall / ceiling, how often, in clumps or alone, in front or behind, how much it sways. Until it's drawn it shows a placeholder shape.
- **To replace a placeholder**, save the drawing as `img/scenery/<biome>/<bit>.png` (or svg, webp). Same name as the `.tres`; `fern-2`, `fern-3`… are variants. Nothing else to set.
- **A kit** (`SceneryKit`, `content/scenery/<biome>.tres`): the biome's 14 to 16 bits and the crust along the edge. Also in the Workshop's Library.
- **To dress any terrain:** add a `SceneryEdge` under an AreaShape, Polygon2D or Path2D and pick a kit. Buttons: Reroll, Regrow, Turn into loose bits (to move them by hand).
- Bits bend when you fly past.
- **Snow drifts** (`SnowDrift`): fly through and you plough them, shots kick up puffs, blasts leave craters; the snow slides and slowly fills back in.
- **Fog** (`FogBank`) and **Wanderers**: big shapes that walk about in the mist, and stop to look at you.
- Shared code: `Combat.blasted` (a signal when something blows up) and `Bullets.inside(rect)`.
- **Checked:** `tests/test_scenery.gd`, pictures of all seven, and a scripted flight through the snow and grass. The full run has the same 8 failures as before (FS2). Not played by hand.

**What to try:** plough, shoot and bomb the snow. Is the edge too busy or too bare in any biome? Do you see the wanderers in the swamp?

**Next:** Chris draws bits (list: https://claude.ai/artifact/5dgP3djf3EP56MDtzqD5Yk); then use the kits in real areas.

## Two more scenery scenes: 14 new biomes (2026-12-30)

`tools/scenery_test/scenery_test_2.tscn` and `scenery_test_3.tscn`, F6. The same keys as the first: N next, B back, L names, G grow again.

**What changed**

- **Scene 2:** mushroom country, painted canyon, pink salt lake, hive (cave), volcano, sky gardens on floating rock, deep sea trench (underwater).
- **Scene 3:** hot springs, storm flats, giant flowers, spider wood, the back of a sleeping beast, its gullet (cave), jelly sea (underwater).
- 206 new bits (14 or 15 a biome) in `content/scenery/`, drawings go in `img/scenery/<biome>/`. The list to draw has a tab per scene.
- 14 new placeholder shapes: comb, jelly, bloom, feather, web, coil, clam, tentacle, flame, terrace, bolt, cactus, hoodoo, cocoon. Three old ones got a new variant (vine: bare strings; tubes: round ends; kelp: a chain of bells).
- All three scenes use `scenery_test.gd` (`kit_ids` says which biomes). N and B now put you in open air, not inside a ledge.
- For clear water that keeps colours bright: a pale `surface_color`, and `clear` / `clear_deep` above 0.85. The colour of the water tints what's behind it.
- **Checked:** `tests/test_scenery.gd`, and pictures of all 14. The full run has the same 8 failures as before (FS2). Not played by hand. The lava and acid are only coloured water: they don't hurt.

**What to try:** which biomes are keepers? Any too busy to fly through (the hive and the gullet are the fullest)?

**Next:** Chris picks biomes and draws; then snow-drift-style interactions for the keepers.

## Dungeon interiors: a fourth scenery scene (2026-12-30)

`tools/scenery_test/scenery_test_4.tscn`, F6. The same keys: N next, B back, L names, G grow again.

**What changed**

- Seven insides of ships, one screen each, each with a floor, a roof and ledges: the Living Hull (organic, Giger-like), the Perfect Room (geometric), the Engine Heart (mechanical), the Specimen Hall (laboratory), the Star Chapel (ceremonial), the Thinking Room (computer), the Drowned Deck (underwater).
- 105 new bits, 15 each, in `content/scenery/`; drawings go in `img/scenery/<interior>/`. The list to draw has a tab for it.
- 17 new placeholder shapes: panel, gear, piston, pipe, cube, solid, jar, window, lamp, circuit, console, biopipe, mask, egg, turbine, chain, girder.
- The five built ships have straight, square terrain; the hull and the drowned deck stay wavy.
- **Checked:** `tests/test_scenery.gd` and `tests/test_workshop.gd` pass, and pictures of all seven. The full test run wasn't repeated. Not played by hand. Gears, pistons and fans don't move yet, and nothing hurts.

**What to try:** which interiors should be dungeons? Are the hull and the computer room too busy to fight in?

**Next:** Chris picks interiors; then use a kit in a real dungeon room (`areas/dungeon/`), and moving gears and pistons.

## Title screen: scenes to try, for friends (2026-12-30)

**What changed**

- The title screen has a second list on the right: Enemy Rush, Midboss Rush, Boss Rush, Biomes 1 to 3, Dungeon Biomes, Dungeon Hearts (`TESTS` in `ui/title_screen.gd`). Right / D goes to it, left / A back.
- **Three rushes** in `tools/rush/`, from both enemy tests: 80 enemies, 28 midbosses, 18 bosses. Bosses have a boss's health bar; midbosses are the mid-size ones, and those of the first batch with 90 health or more (`EnemyRush.part_of`). N next, B back, P weapons and the way back. You can't die. The two old enemy test scenes are still there for F6, with their H and G keys.
- **Exports:** a macOS preset next to the web one. The Mac app is signed ad hoc, not notarized. Builds go to `../Godot-exports/friends/`.
- **Export bug:** a `PackedStringArray` set in a scene or resource can be lost in an exported build (Biomes 2 to 4 had Biomes 1's names). `kit_ids` is an `Array[String]` now. Every scene and resource was compared with the export: the only other one lost is `lines` in `content/things/test-npc.tres`, a test character.
- **Checked:** all eight open from the title screen in the project, the Mac build's files and a browser. The full test run has only failures in places this didn't touch (town, world exits, rocks, effects, waves, afterimage). Not played by hand.

**What to try:** each rush from the title screen. Is anything in the wrong rush?

**Next:** send the build to friends.

## No drums when you shoot (2026-12-30)

- The guitar and drum loop that played while you hold Fast is off (`Tune.music_primary`, Sound group), and so is its tap on each press. Each weapon plays its own shot sound again (`content/sounds/fire_*.tres`), as before MW2. The music no longer dips while you shoot.
- Heavy's charge and release and the Beast's hit still use the music-based sounds.
- **What to try:** a few Fast weapons. Are any of the shot sounds too loud or too quiet?

## Scenery scenes: two screens per biome, less clutter (2026-12-31)

**What changed**

- All four scenery scenes (`tools/scenery_test/`): each biome is two screens wide (2560 × 720, was one), so a scene is 17920 wide. The ground, roofs, pools, skies, fog and air are stretched to fit; ledges keep about their size, so most biomes have one screen with a ledge and one more open.
- About 60% fewer bits per screen: roughly 50, 41, 44 and 33 in scenes 1 to 4 (were 122, 113, 129 and 86). It's the `density` on each Edge, lowest in the biomes that were busiest.
- Every bit of every kit now shows somewhere in its scene (four never did), and a test checks it.
- N / B land you on the first of a biome's two screens.

**What to try:** title screen → Biomes 1, 2, 3 and Dungeon Biomes. Still too busy or too bare somewhere: change `density` on that terrain's Edge.

**Next:** Chris says which biomes still need thinning.

## Scenery scene 5: castles, slime, redwoods, ferrofluid, sky pillars, glass beach (2026-12-31)

**What changed**

- `tools/scenery_test/scenery_test_5.tscn` (title screen → **Biomes 4**): seven biomes seen from as far out as the dungeon hearts (`view` 1480), two of those wider screens each (5260 × 1480). About 34 bits per screen.
  1. **The Count's House**: Dracula's castle. Ramparts under the moon, then a vaulted hall with chandeliers.
  2. **The Held Castle**: the same castle with our magenta tentacles through it. Five are live `TentacleArm`s that come after you.
  3. **The Drip**: pink slime, with long strands of goop you can fly through, slowly.
  4. **The Tall Red**: redwoods running off the top of the screen. The shelves of fungus on them are the terrain; you fly in front of the trunks, except one that has snapped, with a gap to go through.
  5. **The Magnet Sea**: ferrofluid in every colour. The big drops raise their spikes toward you.
  6. **The Standing Mountains**: stone pillars after Zhangjiajie. No ground, only mist.
  7. **The Glass Bay**: white sand and warm water, the karsts are cut glass.
- **103 bits to draw** in seven new kits (`content/scenery/castle`, `keep`, `slime`, `redwood`, `ferro`, `pillars`, `beach`), and 18 new placeholder shapes.
- **New pieces** (`areas/pieces/`), for any area: `GoopStrand` (`slow` is your speed inside it, 0.35), `FerroBlob` (scenery, no damage) and `TerrainFill` (a child of a terrain shape that draws blocks, rock layers, bark, cut glass or a wet shine inside it).
- `Player.mire(share)`: something sticky slows you this frame; it wears off in about a quarter of a second.
- `SceneryTest.slice` is set per scene now.

**What to try:** title screen → Biomes 4, N / B to move between biomes. Is the goop too slow or too kind? Do the live tentacles belong in the castle, or should they only be scenery?

**Next:** Chris says which of the seven to keep, and starts drawing.

## Smoother tentacles (2026-12-31)

**What changed**

- **`TentacleArm.solve`** works with how much each joint turns, not where it is. The turns are evened out along the arm, and it reaches by bending a little everywhere (damped least squares), so it can't fold. FABRIK's bend limit used to flip joints from side to side.
- The solver runs at a fixed 60 steps a second and the drawing eases between them, so an arm moves the same at any frame rate.
- The wave leans each link instead of pushing the joints, so it can't fold a tight curl. Its size eases when the mood changes (it used to jump at a lunge).
- A wound-up arm unrolls over a few frames. It rears back and curls up on the side it already bends to. When you're nearer than its `standoff`, it no longer aims behind its own root.
- The Delver uses the same solver. The Jelly's tentacles have a bend limit too (`MOST_BEND`).
- Not touched: the look, the `TentacleDef` numbers, the Maw, the Lasher, the Tentacles Heavy and the planet core's tendrils (those follow set curves, no solver).

**Measured** (40 s each of nine scripted situations, three kinds of arm): the sharpest difference between neighbouring joints went from 357° to 33°, and joints snapping in one frame from hundreds or thousands to 0 (2 at the worst). About 0.065 ms an arm at 60 fps (was 0.04).

**What to try:** title screen → Biomes 4, N to The Held Castle; and `tools/tentacle_demo/tentacle_demo.tscn` (F6), T to make them follow the mouse. Too calm now? `momentum` and `wave_size` in the def bring back the wildness; in `tentacle_arm.gd`, `EVEN_OUT` and `KEEP_BEND` set how smooth and how straight.

**Next:** Chris plays it.

## Tentacles: more wiggle at the end (2026-12-31)

- A second, tighter ripple that grows toward the tip, so the end keeps changing direction (`TentacleArm.wiggled`). It eases off during a lunge.
- Two new numbers in `TentacleDef`, Wave group: `tip_wiggle` (how far it leans at the tip, 55°; 0 is off) and `tip_waves` (how many fit, 2.3). Every live arm gets them; the short sprig uses 30°.
- **What to try:** title screen → Biomes 4, N to The Held Castle. Or `tools/tentacle_demo/tentacle_demo.tscn` (F6), with sliders for both.

## No pause when you flip and boost dodge (2026-12-31)

- **The pause** was the 0.15 s a trigger waited after turning you, to tell a tap (only turn) from a hold (boost). While you're moving there's no wait now: the turn and the burst start together.
- **A tap still mostly turns:** let go within 0.15 s and the burst stops there, with the unused part of its cooldown given back. Standing still, a tap only turns, as before.
- **Try:** flip and dodge both ways. Is the small nudge from a turning tap in flight fine?

## Pause screen: a fourth column with the title screen's list (2026-12-31)

- **Go to:** the same buttons as on the right of the title screen, from the same list (`TitleScreen.TESTS`), so a new one there shows up here too. You keep your weapons and relics. A dungeon run stays saved from the start of its dungeon, as when you leave by the title screen, and there you get the starting weapons.
- **Try:** P, then right to the last column. The friends' builds weren't exported again.

## Planet core 2: smoother tendrils with a broken-up end (2026-12-31)

- **Broken-up end:** the last fifth of each tendril is drawn with the original core's scattered shapes, and the line thins away under them. The End group in the def sets it, as for the original; `line_end_taper` sets how fast the line goes.
- **Calmer to the connection point:** from the start to the pink blob the billowing is 30% of what it was (`line_back_variation`). Past the blob it eases back to full.
- **Smooth lines:** the path is rounded off (`path_smooth`, 44 px) and the line gets a point every 5 px along it, not one per shape. The front half starts round over the blob instead of cut square. Solids follow the rounded path, so the anchors sit a little differently than before; two are somewhere else.
- The original planet core is unchanged (`path_smooth` is 0 there).
- **Try:** `planet-core-2` in F8. The numbers are in `content/core/ink_tendril_lines.tres`, Path and Lines groups. **Next:** Chris plays it.

## Stars scroll like the -1000 layer (2026-12-31)

- **The backdrop's stars** were fixed to the screen. Now they move with the camera like things on the `-1000` layer, up and down too, and zoom with it.
- **`star_depth`** (the `-1000 sky` node, Sky > Stars) sets the depth. Further back is slower: at view 850, -1000 moves at 72% of the play layer's speed, -5000 at 34%, -20000 at 12%.
- Every area with an open sky gets it: `salt_flats` and `biome_ocean`. The sun, moons and shooting stars stay put. The editor shows the stars still.
- **Try:** `salt-flats` at night.

## The sky's fade follows the horizon (2026-12-31)

- **The stars' fade** is measured up from the backdrop's horizon, not down from the top of the screen, as the sky's colours already were. `star_fade` 0.8 (night) stops the stars 0.2 screens above the horizon. Without a horizon nothing changes.
- **`salt_flats` has a horizon now**, on the edge of the far ground (`GroundBackground2`), so its sky colours, low glow and stars all ride it. The sky isn't drawn below a horizon, so the far ground got one more piece at the right end (`GroundBackground4`), where a gap would have shown.
- `biome_ocean` changes too: with the camera low, its stars stop higher up the screen, and at dusk the first few can be above the picture.
- **Try:** `salt-flats` at night, fly up and down.

## Snow drifts pile up lower (2026-12-31)

- **Pushed snow** now makes a low, wide bank instead of a tall narrow peak. On the 92 px deep drift it rises 11 px above the drift's own shape, down from 47 when you plough through and 29 after a blast. What doesn't fit flies off.
- **`pile_high`** on a `SnowDrift` (Feel) sets the limit, as a share of its depth (0.12). The trench, craters, spray, sliding and refilling are as before.
- **Try:** Biomes 1, the snowy mountain.

## Scenery scene 6: six blends and the salt flats, three screens tall (2026-12-31)

- **`tools/scenery_test/scenery_test_6.tscn`** (title screen: **Biomes 5**): seven biomes, each two screens wide and three tall (5260 × 4440 at view 1480). Each blend is one place, not two side by side: The Green Hull (living hull + loud green), The Count's Laboratory (held castle + specimen hall), The Lightning Church (star chapel + thinking room + storm comb), The Silk Giants (redwood + silk wood), The Singing Forge (the hum + red bellows), The Dripping Caps (cap country + the drip), and The Salt Flats.
- **The blends reuse the bits of the biomes they come from**, so a bit you draw shows up in both. `SceneryKit.sizes` makes a borrowed bit bigger (the older kits were made for a nearer camera). 34 new crosses, 15 new salt bits; new shapes SALT and PLATES.
- **The Salt Flats** use the pictures, plumes and starry sky of `salt_flats`: crust in the middle, shelves and columns above, a brine cave below.
- **New pieces:** `SilkSpan` (webs between the trunks; they bend, and slow you to 65%), `StormBolt` (lightning on the spires, only to look at), `content/falls/lava.tres` (a lava look for `Waterfall`). `SkyStrip` can have a middle colour.
- **Try:** N and B go from biome to biome; fly up. About 37 bits a screen.
