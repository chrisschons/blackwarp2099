@tool
class_name HeartBoilerBrain
extends HeartBrain
## The Boiler: pistons ride round the casing, pumping shots out. Shoot them all off. Each one that goes, the whole
## chamber lurches over: down is now the way it blew.

@export_range(1, 12, 1) var pistons: int = 4
@export_range(0.001, 1, 0.005) var piston_health: float = 0.045
@export_range(0, 3, 0.01) var spin: float = 0.22
## Every piston pumps this often.
@export_range(0.2, 20, 0.1, "suffix:s") var pump_every: float = 2.6


func raise(h: Heart, _combat: Combat) -> void:
	h.need = pistons + h.round_
	h.state.ride = 0.0
	h.state.pumped = []
	h.state.riders = []
	for i: int in h.need:
		h.state.pumped.append(0)
		h.state.riders.append(h.piece(_at(h, i), 50.0, h.max_hp * piston_health, Callable(), _off.bind(h, i)))
	h.area.shift(Vector2(0, 0.9))


func _angle(h: Heart, i: int) -> float:
	return float(h.state.ride) + TAU * i / h.need


func _at(h: Heart, i: int, out: float = 0.0) -> Vector2:
	return h.position + Vector2.from_angle(_angle(h, i)) * (shell_at(h.round_) + 82.0 + out)


## How far piston i is out now, 0 to 1: a slow draw in, then a slam.
func _stroke(h: Heart, i: int) -> float:
	var x: float = fposmod(h.age / pump_every + float(i) / h.need, 1.0)
	return 1.0 - x / 0.8 if x < 0.8 else (x - 0.8) / 0.2


func shield(h: Heart, combat: Combat, delta: float) -> void:
	h.state.ride += spin * (1.0 + 0.35 * h.round_) * delta
	for i: int in h.state.riders.size():
		var p: Variant = h.state.riders[i]
		if not Heart.whole(p):
			continue
		(p as EnemyPart).position = _at(h, i, 42.0 * _stroke(h, i))
		var beat: int = floori(h.age / pump_every + float(i) / h.need)
		if h.age > 1.0 and beat > int(h.state.pumped[i]):
			var d: Vector2 = Vector2.from_angle(_angle(h, i))
			for s: float in [-0.12, 0.0, 0.12]:
				combat.bullets.add(_mine(h, shot), (p as EnemyPart).position + d * 40.0, d.rotated(s) * shot_speed * 1.1, null, null, true)
			combat.fx.sparks((p as EnemyPart).position + d * 40.0, shot_color, 5, 0.8)
			Sfx.play(&"enemy_shot", (p as EnemyPart).position, 0.7)
		h.state.pumped[i] = beat


func _off(part: EnemyPart, h: Heart, i: int) -> void:
	if not is_instance_valid(h) or h.phase != Heart.Phase.SHIELD:
		return
	var d: Vector2 = Vector2.from_angle(_angle(h, i))
	h.junk.put(part.position, 34.0, d * 520.0)
	h.junk.put(part.position + d * 20.0, 20.0, d.rotated(0.7) * 600.0)
	h.bump(part.position, shot_color)
	h.area.shift(square(d) * 1.25)


## The nearest of up, down, left and right.
static func square(d: Vector2) -> Vector2:
	return Vector2(signf(d.x), 0.0) if absf(d.x) > absf(d.y) else Vector2(0.0, signf(d.y))


func draw_way(h: Heart, _t: float) -> void:
	if h.phase != Heart.Phase.SHIELD:
		return
	for i: int in h.state.riders.size():
		var p: Variant = h.state.riders[i]
		if not Heart.whole(p):
			continue
		var d: Vector2 = Vector2.from_angle(_angle(h, i))
		var n: Vector2 = d.orthogonal()
		var at: Vector2 = (p as EnemyPart).position - h.position
		var base: Vector2 = d * h.def.radius * 0.8
		var c: Color = Color.WHITE if (p as EnemyPart).flash > 0.0 else plate_color.lightened(0.28)
		h.draw_line(base, at, FoeKit.INK, 40.0)
		h.draw_line(base, at, Color("#c9c3b4"), 28.0)
		h.draw_line(base + n * 7.0, at + n * 7.0, Color.WHITE, 5.0)
		FoeKit.poly(h, [at - d * 30.0 - n * 40.0, at + d * 26.0 - n * 40.0, at + d * 42.0 - n * 24.0, at + d * 42.0 + n * 24.0, at + d * 26.0 + n * 40.0, at - d * 30.0 + n * 40.0], c, 5.0)
		h.draw_line(at - n * 38.0, at + n * 38.0, FoeKit.INK, 5.0)
		FoeKit.disc(h, at + d * 20.0, 12.0, shot_color.lerp(Color.WHITE, 1.0 - _stroke(h, i)), 4.0)
		var k: float = clampf((p as EnemyPart).hp / (p as EnemyPart).max_hp, 0.0, 1.0)
		h.draw_line(at - d * 16.0 - n * 28.0, at - d * 16.0 + n * (56.0 * k - 28.0), shot_color, 6.0)


func draw_mark(h: Heart, r: float, t: float) -> void:  # a fire door
	FoeKit.disc(h, Vector2.ZERO, r * 0.36, FoeKit.INK, 4.0)
	h.draw_circle(Vector2.ZERO, r * (0.27 + 0.02 * sin(t * 13.0)), shot_color)
	h.draw_circle(Vector2(0, r * 0.06), r * 0.15, Color("#ffe9a8"))
	for i: int in 4:
		var x: float = (i - 1.5) * r * 0.16
		h.draw_line(Vector2(x, -r * 0.3), Vector2(x, r * 0.3), FoeKit.INK, 6.0)
