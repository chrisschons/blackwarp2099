@tool
class_name HeartBlackSunBrain
extends HeartBrain
## The Black Sun: it eats light, and everything falls into it. Carry embers round it to the cold lamps on the
## other side. An ember is heavy: the sun drags you harder while you have one. Get hit and you drop it,
## and the sun has it if you don't catch it again first.

@export_range(1, 8, 1) var lamps: int = 3
@export_range(100, 1500, 10, "suffix:px") var far: float = 760.0
## The pull on you with an ember, as a multiple.
@export_range(1, 6, 0.1) var heavy: float = 2.0
@export_range(20, 200, 5, "suffix:px") var lamp_reach: float = 86.0

const FIRE: Color = Color("#ffb43c")
enum Ember { WAITING, CARRIED, FALLING, GONE }


func raise(h: Heart, _combat: Combat) -> void:
	h.need = lamps + h.round_
	h.state.from = randf() * TAU
	h.state.lit = []
	for i: int in h.need:
		h.state.lit.append(false)
	h.area.shift(Vector2.ZERO, 0.8 + 0.15 * h.round_)
	_new_ember(h)


func lamp(h: Heart, i: int) -> Vector2:
	return h.around(float(h.state.from) + TAU * i / h.need, far, 70.0)


## A new one, over the sun from the next cold lamp.
func _new_ember(h: Heart) -> void:
	h.state.ember = Ember.GONE
	for i: int in h.need:
		if not h.state.lit[i]:
			h.state.at = h.around(float(h.state.from) + TAU * i / h.need + PI + randf_range(-0.4, 0.4), far * 0.95, 40.0)
			h.state.ember = Ember.WAITING
			h.state.vel = Vector2.ZERO
			Combat.current.fx.ring(h.state.at, 90.0, FIRE)
			return


func shield(h: Heart, combat: Combat, delta: float) -> void:
	var p: Player = combat.player
	h.area.player_load = heavy if h.state.ember == Ember.CARRIED else 1.0
	match int(h.state.ember):
		Ember.WAITING, Ember.FALLING:
			if h.state.ember == Ember.FALLING:
				h.state.vel += h.area.gravity_at(h.state.at) * 0.28 * delta
				h.state.at += (h.state.vel as Vector2) * delta
				if (h.state.at as Vector2).distance_to(h.position) < h.def.radius + 10.0:  # gone
					combat.fx.ring(h.position, h.def.radius * 1.3, FIRE)
					Sfx.play(&"enrage", h.position, 1.4, -4.0)
					h.wave(420.0, 2, 1.0)
					_new_ember(h)
					return
			if p.position.distance_to(h.state.at) < 46.0 and p.hurt < 0.6:
				h.state.ember = Ember.CARRIED
				combat.fx.sparks(p.position, FIRE, 16, 1.4)
				Sfx.play(&"charge", p.position, 1.2)
		Ember.CARRIED:
			h.state.at = (h.state.at as Vector2).lerp(p.position + Vector2(0, -34), 1.0 - exp(-12.0 * delta))
			if p.hurt > 0.9:  # knocked out of your hands
				h.state.ember = Ember.FALLING
				h.state.vel = (p.position - h.position).normalized() * 260.0
				return
			for i: int in h.need:
				if not h.state.lit[i] and p.position.distance_to(lamp(h, i)) < lamp_reach:
					h.state.lit[i] = true
					h.bump(lamp(h, i), FIRE)
					_new_ember(h)
					return


func lower(h: Heart, _combat: Combat) -> void:
	h.area.player_load = 1.0
	h.state.ember = Ember.GONE


func targets(h: Heart) -> PackedVector2Array:
	var out: PackedVector2Array = []
	if h.state.get("ember", Ember.GONE) == Ember.CARRIED:
		for i: int in h.need:
			if not h.state.lit[i]:
				out.append(lamp(h, i))
	elif h.state.get("ember", Ember.GONE) != Ember.GONE:
		out.append(h.state.at)
	return out


static func _flame(h: Heart, at: Vector2, r: float, t: float) -> void:
	for k: Array in [[1.0, FIRE.darkened(0.15)], [0.66, Color("#ffe36a")], [0.34, Color.WHITE]]:
		var s: float = r * float(k[0])
		var pts: PackedVector2Array = []
		for i: int in 14:
			var a: float = TAU * i / 14.0
			var up: float = maxf(0.0, -sin(a))
			pts.append(at + Vector2(cos(a) * s * (1.0 - 0.35 * up), sin(a) * s * (1.0 + up * (0.7 + 0.25 * sin(t * 13.0 + i)))))
		if float(k[0]) == 1.0:
			FoeKit.poly(h, pts, k[1], 6.0)
		else:
			h.draw_colored_polygon(pts, k[1])


func draw_way(h: Heart, t: float) -> void:
	var dark: float = h.bubble  # its corona, all black tongues, while it's shut
	if dark > 0.01:
		var pts: PackedVector2Array = []
		for i: int in 72:
			var a: float = TAU * i / 72.0
			var long: float = 60.0 + 46.0 * sin(a * 6.0 + t * 1.7) + 30.0 * sin(a * 11.0 - t * 2.6)
			pts.append(Vector2.from_angle(a) * (h.def.radius + long * dark))
		h.draw_colored_polygon(pts, Color("#0b0a12"))
		pts.append(pts[0])
		h.draw_polyline(pts, shot_color, 5.0)
	if h.phase != Heart.Phase.SHIELD or not h.state.has("lit"):
		return
	for i: int in h.need:
		var p: Vector2 = lamp(h, i) - h.position
		var lit: bool = h.state.lit[i]
		if lit:  # light on it: it shrinks from this
			var d: Vector2 = -p.normalized()
			var n: Vector2 = d.orthogonal()
			var end: Vector2 = p.normalized() * h.def.radius
			h.draw_colored_polygon([p + n * 16.0, end + n * 95.0, end - n * 95.0, p - n * 16.0], Color(FIRE, 0.28 + 0.06 * sin(t * 5.0)))
			h.draw_circle(p, 110.0, Color(FIRE, 0.18))
		FoeKit.poly(h, [p + Vector2(-52, 6), p + Vector2(52, 6), p + Vector2(34, 46), p + Vector2(-34, 46)], plate_color.lightened(0.25), 6.0)
		FoeKit.poly(h, [p + Vector2(-12, 46), p + Vector2(12, 46), p + Vector2(24, 82), p + Vector2(-24, 82)], plate_color.lightened(0.1), 6.0)
		if lit:
			_flame(h, p + Vector2(0, -20), 34.0, t + i)
		elif h.state.ember == Ember.CARRIED:
			h.draw_arc(p, lamp_reach + 6.0 * sin(t * 7.0), 0.0, TAU, 40, FIRE, 6.0)


func draw_over(h: Heart, t: float) -> void:
	if h.phase != Heart.Phase.SHIELD or h.state.get("ember", Ember.GONE) == Ember.GONE:
		return
	var p: Vector2 = (h.state.at as Vector2) - h.position
	h.draw_circle(p, 78.0 + 8.0 * sin(t * 6.0), Color(FIRE, 0.2))
	_flame(h, p, 26.0, t)


func draw_mark(h: Heart, r: float, t: float) -> void:
	FoeKit.disc(h, Vector2.ZERO, r * 0.36, FoeKit.INK, 5.0)
	h.draw_arc(Vector2.ZERO, r * 0.36, 0.0, TAU, 40, FIRE, 6.0)
	for i: int in 9:
		var d: Vector2 = Vector2.from_angle(TAU * i / 9.0 + t * 0.3)
		h.draw_line(d * r * 0.42, d * r * 0.56, FIRE, 6.0)
