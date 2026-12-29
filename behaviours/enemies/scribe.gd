@tool
class_name ScribeBrain
extends EnemyBrain
## An inkpot with a quill, in a shield all round. It writes a line everywhere you fly, a moment behind
## you; then the line goes off from its start to its end. Keep moving, and don't fly back over it.
## A Beast attack breaks the shield.

@export_range(0, 5, 0.1, "suffix:s") var stun: float = 1.8
@export_range(0, 2000, 10, "suffix:px") var keep: float = 460.0
@export_group("Line")
@export_range(0, 20, 0.1, "suffix:s") var every: float = 2.4
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 0.7
## Writes for this long…
@export_range(0, 10, 0.1, "suffix:s") var writes: float = 2.6
## …this far behind you.
@export_range(0, 3, 0.05, "suffix:s") var behind: float = 0.4
## From the last of it written to the first going off.
@export_range(0, 5, 0.05, "suffix:s") var dries: float = 0.35
## The whole line goes off in this long.
@export_range(0.05, 5, 0.05, "suffix:s") var runs: float = 0.7
## Each bit of it burns this long.
@export_range(0.05, 5, 0.05, "suffix:s") var burns: float = 0.4
## Half its width as it burns.
@export_range(1, 100, 1, "suffix:px") var width: float = 17.0
const EVERY_PX: float = 14.0


func guard(e: Enemy, dmg: float, n: Vector2, source: HitSource, _status: bool) -> float:
	return FoeKit.shielded(e, dmg, n, source, stun)


func draw_reach() -> float:
	return 1400.0


## Which of a line's n points are burning, `t` after it started to go off: x to y (not y itself).
static func burning(n: int, t: float, all_in: float, each: float) -> Vector2i:
	var per: float = all_in / maxf(1.0, n)
	return Vector2i(clampi(floori((t - each) / per) + 1, 0, n), clampi(floori(t / per) + 1, 0, n))


func think(e: Enemy, combat: Combat, delta: float) -> void:
	_line(e, combat, delta)
	var to: Vector2 = combat.player.position - e.position
	e.aim = to.normalized()
	if FoeKit.stunned(e, delta):
		Motions.brake(e, 6.0, delta)
		e.tell = 0.0
		e.state.erase("line")  # (and the line with it)
		e.fire = wind_up + 0.6
		return
	var near: bool = to.length() < sight and not e.confused()
	if not e.state.has("line"):
		if near or e.tell > 0.0:
			e.fire -= delta
			if e.fire < wind_up:
				e.tell = clampf(1.0 - e.fire / wind_up, 0.001, 1.0)
			if e.fire <= 0.0:
				e.tell = 0.0
				e.fire = every
				e.state.line = PackedVector2Array()
				e.state.seen = []
				e.state.line_t = 0.0
				Sfx.play(&"enemy_shot", e.position)
		else:
			e.fire = maxf(e.fire, wind_up)
	if near:
		Motions.keep_distance(e, to, keep, speed, 2.5, 1.0, delta)
	else:
		Motions.go_home(e, speed, 2.0, delta)
	e.vel += Vector2(0, cos(e.clock * 2.4)) * 60.0 * delta
	Motions.separate(e, combat.enemies, e.def.radius * 5.0, 700.0, delta)
	Motions.cap(e, speed, 1.0)


func _line(e: Enemy, combat: Combat, delta: float) -> void:
	if not e.state.has("line"):
		return
	var was: float = e.state.line_t
	e.state.line_t = was + delta
	var t: float = e.state.line_t
	var line: PackedVector2Array = e.state.line
	if t < writes + behind:
		var seen: Array = e.state.seen  # where you've been, [when, where]
		seen.append([t, combat.player.position])
		while not seen.is_empty() and seen[0][0] <= t - behind:
			var p: Vector2 = seen.pop_front()[1]
			e.state.nib = p
			if line.is_empty() or line[-1].distance_to(p) >= EVERY_PX:
				line.append(p)
		e.state.line = line
		return
	var off: float = t - writes - behind - dries
	if off < 0.0:
		return
	if was < writes + behind + dries:
		combat.add_shake(4.0)
		Sfx.play(&"release_full", line[0] if not line.is_empty() else e.position)
	var on: Vector2i = burning(line.size(), off, runs, burns)
	for i: int in range(on.x, on.y):
		var b: Vector2 = line[mini(i + 1, line.size() - 1)]
		if b.distance_to(line[i]) > 200.0:
			b = line[i]
		if FoeKit.hurt_line(combat, line[i], b, width * 0.8):
			break
	if off >= runs + burns:
		e.state.erase("line")


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var writing: bool = false
	if e.state.has("line"):
		writing = float(e.state.line_t) < writes + behind
		_draw_line(e, t, writing)
	var hot: Color = FoeKit.blink(col, e.tell)
	# the quill: scratching away while it writes
	var lean: float = -0.35 + (0.35 * sin(t * 26.0) if writing else 0.08 * sin(t * 2.0)) - 0.5 * e.tell
	e.draw_set_transform(Vector2(0, -r * 0.55), lean)
	var vane: PackedVector2Array = [Vector2(0, -r * 0.3), Vector2(r * 0.34, -r * 0.8), Vector2(r * 0.26, -r * 1.0), Vector2(r * 0.4, -r * 1.35), Vector2(r * 0.12, -r * 2.0),
		Vector2(-r * 0.22, -r * 1.4), Vector2(-r * 0.24, -r * 0.75)]
	FoeKit.poly(e, vane, FoeKit.CREAM, 4.0)
	e.draw_line(Vector2(0, r * 0.3), Vector2(r * 0.1, -r * 1.8), FoeKit.INK, 4.0)
	e.draw_set_transform(Vector2.ZERO)
	FoeKit.poly(e, [Vector2(-r * 0.42, -r * 0.75), Vector2(r * 0.42, -r * 0.75), Vector2(r * 0.42, -r * 0.4), Vector2(r * 0.95, 0), Vector2(r * 0.8, r * 0.85), Vector2(-r * 0.8, r * 0.85), Vector2(-r * 0.95, 0), Vector2(-r * 0.42, -r * 0.4)],
		hot, 4.0)
	FoeKit.poly(e, [Vector2(-r * 0.55, -r * 0.92), Vector2(r * 0.55, -r * 0.92), Vector2(r * 0.55, -r * 0.68), Vector2(-r * 0.55, -r * 0.68)], hot.darkened(0.25), 4.0)
	FoeKit.eye(e, Vector2(0, r * 0.2), r * 0.4, e.aim)
	for s: float in [-1.0, 1.0]:  # drips
		var drop: float = fmod(t * 0.8 + s * 0.25 + 0.5, 1.0)
		e.draw_line(Vector2(s * r * 0.5, r * 0.85), Vector2(s * r * 0.5, r * (0.95 + 0.35 * drop)), FoeKit.INK, 6.0)
	FoeKit.draw_bubble(e, r * 1.5, t)
	return true


func _draw_line(e: Enemy, t: float, writing: bool) -> void:
	var line: PackedVector2Array = e.state.line
	var off: float = float(e.state.line_t) - writes - behind - dries
	var on: Vector2i = burning(line.size(), off, runs, burns) if off >= 0.0 else Vector2i.ZERO
	var dry: float = clampf(1.0 + off / maxf(dries, 0.01), 0.0, 1.0)
	var pieces: Array[PackedVector2Array] = [PackedVector2Array()]  # (a room that goes round breaks it)
	var fire: PackedVector2Array = []
	for i: int in range(on.x, line.size()):
		if i > on.x and line[i].distance_to(line[i - 1]) > 200.0:
			pieces.append(PackedVector2Array())
		pieces[-1].append(line[i] - e.position)
		if i <= on.y and on.y > 0 and pieces.size() == 1:
			fire.append(line[i] - e.position)
	if writing and e.state.has("nib") and not line.is_empty():
		pieces[-1].append((e.state.nib as Vector2) - e.position + Vector2(0.5, 0))
	for p: PackedVector2Array in pieces:
		if p.size() > 1:
			e.draw_polyline(p, FoeKit.INK, 13.0)
			e.draw_polyline(p, e.def.color.lerp(Color.WHITE, 0.7 * dry * absf(sin(t * 30.0))), 6.0)
	if fire.size() > 1:
		var n: int = fire.size() - 1
		for layer: Array in [[1.0, 5.0, FoeKit.INK], [1.0, 0.0, e.def.color], [0.45, 0.0, Color.WHITE]]:
			var half: PackedFloat32Array = []
			for i: int in fire.size():
				half.append(width * layer[0] * minf(1.0, 2.2 * minf(i + 0.4, n - i + 0.4) / maxf(1.0, n)) * (1.0 + 0.22 * sin(i * 2.4 + t * 50.0)) + layer[1])
			FoeKit.ribbon(e, fire, half, layer[2])
	if writing and e.state.has("nib") and not line.is_empty():
		var at: Vector2 = (e.state.nib as Vector2) - e.position
		var top: Vector2 = at + Vector2(9.0 + 4.0 * sin(t * 30.0), -26.0)
		FoeKit.poly(e, [at, top + Vector2(-7, 2), top + Vector2(7, -2)], FoeKit.CREAM, 3.0)
