class_name MusicDef
extends Resource
## A room's music (`content/music/<id>.tres`): one loop, and optionally swells: other tracks, one of
## which (picked at random, not the last one twice) kicks in every so often from its start,
## crossfading over the loop, holds, and fades back out (the general game music's party breaks).
## The loop keeps running underneath, so it comes back where it would have been. A room with no
## music plays `DEFAULT`, the general game music.

const DEFAULT: String = "res://content/music/game.tres"

## The loop (an Ogg imported with loop on).
@export var stream: AudioStream
@export_range(-40, 12, 0.5, "suffix:dB") var volume_db: float = 0.0
## A track that plays first, on its own (e.g. the general game music's base loop); the loop
## starts `intro_time` seconds in and crossfades over it in `intro_fade`. Empty: the loop at once.
@export var intro: AudioStream
@export_range(0, 120, 0.5, "suffix:s") var intro_time: float = 4.0
@export_range(0.1, 30, 0.1, "suffix:s") var intro_fade: float = 4.0
## In the game key and tempo (D minor, 120 BPM, 4/4, starting on a bar): the primary weapon's loop
## starts and steps in phase with it. Off: the loop plays on its own clock.
@export var in_game_key: bool = false
## Tracks that kick in every so often (each loops if the hold outlasts it). Empty: the loop alone.
@export var swells: Array[AudioStream] = []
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


## How far the loop has crossfaded over the intro (0 to 1) `t` seconds after entering: 0 until
## `time`, then up over `fade`.
static func intro_k(t: float, time: float, fade: float) -> float:
	return clampf((t - time) / maxf(fade, 0.001), 0.0, 1.0)


## The loop's and the swell's volumes (dB) for a swell `k` in: an equal-power crossfade (two
## different tracks, so their powers add up to one, not their amplitudes).
static func mix_db(k: float) -> Vector2:
	var a: float = clampf(k, 0.0, 1.0) * PI * 0.5
	return Vector2(linear_to_db(maxf(cos(a), 0.0001)), linear_to_db(maxf(sin(a), 0.0001)))


## Which swell plays next out of `count`, given the `last` one (-1 for none) and a random `roll`
## in [0, 1): any but the last, so the same track never plays twice in a row.
static func pick_swell(count: int, last: int, roll: float) -> int:
	if count <= 0:
		return -1
	if count == 1 or last < 0 or last >= count:
		return mini(int(roll * count), count - 1)
	var i: int = mini(int(roll * (count - 1)), count - 2)
	return i + 1 if i >= last else i


## The whole swell's length: in, hold, out.
static func swell_length(hold: float, fade: float) -> float:
	return fade * 2.0 + hold
