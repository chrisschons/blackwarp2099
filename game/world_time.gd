class_name WorldTime
extends RefCounted
## The world clock (plans/complete/light.md L2). Static, not an autoload: the area you're in steps it each
## frame (Area._process), so it stands still while the game is paused or outside any area. The
## hour (0–24) lives in `Progress.hour`, so it's saved and loaded with the rest. One full day every
## `Tune.day_minutes` real minutes (0: stopped) × `speed`; a `held` area (a town) holds it still.
## Debug builds: 1 / 2 / 3 hold a time preset; 0 resumes the saved clock.

## × the clock's pace (0 stops it).
static var speed: float = 1.0
## The supported clock speeds.
const SPEEDS: Array[float] = [0.0, 0.5, 1.0, 2.0, 4.0, 8.0, 16.0, 32.0, 64.0]

## The session's fixed preview hour. A negative value follows the saved clock.
static var debug_hour: float = -1.0

static var _holder: Object
static var _stepped: int = -1  ## the frame it last moved (one step a frame, whoever calls)


## The hour now, 0–24.
static func hour() -> float:
	return debug_hour if debug_hour >= 0.0 else Progress.hour


static func set_hour(h: float) -> void:
	Progress.hour = fposmod(h, 24.0)


## Days gone by (Progress.day).
static func day() -> int:
	return Progress.day


## The hour and days as one running number of hours (stars wheel by it without a jump at midnight).
static func hours_total() -> float:
	return float(Progress.day) * 24.0 + hour()


## The clock goes forward to hour `h` (resting): past midnight is the next day.
static func forward_to(h: float) -> void:
	var now: float = Progress.hour
	h = fposmod(h, 24.0)
	if h < now:
		Progress.day += 1
	set_hour(h)


## The days `h` → `next` adds (the clock only goes forward: a smaller hour is the next day).
static func days_passed(h: float, next: float) -> int:
	return 1 if next < h else 0


## The pace one step slower (`dir` -1) or faster (+1) from `now` in SPEEDS (the nearest one first).
static func stepped_speed(now: float, dir: int) -> float:
	var at: int = 0
	for i: int in SPEEDS.size():
		if absf(SPEEDS[i] - now) < absf(SPEEDS[at] - now):
			at = i
	return SPEEDS[clampi(at + dir, 0, SPEEDS.size() - 1)]


## A held area has the clock.
static func held() -> bool:
	return _holder != null and is_instance_valid(_holder)


## `h` after `delta` real seconds at one day per `minutes` real minutes (0: stopped).
static func advance(h: float, delta: float, minutes: float) -> float:
	if minutes <= 0.0:
		return h
	return fposmod(h + delta * 24.0 / (minutes * 60.0), 24.0)


## Moves the clock on by `delta` real seconds, unless a held area or debug preset has it.
static func step(delta: float) -> void:
	if not held() and debug_hour < 0.0:
		var h: float = Progress.hour
		var next: float = advance(h, delta * speed, Tune.day_minutes)
		Progress.day += days_passed(h, next)
		set_hour(next)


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
