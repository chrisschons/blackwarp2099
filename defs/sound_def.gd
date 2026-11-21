class_name SoundDef
extends Resource
## One sound effect (`content/sounds/<id>.tres`). `Sfx.play(id)` plays one of its streams with
## a little pitch jitter, at most `voices_max` at once and no sooner than `gap` after the last.
## Swap the streams for real sounds later; nothing in code names the files.

const DIR: String = "res://content/sounds/"

## Picked at random each play.
@export var streams: Array[AudioStream] = []
@export_range(-40, 12, 0.5, "suffix:dB") var volume_db: float = 0.0
## Each play's pitch is picked between these (1 = as recorded).
@export_range(0.1, 4, 0.01) var pitch_min: float = 1.0
@export_range(0.1, 4, 0.01) var pitch_max: float = 1.0
## How many of this sound can play at once. One more restarts the oldest of them.
@export_range(1, 32, 1) var voices_max: int = 4
## Seconds before it can play again (plays sooner are dropped).
@export_range(0, 2, 0.005, "suffix:s") var gap: float = 0.0
@export_enum("SFX", "UI", "Music") var bus: String = "SFX"
## Heard from where it happens (panned and quieter far away), else flat.
@export var positional: bool = true
## Plays on while held (`Sfx.hold`), e.g. the chainsaw or the special's charge.
@export var loop: bool = false
## Seconds every other sound dips (by Sfx.DUCK_DB) when this one starts, so it cuts through
## (the player's hurt, Surge's end).
@export_range(0, 2, 0.05, "suffix:s") var duck: float = 0.0


static func path_of(id: StringName) -> String:
	return DIR + String(id) + ".tres"


static func find(id: StringName) -> SoundDef:
	var path: String = path_of(id)
	return load(path) as SoundDef if ResourceLoader.exists(path) else null


## A pitch for one play: `pitch` × a random pick between min and max.
func pick_pitch(pitch: float = 1.0) -> float:
	return pitch * randf_range(minf(pitch_min, pitch_max), maxf(pitch_min, pitch_max))
