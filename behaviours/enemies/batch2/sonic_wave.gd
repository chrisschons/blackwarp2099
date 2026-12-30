class_name SonicWave
extends Node2D
## Sound you can see: a set of thin wobbling arcs, one behind another, spreading from a point. The arcs are
## the danger, once each; terrain stops it, and `holes` in it are quiet. Everything in the second batch that plays,
## sings or thumps does it with these.
##   SonicWave.sing(e, e.position, dir.angle(), 0.5, 420.0, 700.0, e.def.color)

const LINE_GAP: float = 15.0

var way: float = 0.0
## Half its width in radians (PI: all round).
var half: float = 0.5
var speed: float = 420.0
var reach: float = 700.0
var color: Color = Color.WHITE
var lines: int = 3
var thick: float = 6.0
## How far the lines wobble in and out, and how many times across a radian.
var wobble: float = 6.0
var pitch: float = 14.0
var damage: float = 1.0
## Shoves you this fast, away from where it came from.
var push: float = 0.0
## Quiet parts: directions, and how wide each is.
var holes: PackedFloat32Array = []
var hole: float = 0.6
## Instead of hurting: (wave) → void.
var on_hit: Callable
var r: float = 0.0
var _hit: bool = false
var _t: float = 0.0
var _lens: PackedFloat32Array = []
var _from: float = 0.0


## A new wave out of `e` at `at`. `more`: any of the fields above.
static func sing(e: Enemy, at: Vector2, way_: float, half_: float, speed_: float, reach_: float, color_: Color, more: Dictionary = {}) -> SonicWave:
	var w: SonicWave = SonicWave.new()
	w.position = at
	w.way = way_
	w.half = minf(half_, PI)
	w.speed = speed_
	w.reach = reach_
	w.color = color_
	w.z_index = 1
	for key: String in more:
		w.set(key, more[key])
	w._from = w.r
	w._measure(FoeKit.solids_of(e))
	e.get_parent().add_child.call_deferred(w)
	return w


func _rays() -> int:
	return clampi(ceili(half * 2.0 / 0.11), 6, 58)


func _measure(solids: Solids) -> void:
	var n: int = _rays()
	for i: int in n + 1:
		_lens.append(FoeKit.beam_length(solids, position, Vector2.from_angle(way + lerpf(-half, half, float(i) / n)), reach))


## Is direction `a` in one of its quiet parts?
func quiet(a: float) -> bool:
	for h: float in holes:
		if absf(angle_difference(a, h)) < hole * 0.5:
			return true
	return false


## Does it touch a circle at p now?
func reaches(p: Vector2, size: float) -> bool:
	var to: Vector2 = p - position
	var d: float = to.length()
	if d > r + size or d < r - LINE_GAP * (lines - 1) - thick - size:
		return false
	var off: float = angle_difference(way, to.angle())
	if absf(off) > half + size / maxf(d, 1.0) or quiet(to.angle()):
		return false
	var i: int = clampi(roundi((off / half * 0.5 + 0.5) * (_lens.size() - 1)), 0, _lens.size() - 1)
	return _lens[i] >= d - size


func _physics_process(delta: float) -> void:
	var combat: Combat = Combat.current
	if combat == null or Combat.frozen():
		return
	_t += delta
	r += speed * delta
	if r >= reach + LINE_GAP * lines:
		queue_free()
		return
	var p: Player = combat.player
	if not _hit and p.hurt <= 0.0 and not p.dead and reaches(p.position, p.radius()):
		_hit = true
		if on_hit.is_valid():
			on_hit.call(self)
		else:
			var away: Vector2 = (p.position - position).normalized()
			combat.hurt_player(away, damage)
			if push > 0.0:
				p.dash(0.16, away * push)
	Redraw.once(self)


func _draw() -> void:
	var fade: float = clampf((reach - r) / 120.0, 0.0, 1.0)
	var n: int = _lens.size() - 1
	for k: int in lines:
		var rad: float = r - k * LINE_GAP
		if rad <= 4.0 or rad < _from - LINE_GAP:
			continue
		var u: float = 1.0 - float(k) / lines
		var pts: PackedVector2Array = []
		for i: int in n + 1:
			var a: float = way + lerpf(-half, half, float(i) / n)
			if _lens[i] < rad or quiet(a):
				_line(pts, u, fade)
				pts = []
				continue
			for s: int in 2 if i < n else 1:  # (two points a ray: enough for the wobble)
				var b: float = a + s * half / n
				pts.append(Vector2.from_angle(b) * (rad + sin(b * pitch + _t * 26.0 + k * 1.3) * wobble))
		_line(pts, u, fade)


func _line(pts: PackedVector2Array, u: float, fade: float) -> void:
	if pts.size() < 2:
		return
	draw_polyline(pts, Color(FoeKit.INK, fade), thick * u + 5.0)
	draw_polyline(pts, Color(color.lerp(Color.WHITE, 0.55 * u * u), fade), thick * u)
