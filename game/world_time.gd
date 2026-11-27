class_name WorldTime
extends RefCounted
## The world clock (plans/complete/light.md L2). Static, not an autoload: the area you're in steps it each
## frame (Area._process), so it stands still while the game is paused or outside any area. The
## hour (0–24) lives in `Progress.hour`, so it's saved and loaded with the rest. One full day every
## `Tune.day_minutes` real minutes (0: stopped); a `held` area (a town) holds it still. Debug
## builds: [ and ] (ui/debug_hud.gd) step it an hour back and forward.

static var _holder: Object
static var _stepped: int = -1  ## the frame it last moved (one step a frame, whoever calls)


## The hour now, 0–24.
static func hour() -> float:
	return Progress.hour


static func set_hour(h: float) -> void:
	Progress.hour = fposmod(h, 24.0)


## A held area has the clock.
static func held() -> bool:
	return _holder != null and is_instance_valid(_holder)


## `h` after `delta` real seconds at one day per `minutes` real minutes (0: stopped).
static func advance(h: float, delta: float, minutes: float) -> float:
	if minutes <= 0.0:
		return h
	return fposmod(h + delta * 24.0 / (minutes * 60.0), 24.0)


## Moves the clock on by `delta` real seconds, unless a held area has it.
static func step(delta: float) -> void:
	if not held():
		set_hour(advance(hour(), delta, Tune.day_minutes))


## step(), once a frame however many call it.
static func tick(delta: float) -> void:
	var f: int = Engine.get_process_frames()
	if f != _stepped:
		_stepped = f
		step(delta)


## A held area takes the clock: it stops until that area lets go (or is gone).
static func hold(by: Object) -> void:
	_holder = by


static func release(by: Object) -> void:
	if _holder == by:
		_holder = null
