class_name PlayerWebs
extends Node2D
## Webs on the player. Each slows them, and they stack (the Weaver's); a cocoon holds them where they are for a
## moment (the Moth Queen's larvae). It keeps count, and draws them over the rider.

## Each web leaves this much of your speed; never less than LEAST however many.
const EACH: float = 0.72
const LEAST: float = 0.25
## You can't be stuck again this long after getting loose.
const LOOSE: float = 1.2
const SILK: Color = Color("#f1ecff")

var _webs: Dictionary = {}  ## what's holding you → seconds left
var _stuck: float = 0.0
var _loose: float = 0.0
var _next: int = 0


func _init() -> void:
	z_index = 1


## Held by `key` for this long. The same key again only holds longer; another one slows you more.
func hold(key: Variant, seconds: float) -> void:
	_webs[key] = maxf(float(_webs.get(key, 0.0)), seconds)
	queue_redraw()


## One more web stuck on you.
func add(seconds: float) -> void:
	_next += 1
	hold("web %d" % _next, seconds)


## Can't move at all for this long. False: you've only just got loose.
func cocoon(seconds: float) -> bool:
	if _loose > 0.0 or _stuck > 0.0:
		return false
	_stuck = seconds
	queue_redraw()
	return true


func clear() -> void:
	_webs.clear()
	_stuck = 0.0
	_loose = 0.0
	queue_redraw()


func count() -> int:
	return _webs.size()


func stuck() -> bool:
	return _stuck > 0.0


## Your speed under n webs, as a share of what it was.
static func speed_under(n: int) -> float:
	return maxf(LEAST, pow(EACH, n))


func speed() -> float:
	return 0.0 if stuck() else speed_under(count())


## One step (the player calls it).
func step(delta: float) -> void:
	_loose = maxf(0.0, _loose - delta)
	if _stuck > 0.0:
		_stuck -= delta
		if _stuck <= 0.0:
			_stuck = 0.0
			_loose = LOOSE
			if Combat.current != null:
				Combat.current.fx.sparks(global_position, SILK, 12, 1.0)
		queue_redraw()
	if _webs.is_empty():
		return
	for key: Variant in _webs.keys():
		_webs[key] -= delta
		if _webs[key] <= 0.0:
			_webs.erase(key)
	queue_redraw()


func _draw() -> void:
	var n: int = mini(count(), 6)
	var r: float = 34.0
	for i: int in n * 2:  # strands across you, more with more webs
		var a: float = i * 1.17 + 0.4
		var d: Vector2 = Vector2.from_angle(a)
		var off: Vector2 = d.orthogonal() * r * (fmod(i * 0.61, 1.0) - 0.5) * 1.1
		var bow: Vector2 = d.orthogonal() * 7.0 * (1.0 if i % 2 == 0 else -1.0)
		var line: PackedVector2Array = [off - d * r, off + bow, off + d * r]
		draw_polyline(line, FoeKit.INK, 5.0)
		draw_polyline(line, SILK, 2.0)
	if not stuck():
		return
	var shake: Vector2 = Vector2(sin(_stuck * 55.0), 0.0) * (3.0 if _stuck < 0.5 else 1.0)
	var pts: PackedVector2Array = []
	for i: int in 17:
		var a: float = TAU * i / 16.0
		pts.append(shake + Vector2(cos(a) * r * 1.05, sin(a) * r * 1.3) * (1.0 + 0.06 * (i % 2)))
	draw_colored_polygon(pts.slice(0, 16), Color(SILK, 0.4))
	draw_polyline(pts, FoeKit.INK, 6.0)
	draw_polyline(pts, SILK, 3.0)
	for i: int in 5:  # wound round and round
		var y: float = (i - 2) * r * 0.45
		var w: float = r * sqrt(maxf(0.0, 1.0 - pow(y / (r * 1.3), 2.0)))
		draw_polyline([shake + Vector2(-w, y + 6.0), shake + Vector2(0, y - 5.0), shake + Vector2(w, y + 2.0)], SILK, 3.0)
