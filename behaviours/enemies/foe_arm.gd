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
var angle: float = 0.0
var turning: float = 0.0
const TICK: float = 1.0 / 120.0
const PAST: int = 96  ## how many ticks back it remembers
var _past: PackedFloat32Array = []  ## which way the root pointed, going round
var _at: int = 0
var _left: float = 0.0


func _init(root: Vector2, dir: Vector2, length_: float, links: int, r0_: float, r1_: float) -> void:
	length = length_
	r0 = r0_
	r1 = r1_
	angle = dir.angle()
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


## Which way its root points, as a plain number of radians: it isn't wrapped, so a big swing goes the way it's
## meant to. And how fast that's turning.
func set_angle(a: float) -> void:
	angle = a
	turning = 0.0
	_past = PackedFloat32Array()


## `a` as the turn nearest the way it points now.
func near(a: float) -> float:
	return angle + angle_difference(angle, a)


## Its root turns toward `goal` (radians, unwrapped: see near()) like a weight on a spring, so it eases in and out
## whatever it was doing. `stiff`: how quickly.
func ease_to(goal: float, stiff: float, delta: float) -> void:
	turning += ((goal - angle) * stiff * stiff - turning * 2.0 * stiff) * delta
	angle += turning * delta


## Its root exactly there now.
func turn_now(a: float, delta: float) -> void:
	if delta > 0.0:
		turning = (a - angle) / delta
	angle = a


## Swinging from one side of `aim` to the other and back, `t` s in, `each` s a swing: it never stands still, and
## only slows as it turns round. `half`: how far each side. It starts on the side away from `way`.
static func swing(t: float, aim: float, half: float, way: float, each: float) -> float:
	return aim - way * half * cos(PI * t / each)


## Lays it out from `root`: each link does what the root did a moment ago, the tip `lag` s behind, so a swing
## runs down it like a whip. `curl`: it also waves about this much (radians), at `clock`.
func flow(root: Vector2, lag: float, curl: float, clock: float, delta: float) -> void:
	if _past.is_empty():
		_past.resize(PAST)
		_past.fill(angle)
	_left += delta
	while _left >= TICK:
		_left -= TICK
		_at = (_at + 1) % PAST
		_past[_at] = angle
	var n: int = pts.size() - 1
	pts[0] = root
	for i: int in n:
		var u: float = float(i) / maxf(1.0, n - 1)
		var back: float = maxf(0.0, lag * u - _left) / TICK
		var k: int = mini(int(back), PAST - 2)
		var a: float = lerpf(_past[posmod(_at - k, PAST)], _past[posmod(_at - k - 1, PAST)], clampf(back - k, 0.0, 1.0))
		if lag * u < _left:
			a = lerpf(angle, _past[_at], lag * u / maxf(_left, 0.0001))
		pts[i + 1] = pts[i] + Vector2.from_angle(a + curl * u * sin(clock * 2.6 - u * 3.4)) * length / n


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
