@tool
class_name JellyBrain
extends EnemyBrain
## A big jellyfish: swims in pulses toward you, its tentacles trailing behind (they hurt too), and
## every so often lights up, swells and shocks everything in a circle round it.

const MOST_BEND: float = 0.9

@export_range(1, 8, 1) var tentacles: int = 4
@export_range(1, 8, 1) var joints: int = 4
@export_range(0, 5, 0.05, "suffix:s") var pulse: float = 1.1
@export_group("Shock")
@export_range(0, 20, 0.1, "suffix:s") var every: float = 4.5
@export_range(0, 3, 0.05, "suffix:s") var wind_up: float = 1.0
@export_range(0, 1000, 5, "suffix:px") var reach: float = 150.0


func draw_reach() -> float:
	return reach


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	var near: bool = to.length() < sight and not e.confused()
	var r: float = e.def.radius
	if e.parts.is_empty():
		FoeKit.grow_body(e, tentacles * joints, 1.0, Vector2.UP, r * 0.3, r * 0.3)
	e.fire = e.fire - delta if near or e.fire < wind_up else maxf(e.fire, wind_up + 0.5)
	e.tell = 0.0
	if e.fire < wind_up:
		e.tell = 1.0 - maxf(0.0, e.fire) / wind_up
		Motions.brake(e, 4.0, delta)
		if e.fire <= 0.0:
			e.fire = every
			e.tell = 0.0
			e.state.zap = 0.25
			combat.fx.ring(e.position, reach, e.def.color)
			FoeKit.hurt_line(combat, e.position, e.position + Vector2(1, 0), reach)
			Sfx.play(&"beast_shockwave", e.position)
	else:
		e.state.beat = float(e.state.get("beat", 0.0)) + delta
		if e.state.beat > pulse:
			e.state.beat = 0.0
			var way: Vector2 = to.normalized() if near else (e.home - e.position).limit_length(1.0)
			e.vel += way.rotated(randf_range(-0.5, 0.5)) * speed * 2.4
	e.state.zap = maxf(0.0, float(e.state.get("zap", 0.0)) - delta)
	Motions.separate(e, combat.enemies, r * 4.0, 500.0, delta)
	var pts: PackedVector2Array = e.parts
	for k: int in tentacles:  # each hangs from the bell's rim and drags behind
		var before: Vector2 = e.position + Vector2((k - (tentacles - 1) * 0.5) * r * 0.5, r * 0.35)
		var way: Vector2 = Vector2.DOWN
		for j: int in joints:
			var i: int = k * joints + j
			pts[i] += Vector2(sin(e.clock * 3.0 + k + j) * 22.0, 95.0) * delta
			# (no joint turns more than MOST_BEND from the last, so a sudden swim can't fold them up)
			way = way.rotated(clampf(way.angle_to(pts[i] - before), -MOST_BEND, MOST_BEND))
			pts[i] = before + way * r * 0.55
			before = pts[i]
	e.parts = pts


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var hot: Color = FoeKit.blink(col, e.tell)
	if e.tell > 0.0:
		e.draw_circle(Vector2.ZERO, reach, Color(e.def.color, 0.1 + 0.14 * e.tell))
		e.draw_arc(Vector2.ZERO, reach, 0.0, TAU, 48, Color(e.def.color, 0.4 + 0.5 * e.tell), 3.0)
	if float(e.state.get("zap", 0.0)) > 0.0:
		for i: int in 9:  # bolts
			var a: float = TAU * i / 9.0 + randf() * 0.4
			var mid: Vector2 = Vector2.from_angle(a + randf_range(-0.3, 0.3)) * reach * 0.55
			var bolt: PackedVector2Array = [Vector2.from_angle(a) * r, mid, Vector2.from_angle(a) * reach]
			e.draw_polyline(bolt, FoeKit.INK, 9.0)
			e.draw_polyline(bolt, Color.WHITE, 4.0)
	for k: int in tentacles:
		var line: PackedVector2Array = [Vector2((k - (tentacles - 1) * 0.5) * r * 0.5, r * 0.25)]
		for j: int in joints:
			if k * joints + j < e.parts.size():
				line.append(e.parts[k * joints + j] - e.position)
		if line.size() > 1:
			e.draw_polyline(line, FoeKit.INK, r * 0.36)
			e.draw_polyline(line, hot.darkened(0.2), r * 0.18)
	var beat: float = clampf(float(e.state.get("beat", 0.0)) / pulse, 0.0, 1.0)
	var wide: float = 1.0 + e.tell * 0.25 + 0.14 * sin(beat * PI)
	var bell: PackedVector2Array = []
	for i: int in 13:
		bell.append(Vector2(cos(PI + PI * i / 12.0) * r * wide, sin(PI + PI * i / 12.0) * r * 1.05 / wide + r * 0.25))
	for i: int in 5:  # a scalloped rim
		bell.append(Vector2(lerpf(r * wide, -r * wide, (i + 0.5) / 5.0), r * (0.5 if i % 2 == 0 else 0.3)))
	FoeKit.poly(e, bell, hot, 3.0)
	for i: int in 3:
		e.draw_circle(Vector2((i - 1) * r * 0.45, -r * 0.25), r * 0.13, Color(1, 1, 1, 0.75 + 0.25 * sin(t * 5.0 + i)))
	return true
