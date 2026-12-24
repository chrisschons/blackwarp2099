class_name WorldWeather
extends RefCounted
## The world's weather (plans/rain.md RN3). Static, like WorldTime: the area you're in steps it each
## frame (Area._process), so it stands still while paused. Its state lives in `Progress.weather`
## (saved with the rest): { "id": the WeatherDef's path ("" in a dry spell), "t": seconds into it,
## "dry": seconds of dry spell left, "wet": how wet things are (0–1) }. The schedule (content/weather/schedule.tres) picks what comes
## next. An area shows rain() × its `rain_exposure`, unless it overrides (Area.rain_now).
## Debug builds (ui/debug_hud.gd): 4 / 5 set the rain by hand, 6 / 7 the wind, 0 both back to the
## weather, 9 the next weather now, 8 skip a phase, Shift+8 toggles 10× weather speed.

const SCHEDULE: String = "res://content/weather/schedule.tres"

## How fast weather time runs (the debug key's 10×).
static var speed: float = 1.0
## The rain set by hand (debug), -1: follow the weather.
static var debug_rain: float = -1.0
## The wind set by hand (debug keys 6 / 7; -1: the weather's, or the hand-set rain's).
static var debug_wind: float = -1.0
static var _stepped: int = -1
static var _defs: Dictionary = {}  ## path → WeatherDef
static var _schedule: WeatherSchedule


static func state() -> Dictionary:
	return Progress.weather


static func schedule() -> WeatherSchedule:
	if _schedule == null and ResourceLoader.exists(SCHEDULE):
		_schedule = load(SCHEDULE) as WeatherSchedule
	return _schedule


static func def_of(id: String) -> WeatherDef:
	if id == "":
		return null
	if not _defs.has(id):
		_defs[id] = load(id) as WeatherDef if ResourceLoader.exists(id) else null
	return _defs[id]


## The weather now (null: a dry spell).
static func current() -> WeatherDef:
	return def_of(str(state().get("id", "")))


static func elapsed() -> float:
	return float(state().get("t", 0.0))


## The rain in a state (0–1).
static func rain_of(s: Dictionary) -> float:
	var w: WeatherDef = def_of(str(s.get("id", "")))
	return WeatherDef.rain_at(w, float(s.get("t", 0.0))) if w != null else 0.0


static func rain() -> float:
	return debug_rain if debug_rain >= 0.0 else rain_of(state())


## The sky's cloud cover now (0–1; plans/sky.md SK4).
static func cloud_cover() -> float:
	if debug_rain >= 0.0:
		return debug_rain
	var w: WeatherDef = current()
	return WeatherDef.cloud_cover_at(w, elapsed()) if w != null else 0.0


## The storm's wind now (0–1).
static func wind_level() -> float:
	if debug_wind >= 0.0:
		return debug_wind
	if debug_rain >= 0.0:
		return debug_rain
	var w: WeatherDef = current()
	return WeatherDef.wind_level_at(w, elapsed()) if w != null else 0.0


## How wet things are (0–1): rises while it rains, dries off over a few minutes after.
static func wet() -> float:
	return float(state().get("wet", 0.0))


## Wetness `delta` seconds on: toward the rain's soak level (moderate rain soaks fully) over
## `soak_minutes`, back down over `dry_minutes` once the rain is lighter than that.
static func wet_step(w: float, rain: float, delta: float, soak_minutes: float, dry_minutes: float) -> float:
	var target: float = clampf(rain * 3.0, 0.0, 1.0)
	if target > w:
		return minf(target, w + delta / maxf(soak_minutes * 60.0, 0.01))
	return maxf(target, w - delta / maxf(dry_minutes * 60.0, 0.01))


static func size_bias() -> float:
	var w: WeatherDef = current()
	return WeatherDef.size_bias_at(w, elapsed()) if w != null and debug_rain < 0.0 else 0.0


## A state `delta` seconds on: the weather runs to its end, then a dry spell (its length from
## `rolls[0]`), then the next weather (picked by `rolls[1]`). A dry spell only counts down while no
## weather is running, so a weather never starts during another.
static func advance(s: Dictionary, delta: float, sched: WeatherSchedule, rolls: Array[float]) -> Dictionary:
	var out: Dictionary = { "id": str(s.get("id", "")), "t": float(s.get("t", 0.0)), "dry": float(s.get("dry", -1.0)) }
	var w: WeatherDef = def_of(out.id)
	if w != null:
		out.t += delta
		if out.t >= WeatherDef.length(w):
			out.id = ""
			out.t = 0.0
			out.dry = sched.dry_for(rolls[0]) if sched != null else 600.0
		return out
	if out.dry < 0.0:  # a new game: start with a dry spell
		out.dry = sched.dry_for(rolls[0]) if sched != null else 600.0
	out.dry -= delta
	if out.dry <= 0.0 and sched != null:
		var next: WeatherDef = sched.pick(rolls[1])
		if next != null:
			out.id = next.resource_path
			out.t = 0.0
			out.dry = 0.0
	return out


static func step(delta: float) -> void:
	var s: Dictionary = advance(state(), delta * speed, schedule(), [randf(), randf()] as Array[float])
	var d: WeatherDef = def_of(str(s.id)) if s.id != "" else RainLook.DEFAULT
	s.wet = wet_step(wet(), rain(), delta * speed, d.soak_minutes, d.dry_minutes)
	Progress.weather = s


## step(), once a frame however many call it.
static func tick(delta: float) -> void:
	var f: int = Engine.get_process_frames()
	if f != _stepped:
		_stepped = f
		step(delta)


## Start `w` now (from its beginning).
static func start(w: WeatherDef) -> void:
	Progress.weather = { "id": w.resource_path if w != null else "", "t": 0.0, "dry": 0.0, "wet": wet() }


## Debug: end the dry spell (or the weather) and start the next weather now.
static func next_now() -> void:
	var s: WeatherSchedule = schedule()
	start(s.pick(randf()) if s != null else null)


## Debug: on to the next phase.
static func skip_phase() -> void:
	var w: WeatherDef = current()
	if w != null:
		var s: Dictionary = state().duplicate()
		s.t = WeatherDef.phase_end(w, elapsed()) + 0.01
		Progress.weather = s


## The HUD's line.
static func describe() -> String:
	var w: WeatherDef = current()
	var head: String
	if w == null:
		head = "dry %d:%02d left" % [int(float(state().get("dry", 0.0))) / 60, int(float(state().get("dry", 0.0))) % 60]
	else:
		var t: float = elapsed()
		head = "%s (%s) %d:%02d / %d:%02d" % [w.resource_path.get_file().get_basename(), WeatherDef.phase_name(w, t),
			int(t) / 60, int(t) % 60, int(WeatherDef.length(w)) / 60, int(WeatherDef.length(w)) % 60]
	return "weather %s   rain %.2f  wet %.2f%s%s" % [head, rain(), wet(), "  (by hand)" if debug_rain >= 0.0 else "",
		"  ×%d" % roundi(speed) if speed != 1.0 else ""]
