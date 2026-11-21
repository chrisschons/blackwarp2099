class_name MusicDef
extends Resource
## A room's music (`content/music/<id>.tres`): one loop, and optionally a swell, a second loop of
## the same length that fades in every so often and out again (the wreck loop with its full surge
## version on top). The two play locked together (AudioStreamSynchronized), so the swell crossfades
## with the loop instead of stacking: the swell holds the loop inside it. A room with no music plays
## `DEFAULT`, the general game music.

const DEFAULT: String = "res://content/music/game.tres"

## The loop (an Ogg imported with loop on).
@export var stream: AudioStream
@export_range(-40, 12, 0.5, "suffix:dB") var volume_db: float = 0.0
## In the game key and tempo (D minor, 120 BPM, 4/4, starting on a bar): the primary weapon's loop
## starts and steps in phase with it. Off: the loop plays on its own clock.
@export var in_game_key: bool = false
## Fades in every so often, same length and tempo as `stream`. Empty: the loop alone.
@export var swell: AudioStream
## Seconds between one swell ending and the next starting, picked between these.
@export_range(0, 600, 1, "suffix:s") var gap_min: float = 60.0
@export_range(0, 600, 1, "suffix:s") var gap_max: float = 150.0
## Seconds a swell stays at full, picked between these.
@export_range(0, 300, 1, "suffix:s") var hold_min: float = 16.0
@export_range(0, 300, 1, "suffix:s") var hold_max: float = 48.0
## Seconds to fade in, and again to fade out.
@export_range(0.1, 60, 0.1, "suffix:s") var fade: float = 8.0


static func find_default() -> MusicDef:
	return load(DEFAULT) as MusicDef if ResourceLoader.exists(DEFAULT) else null


## How far the swell is in (0 to 1) `t` seconds after it started: up over `fade`, `hold` at
## full, down over `fade`, then 0.
static func swell_k(t: float, hold: float, fade: float) -> float:
	if t <= 0.0:
		return 0.0
	if t < fade:
		return t / fade
	if t < fade + hold:
		return 1.0
	return clampf(1.0 - (t - fade - hold) / fade, 0.0, 1.0)


## The loop's and the swell's volumes (dB) for a swell `k` in: a linear crossfade, which keeps
## the loop's own sound steady since the swell contains it.
static func mix_db(k: float) -> Vector2:
	return Vector2(linear_to_db(maxf(1.0 - k, 0.0001)), linear_to_db(maxf(k, 0.0001)))


## The whole swell's length: in, hold, out.
static func swell_length(hold: float, fade: float) -> float:
	return fade * 2.0 + hold
