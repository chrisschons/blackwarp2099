@tool
class_name ScribeBrain
extends EnemyBrain
## An inkpot with a quill, in a shield all round. It draws a line in ink, from between you and it out to you and
## then everywhere you fly, a moment behind you; then the line goes off from its start to its end. Keep moving,
## and don't let it close on itself: a loop tears open into a WarpAnomaly. Several of them draw side by side.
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
## Starts this share of the way from it to you.
@export_range(0, 1, 0.05) var starts: float = 0.68
## The nib gets to where it's going this fast.
@export_range(100, 5000, 50, "suffix:px/s") var nib_speed: float = 900.0
## How far apart the lines of several of them are.
@export_range(0, 500, 5, "suffix:px") var apart: float = 105.0
## A loop smaller than this (px²) doesn't count.
@export_range(0, 100000, 500) var loop_area: float = 5000.0
## From the last of it written to the first going off.
@export_range(0, 5, 0.05, "suffix:s") var dries: float = 0.35
## The whole line goes off in this long.
@export_range(0.05, 5, 0.05, "suffix:s") var runs: float = 0.7
## Each bit of it burns this long.
@export_range(0.05, 5, 0.05, "suffix:s") var burns: float = 0.4
## Half its width as it burns.
@export_range(1, 100, 1, "suffix:px") var width: float = 17.0
const EVERY_PX: float = 14.0
const EDGE: Color = Color("#e9defc")
const BURN: Color = Color("#8a4dff")
## The end of a line this near an earlier bit of it joins it.
const JOINS: float = 16.0


func guard(e: Enemy, dmg: float, n: Vector2, source: HitSource, _status: bool) -> float:
	return FoeKit.shielded(e, dmg, n, source, stun)


func draw_reach() -> float:
	return 1400.0


## Which of a line's n points are burning, `t` after it started to go off: x to y (not y itself).
static func burning(n: int, t: float, all_in: float, each: float) -> Vector2i:
	var per: float = all_in / maxf(1.0, n)
	return Vector2i(clampi(floori((t - each) / per) + 1, 0, n), clampi(floori(t / per) + 1, 0, n))


## Where the last of a line meets an earlier bit of it, closing a loop of `least` px² or more: that bit's index
## (the loop is from there on). −1: it doesn't.
static func closes(line: PackedVector2Array, least: float) -> int:
	var n: int = line.size()
	if n < 8:
		return -1
	for i: int in range(n - 6, -1, -1):
		if line[i].distance_to(line[i + 1]) > 200.0:  # (a room that goes round breaks it)
			return -1
		if Geometry2D.segment_intersects_segment(line[i], line[i + 1], line[n - 2], line[n - 1]) != null or line[i].distance_to(line[n - 1]) < JOINS:
			if WarpAnomaly.area(line.slice(i)) >= least:
				return i
	return -1


## How far to the side of you the line in this lane runs: the first right on you, others round it.
func lane_offset(lane: int) -> Vector2:
	return Vector2.ZERO if lane == 0 else Vector2.from_angle(0.7 + 2.4 * (lane - 1)) * apart * (1.0 + 0.5 * ((lane - 1) / 3))


## The first lane no other of them is drawing in.
func _free_lane(e: Enemy, combat: Combat) -> int:
	var taken: Dictionary = {}
	for o: Enemy in combat.enemies:
		if o != e and is_instance_valid(o) and o.def != null and o.def.brain is ScribeBrain and o.state.has("line"):
			taken[int(o.state.get("lane", 0))] = true
	var lane: int = 0
	while taken.has(lane):
		lane += 1
	return lane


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
				e.state.lane = _free_lane(e, combat)
				e.state.nib = e.position.lerp(combat.player.position + lane_offset(e.state.lane), starts)
				e.state.line = PackedVector2Array([e.state.nib])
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
	if was <= 0.0:
		e.state.erase("goal")
	var t: float = e.state.line_t
	var line: PackedVector2Array = e.state.line
	if t < writes + behind:
		var seen: Array = e.state.seen  # where you've been, [when, where]
		seen.append([t, combat.player.position])
		while not seen.is_empty() and seen[0][0] <= t - behind:
			e.state.goal = (seen.pop_front()[1] as Vector2) + lane_offset(int(e.state.lane))
		if e.state.has("goal"):
			var nib: Vector2 = e.state.nib
			var goal: Vector2 = e.state.goal
			# (a room that goes round: it starts again on the other side)
			nib = goal if nib.distance_to(goal) > 1200.0 else nib.move_toward(goal, nib_speed * delta)
			e.state.nib = nib
			if line[-1].distance_to(nib) >= EVERY_PX:
				line.append(nib)
				var at: int = closes(line, loop_area)
				if at >= 0:  # it tears open; what led up to it goes off as usual
					WarpAnomaly.open(e, line.slice(at))
					line = line.slice(0, at + 1)
					e.state.line_t = writes + behind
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
			e.draw_polyline(p, EDGE, 15.0)
			e.draw_polyline(p, FoeKit.INK.lerp(BURN, dry * absf(sin(t * 30.0))), 10.0)
	if fire.size() > 1:
		var n: int = fire.size() - 1
		for layer: Array in [[1.0, 8.0, EDGE], [1.0, 4.0, FoeKit.INK], [0.62, 0.0, BURN], [0.25, 0.0, Color.WHITE]]:
			var half: PackedFloat32Array = []
			for i: int in fire.size():
				half.append(width * layer[0] * minf(1.0, 2.2 * minf(i + 0.4, n - i + 0.4) / maxf(1.0, n)) * (1.0 + 0.22 * sin(i * 2.4 + t * 50.0)) + layer[1])
			FoeKit.ribbon(e, fire, half, layer[2])
	if writing and e.state.has("nib") and not line.is_empty():
		var at: Vector2 = (e.state.nib as Vector2) - e.position
		var top: Vector2 = at + Vector2(9.0 + 4.0 * sin(t * 30.0), -26.0)
		FoeKit.poly(e, [at, top + Vector2(-7, 2), top + Vector2(7, -2)], FoeKit.CREAM, 3.0)
