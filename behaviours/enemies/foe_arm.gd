class_name FoeArm
extends RefCounted
## A light tentacle for an enemy brain to swing about: joints in world space, solved like the
## TentacleArm's but drawn flat by the enemy itself. The brain moves its tip; its joints can be the
## enemy's `parts`, so the player can hit them and is hurt by them.

var length: float = 300.0
var pts: PackedVector2Array = []  ## root to tip, in the world
var r0: float = 14.0
var r1: float = 5.0
## The most one joint can turn from the last.
var bend: float = 0.6


func _init(root: Vector2, dir: Vector2, length_: float, links: int, r0_: float, r1_: float) -> void:
	length = length_
	r0 = r0_
	r1 = r1_
	for i: int in links + 1:
		pts.append(root + dir * length * i / links)


func tip() -> Vector2:
	return pts[pts.size() - 1]


## Its root is at `root`, leaving along `dir`; its tip goes after `goal` (`eager`: how fast, INF: at once).
func reach(root: Vector2, dir: Vector2, goal: Vector2, eager: float, delta: float) -> void:
	var frame: Transform2D = Transform2D(dir.angle(), root)
	var at: Vector2 = goal if is_inf(eager) else tip().lerp(goal, 1.0 - exp(-eager * delta))
	at = root + (at - root).limit_length(length * 0.98)
	pts = frame * TentacleArm.solve(frame.affine_inverse() * pts, frame.affine_inverse() * at,
		length / (pts.size() - 1), 2, bend)


## Adds its joints (every `step`-th, tip first) to an enemy's parts.
func add_parts(parts: PackedVector2Array, radii: PackedFloat32Array, step: int) -> void:
	for i: int in range(pts.size() - 1, 0, -step):
		parts.append(pts[i])
		radii.append(lerpf(r0, r1, float(i) / (pts.size() - 1)))


## Is a circle at p (radius r) on a tentacle through `line`, r0 to r1 thick?
static func on_line(line: PackedVector2Array, r0_: float, r1_: float, p: Vector2, r: float) -> bool:
	for i: int in line.size() - 1:
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		if q.distance_to(p) < r + lerpf(r0_, r1_, float(i) / (line.size() - 1)):
			return true
	return false


## Draws a tentacle through `line` (in the enemy's own coordinates): flat, a dark edge, pale suckers on
## one side.
static func draw(e: Enemy, line: PackedVector2Array, r0_: float, r1_: float, fill: Color, side: float = 1.0) -> void:
	var n: int = line.size() - 1
	for pass_: int in 2:
		var more: float = 4.0 if pass_ == 0 else 0.0
		var c: Color = FoeKit.INK if pass_ == 0 else fill
		for i: int in n + 1:
			var r: float = lerpf(r0_, r1_, float(i) / n)
			if i < n:
				e.draw_line(line[i], line[i + 1], c, lerpf(r0_, r1_, (i + 0.5) / n) * 2.0 + more * 2.0)
			e.draw_circle(line[i], r + more, c)
	for i: int in range(1, n):
		var across: Vector2 = (line[i + 1] - line[i - 1]).normalized().orthogonal() * side
		var r: float = lerpf(r0_, r1_, float(i) / n)
		e.draw_circle(line[i] + across * r * 0.45, r * 0.32, FoeKit.CREAM)


## Its joints in the enemy's own coordinates.
func shape(e: Enemy) -> PackedVector2Array:
	return Transform2D(0.0, -e.position) * pts
