@tool
class_name HeartGluttonBrain
extends HeartBrain
## The Glutton: everything goes round it and down its throat. Glowing ore comes in with the rest: punch it and it
## flies at the heart and bursts the shield a bit more. Any it swallows by itself, it spits back at you.

@export_range(1, 12, 1) var bites: int = 4
@export_range(0.2, 20, 0.1, "suffix:s") var ore_every: float = 2.6
@export_range(1, 12, 1) var ore_most: int = 4
@export_range(5, 100, 1, "suffix:px") var ore_size: float = 30.0
@export_range(100, 3000, 10, "suffix:px/s") var throw_speed: float = 1150.0


func raise(h: Heart, _combat: Combat) -> void:
	h.need = bites + h.round_
	h.state.ore = []
	h.state.next = 0.3
	h.state.gulp = 0.0
	h.state.way = 1.0 if h.round_ % 2 == 0 else -1.0
	h.area.shift(Vector2.ZERO, 0.42, 1.05 * float(h.state.way))


func _live(h: Heart) -> Array:
	return (h.state.get("ore", []) as Array).filter(func(c: Variant) -> bool: return is_instance_valid(c) and not (c as Node).is_queued_for_deletion())


func shield(h: Heart, combat: Combat, delta: float) -> void:
	h.state.gulp = maxf(0.0, float(h.state.gulp) - delta * 2.0)
	var ore: Array = _live(h)
	h.state.next -= delta
	if h.state.next <= 0.0 and ore.size() < ore_most:
		h.state.next = ore_every
		var c: HeartChunk = h.junk.put(h.around(randf() * TAU, randf_range(620.0, 820.0), ore_size + 6.0), ore_size, Vector2.ZERO, true)
		c.ore_punched.connect(_punched.bind(h, c))
		combat.fx.ring(c.position, 70.0, HeartChunk.ORE)
		ore.append(c)
	h.state.ore = ore
	for c: HeartChunk in ore:
		var to: Vector2 = h.position - c.position
		if c.thrown:
			c.linear_velocity = to.normalized() * throw_speed
		if to.length() > h.def.radius + c.size + 16.0:
			continue
		var was: Vector2 = c.position
		var hit: bool = c.thrown
		c.queue_free()
		h.state.gulp = 1.0
		if hit:
			h.bump(was, HeartChunk.ORE)
			h.junk.put(was, 16.0, -to.normalized() * 500.0)
		else:  # swallowed: back it comes
			var at: float = (combat.player.position - h.position).angle()
			for i: int in 9:
				spit(h, Vector2.from_angle(at + (i - 4) * 0.13), shot_speed * 1.3)
			Sfx.play(&"enrage", h.position, 1.5, -4.0)


## Knocked anywhere toward the heart (or just past it) it finds the way; knocked away, it only flies off.
func _punched(dir: Vector2, h: Heart, c: HeartChunk) -> void:
	if not is_instance_valid(h) or h.phase != Heart.Phase.SHIELD:
		return
	c.thrown = homes(dir, h.position - c.position)
	if c.thrown:
		Sfx.play(&"reflect", c.position, 0.8)


static func homes(dir: Vector2, to: Vector2) -> bool:
	return absf(dir.angle_to(to)) < 1.65


func lower(h: Heart, _combat: Combat) -> void:
	for c: HeartChunk in _live(h):
		c.shatter(Vector2.UP)
	h.state.ore = []


func targets(h: Heart) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for c: HeartChunk in _live(h):
		if not c.thrown:
			out.append(c.position)
	return out


## A ring of teeth round the casing, gnashing.
func draw_over(h: Heart, t: float) -> void:
	if h.phase != Heart.Phase.SHIELD:
		return
	var gulp: float = h.state.get("gulp", 0.0)
	var r: float = h.def.radius * 0.93
	var n: int = 18
	for i: int in n:
		var a: float = TAU * i / n + t * 0.25 * float(h.state.get("way", 1.0))
		var d: Vector2 = Vector2.from_angle(a)
		var side: Vector2 = d.orthogonal() * r * PI / n * 0.86
		var long: float = 54.0 + 16.0 * sin(t * 5.0 + i * 2.0) + 60.0 * gulp
		FoeKit.poly(h, [d * r + side, d * (r - long), d * r - side], FoeKit.CREAM, 5.0)
	h.draw_arc(Vector2.ZERO, r + 4.0, 0.0, TAU, 64, FoeKit.INK, 20.0)
	h.draw_arc(Vector2.ZERO, r + 4.0, 0.0, TAU, 64, shot_color, 11.0)


func draw_mark(h: Heart, r: float, t: float) -> void:  # a mouth of its own
	var gape: float = r * (0.16 + 0.05 * sin(t * 4.0))
	var lips: PackedVector2Array = []
	for i: int in 20:
		lips.append(Vector2(cos(TAU * i / 20.0) * r * 0.5, sin(TAU * i / 20.0) * gape + r * 0.08))
	FoeKit.poly(h, lips, FoeKit.INK, 6.0)
	for i: int in 6:
		var x: float = (i - 2.5) * r * 0.15
		h.draw_colored_polygon([Vector2(x - r * 0.06, r * 0.08 - gape * 0.8), Vector2(x + r * 0.06, r * 0.08 - gape * 0.8), Vector2(x, r * 0.08 - gape * 0.05)], FoeKit.CREAM)
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(h, Vector2(s * r * 0.3, -r * 0.32), r * 0.14, ((Combat.current.player.position - h.position) / 300.0))
