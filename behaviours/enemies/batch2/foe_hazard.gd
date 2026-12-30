class_name FoeHazard
extends Node2D
## Something an enemy leaves hanging about that hurts to touch: a stinking cloud, a spike of ice, a mine, a patch of thorns.
## Harmless for `arm` seconds (it's drawn growing), then for `life`. A mine goes off when you're near, or at the end.

enum Kind { CLOUD, ICE, MINE, THORNS }

## No more than this many at once: the oldest go.
const MOST: int = 70

static var _all: Array[FoeHazard] = []

var kind: Kind = Kind.CLOUD
var radius: float = 40.0
var arm: float = 0.5
var life: float = 4.0
var color: Color = Color.WHITE
var vel: Vector2 = Vector2.ZERO
var drag: float = 1.5
var _t: float = 0.0
var _seed: float = randf() * 10.0


static func leave(e: Enemy, kind_: Kind, at: Vector2, radius_: float, life_: float, color_: Color, more: Dictionary = {}) -> FoeHazard:
	var h: FoeHazard = FoeHazard.new()
	h.kind = kind_
	h.position = at
	h.radius = radius_
	h.life = life_
	h.color = color_
	for key: String in more:
		h.set(key, more[key])
	h.z_index = -1 if kind_ == Kind.CLOUD else 0
	_all = _all.filter(func(o: Variant) -> bool: return is_instance_valid(o) and not (o as FoeHazard).is_queued_for_deletion())
	if _all.size() >= MOST:
		_all[0].queue_free()
	_all.append(h)
	e.get_parent().add_child.call_deferred(h)
	return h


func _exit_tree() -> void:
	_all.erase(self)


func grown() -> float:
	return clampf(_t / maxf(arm, 0.01), 0.0, 1.0) * clampf((arm + life - _t) / 0.35, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	var combat: Combat = Combat.current
	if combat == null or Combat.frozen():
		return
	_t += delta
	position += vel * delta
	vel *= exp(-drag * delta)
	var to: Vector2 = combat.player.position - position
	var over: bool = _t >= arm + life
	if kind == Kind.MINE:
		if over or (_t > arm and to.length() < radius * 0.62):
			_blow(combat)
			return
	elif over:
		queue_free()
		return
	elif _t > arm and grown() > 0.6 and to.length() < radius * 0.85 + combat.player.radius():
		combat.hurt_player(to.normalized() if to.length() > 0.5 else Vector2.UP)
	Redraw.once(self)


func _blow(combat: Combat) -> void:
	var b: FoeBlast = FoeBlast.new()
	b.position = position
	b.radius = radius
	b.color = color
	b.z_index = 1
	get_parent().add_child.call_deferred(b)
	combat.add_shake(2.0)
	queue_free()


func _draw() -> void:
	var k: float = grown()
	var ready: bool = _t > arm
	match kind:
		Kind.CLOUD:
			for i: int in 7:
				var a: float = _seed + i * 2.4 + _t * 0.4
				var p: Vector2 = Vector2.from_angle(a) * radius * 0.45 * (0.5 + 0.5 * fmod(i * 0.37, 1.0))
				draw_circle(p, radius * 0.55 * k * (1.0 + 0.08 * sin(_t * 3.0 + i)), Color(color.darkened(0.25 if i % 2 == 0 else 0.0), 0.3 if ready else 0.13))
			for i: int in 5:
				var u: float = fmod(_t * 0.5 + i * 0.2, 1.0)
				draw_circle(Vector2(sin(i * 2.6 + _seed) * radius * 0.6, radius * (0.5 - u)), 3.5, Color(color.lightened(0.4), (1.0 - u) * k))
		Kind.ICE, Kind.THORNS:
			var ice: bool = kind == Kind.ICE
			for i: int in 6:
				var a: float = _seed + TAU * i / 6.0
				var d: Vector2 = Vector2.from_angle(a)
				var far: float = radius * k * (1.0 if i % 2 == 0 else 0.68)
				if far > 3.0:
					var s: Vector2 = d.orthogonal() * radius * (0.2 if ice else 0.13)
					var pts: PackedVector2Array = [s, d * far, -s]
					draw_colored_polygon(pts, color if ready else color.darkened(0.35))
					draw_polyline(pts, FoeKit.INK, 4.0)
			draw_circle(Vector2.ZERO, radius * 0.3 * k + 2.0, FoeKit.INK)
			draw_circle(Vector2.ZERO, radius * 0.3 * k, Color.WHITE if ice else color.darkened(0.3))
		Kind.MINE:
			var near: float = 1.0 if ready and fmod(_t * (2.0 + 6.0 * clampf(_t - arm - life + 1.2, 0.0, 1.0)), 1.0) < 0.3 else 0.0
			draw_arc(Vector2.ZERO, radius * 0.62, 0.0, TAU, 28, Color(color, 0.3 if ready else 0.1), 2.0)
			for i: int in 6:
				var d: Vector2 = Vector2.from_angle(_t + TAU * i / 6.0)
				draw_line(d * 9.0, d * 20.0, FoeKit.INK, 7.0)
			draw_circle(Vector2.ZERO, 15.0, FoeKit.INK)
			draw_circle(Vector2.ZERO, 11.5, color.darkened(0.3))
			draw_circle(Vector2.ZERO, 5.0, Color.WHITE if near > 0.0 else color)
