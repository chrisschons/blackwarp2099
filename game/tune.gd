extends Node
## Live-tunable numbers, one place for all of them (port of theblackwarp game/tuning.js).
## Autoloaded as `Tune`. While the game runs, edit them in Scene → Remote → Tune.

const DEFAULT_VIEW_SCALE: float = 1.0
const DEFAULT_PARALLAX: float = 6.0

@export_group("Player")
## Health at level 1 (the JS BASE_HP).
@export_range(1, 50, 1) var hp_base: int = 5
## Hits don't hurt (testing).
@export var god: bool = false

@export_group("Flight")
@export_range(40, 900, 5) var speed: float = 380.0
@export_range(1, 3, 0.05) var boost: float = 1.5
## The boost opens with a burst, like a dodge: this many times normal speed, easing down to the boost
## (or to normal speed, if it was only tapped). The same as `boost`, or less: no burst.
@export_range(1, 6, 0.05) var boost_burst: float = 3.0
## How long the burst takes to ease down.
@export_range(0, 1, 0.01, "suffix:s") var boost_burst_time: float = 0.3
## From one burst to the next. Boosting again sooner is a plain boost, so tapping isn't faster than holding.
@export_range(0, 3, 0.05, "suffix:s") var boost_burst_cooldown: float = 0.6
## Ghost trail behind the player while boosting or dashing (tune it on the player's Afterimage).
@export var afterimage: bool = true
## true: ghosts are solid silhouettes in the tint. false: the sprite art, tinted.
@export var afterimage_flat: bool = false
## 0 = instant. Higher eases into speed (per second).
@export_range(0, 40, 0.5) var accel: float = 0.0
@export_range(0, 1, 0.01, "suffix:s") var flip_cooldown: float = 0.33
## Triggers set facing (TriggerFacing): how long one that turned you while still is held before it also
## boosts (moving, it boosts at once). Let go sooner than this, the burst stops: it was only a turn.
@export_range(0, 0.5, 0.01, "suffix:s") var trigger_boost_hold: float = 0.15
## Face the mouse even when playing with keys.
@export var always_face_mouse: bool = false

@export_group("Occlusion")
## Characters behind front art: the outline, fade and halftone ease in and out over this long.
@export_range(0.01, 1, 0.01, "suffix:s") var occlude_ease: float = 0.15
## FADE occluders fade to this alpha while the player is behind them.
@export_range(0, 1, 0.05) var occlude_fade_alpha: float = 0.35
## HALFTONE / BOTH: the dot spacing of the cut, in base-resolution screen pixels at the usual
## view (the dots are fixed on the art, so they scale with a zoom).
@export_range(3, 40, 0.5, "suffix:px") var occlude_dot: float = 10.0
## The outline round a character behind OUTLINE / BOTH art, by kind (NPCs are drawn thinner).
@export var occlude_player_color: Color = Color("#ece4d0")
@export var occlude_enemy_color: Color = Color("#ff5a3d")
@export var occlude_npc_color: Color = Color("#ece4d0")
## Its width and the ink band just outside it, in base-resolution screen pixels.
@export_range(0.5, 8, 0.25, "suffix:px") var occlude_line_px: float = 2.0
@export_range(0, 8, 0.25, "suffix:px") var occlude_rim_px: float = 1.5

@export_group("Water")
## In water (plans/complete/water.md SW3): top speed is this share of normal.
@export_range(0.1, 1, 0.01) var water_drag: float = 0.55
## A gentle push back up toward the surface (px/s at full depth).
@export_range(0, 400, 5, "suffix:px/s") var water_lift: float = 70.0
## Boost in water keeps this share of its extra speed.
@export_range(0, 1, 0.05) var water_boost: float = 0.4
## How fast movement catches up with the stick in water (lower: floatier).
@export_range(0.5, 40, 0.5) var water_accel: float = 6.0
## The change from air to water happens across this many px, centred on the surface.
@export_range(0, 120, 1, "suffix:px") var water_blend: float = 24.0

@export_group("Time")
## One full day (24 hours) every this many real minutes (0: the clock stands still).
@export_range(0, 120, 0.5, "suffix:min") var day_minutes: float = 2.0

@export_group("Camera")
@export_range(0, 300, 1) var look_ahead: float = 80.0
## Fraction of the way to the target per 60 fps frame.
@export_range(0.005, 1, 0.005) var follow_x: float = 0.03
@export_range(0.005, 1, 0.005) var follow_y: float = 0.03
@export_range(0.005, 0.3, 0.005) var zoom_ease: float = 0.03
## Multiplies every room's view height.
@export_range(0.4, 2.5, 0.05) var view_scale: float = DEFAULT_VIEW_SCALE
## Parallax strength: multiplies the depth of decor layers (1: the original Unity depths).
@export_range(0, 20, 0.25) var parallax: float = DEFAULT_PARALLAX

@export_group("Combat")
@export_range(0.25, 4, 0.05) var fire_rate: float = 1.0
@export_range(0.25, 3, 0.05) var bullet_speed: float = 1.0
@export_range(0.25, 5, 0.05) var damage: float = 1.0
@export_range(0, 4, 0.05) var shake: float = 1.0
## Screen shake never goes above this (world units). Without it, shakes pile up: a full-charge
## Bomb's blasts and kills added up to ~150. 0: no shake at all.
@export_range(0, 60, 0.5) var shake_max: float = 10.0
@export_range(0, 4, 0.05) var hitstop: float = 1.0
## Specials and blasts shake the screen: throwing a special, every blast (the Bomb and its types,
## the Gjallarhorn, Drill spears, Quake, Seeker drills), fire columns, missiles. Off: none of them shake.
@export var blast_shake: bool = false

@export_group("Surge")
## Surge is out of the game for now: the button only fires supers. On: the rare pink star starts one
## at once (an occasional power-up). Off: the star fills the super's meter.
@export var surge_pickup: bool = false
## How long a Surge lasts.
@export_range(1, 20, 0.5, "suffix:s") var surge_time: float = 6.0
## What fills the super's meter (1 = full): a kill, an ink drop, a hit from close range (within 120).
@export_range(0, 1, 0.005) var surge_fill_kill: float = 0.05
@export_range(0, 1, 0.005) var surge_fill_ink: float = 0.01
@export_range(0, 1, 0.001) var surge_fill_close_hit: float = 0.004
## Weapons without their own surge numbers fire this much faster while surging.
@export_range(1, 10, 0.5) var surge_fire_rate: float = 3.0
## Chance a kill drops the pink star (see surge_pickup).
@export_range(0, 1, 0.005) var surge_drop: float = 0.01

@export_group("Super")
## All of a super's damage × this.
@export_range(0.1, 10, 0.1) var super_damage: float = 3.5
## Each summon level above 1 adds this share of damage.
@export_range(0, 1, 0.01) var super_damage_per_level: float = 0.1
## Everything holds this long as a super fires, and the ink wash flashes this long.
@export_range(0, 0.5, 0.01, "suffix:s") var super_freeze: float = 0.12
@export_range(0, 1, 0.01, "suffix:s") var super_flash: float = 0.15
## Crystal barrage (the default, with no bomb or drill held): crystals in the ring, the gap between
## them, and each one's damage.
@export_range(1, 24, 1) var super_crystals: int = 6
@export_range(0, 0.3, 0.005, "suffix:s") var super_crystal_every: float = 0.035
@export_range(0, 200, 0.5) var super_crystal_damage: float = 7.0
## Its size and how long a crystal lasts at summon level 1, and what each level adds, until
## `super_crystal_level_max`.
@export_range(1, 60, 0.5, "suffix:px") var super_crystal_radius: float = 12.0
@export_range(0, 10, 0.25, "suffix:px") var super_crystal_radius_per_level: float = 1.75
@export_range(0.05, 3, 0.01, "suffix:s") var super_crystal_life: float = 0.3
@export_range(0, 0.5, 0.005, "suffix:s") var super_crystal_life_per_level: float = 0.04
@export_range(1, 30, 1) var super_crystal_level_max: int = 10
## Bombing run: bombs in one pass, at size 1 / size 2 (which makes two passes), and the gap between them.
@export_range(1, 40, 1) var super_bombs: int = 16
@export_range(1, 40, 1) var super_bombs_big: int = 20
@export_range(0.01, 0.5, 0.005, "suffix:s") var super_bomb_every: float = 0.045
## Giant drill: half its height, its speed, and its damage on touching an enemy and every 0.1 s after.
@export_range(10, 200, 1, "suffix:px") var super_drill_radius: float = 60.0
@export_range(100, 3000, 10, "suffix:px/s") var super_drill_speed: float = 900.0
@export_range(0, 100, 0.5) var super_drill_hit: float = 8.0
@export_range(0, 50, 0.5) var super_drill_grind: float = 3.0
## With bombs held too, it leaves an explosion behind every this far.
@export_range(20, 600, 5, "suffix:px") var super_drill_bomb_gap: float = 110.0

@export_group("Drops")
## Kills drop scrap. Off for now (lots of it slowed things down; maybe rarer gems later).
@export var scrap_drops: bool = false

@export_group("Kit")
## Slots: how many kinds of primary and special you carry. Copies stack in a slot.
@export_range(1, 8, 1) var primaries_max: int = 3
@export_range(1, 8, 1) var specials_max: int = 3
## Each extra copy stacked on a primary makes it fire this much faster (0.25 = 25%).
@export_range(0, 2, 0.05) var stack_fire_rate: float = 0.25
## Seconds from the end of a tap to the special slot's full charge.
@export_range(0.2, 3, 0.05, "suffix:s") var charge_time: float = 1.0
## A special press shorter than this is a tap; the charge starts after it.
@export_range(0, 0.5, 0.01, "suffix:s") var charge_tap: float = 0.15
## A right mouse hold that lets go for less than this is still held (a lightly held button bounces
## up for a moment and let a charged special go). The keys and pad let go at once.
@export_range(0, 0.3, 0.01, "suffix:s") var mouse_release_grace: float = 0.08
## How far you can charge: this many charges, and one more at each of these totals of summons held,
## copies included (7 at most).
@export_range(1, 7, 1) var charge_base: int = 3
@export var charge_steps: Array[int] = [3, 6, 9]
## Speed while charging (1 = full speed).
@export_range(0, 1, 0.05) var charge_slow: float = 0.5

@export_group("Sound")
## The player's weapons play the music-based sounds (MW): one primary loop, one special charge and
## release, one Beast hit. Off: each weapon's own fire_*, charge, release and beast_* sounds.
@export var music_weapons: bool = true
## The Fast attack plays the guitar and drum loop while it fires (with music_weapons on). Off: each weapon's own
## fire_* sound, a shot at a time.
@export var music_primary: bool = false
## The fire-rate multiplier (Combat.fire_rate()) at which the primary loop steps up: step 1 from
## the first, step 2 from the second, step 3 from the third (16ths, 16th triplets, 32nds).
@export var music_primary_steps: Array[float] = [1.0, 1.5, 2.2]
## How far the music dips while the primary loop plays.
@export_range(-24, 0, 0.5, "suffix:dB") var music_primary_duck: float = -3.0
## A special's release sound by the charges it lets go: this quiet at 1 charge, full volume at
## `music_release_full_at` charges and over.
@export_range(-30, 0, 0.5, "suffix:dB") var music_release_quiet_db: float = -12.0
@export_range(1, 12, 1) var music_release_full_at: int = 5

@export_group("Waves")
## Wave enemies come in this far outside the camera's view.
@export_range(0, 400, 5, "suffix:px") var wave_margin: float = 80.0
## ...and never closer than this to the player.
@export_range(0, 1500, 10, "suffix:px") var wave_min_distance: float = 420.0
## The tear shows on the screen edge for this long before the enemy comes out.
@export_range(0, 3, 0.05, "suffix:s") var wave_tell: float = 0.6
## A wave enemy off screen this long, and further than wave_recycle_distance from you, is quietly
## removed (no kill, no drops), so its place in the count goes to a fresh one near the view.
## Elites are never recycled. 0: off.
@export_range(0, 30, 0.5, "suffix:s") var wave_recycle_after: float = 5.0
@export_range(0, 4000, 50, "suffix:px") var wave_recycle_distance: float = 900.0


## "Fraction per 60 fps frame" → fraction for this delta, so easing feels the same at any rate.
func ease_step(per_frame: float, delta: float) -> float:
	return 1.0 - pow(1.0 - per_frame, delta * 60.0)
