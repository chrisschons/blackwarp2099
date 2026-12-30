class_name HeartJunk
extends Node2D
## The steady stream of loose pieces in a heart's chamber (HeartChunk): they come in on the side gravity pulls
## from, fall across, pile up, and set off again when it shifts.

enum Kind { ROCK, GEAR, BOLT, SHARD, BONE, NOTE, EMBER }

## New ones a second.
@export_range(0, 20, 0.1) var rate: float = 3.2
## The most at once.
@export_range(0, 120, 1) var most: int = 44
@export var small: Vector2 = Vector2(9, 18)
@export var medium: Vector2 = Vector2(24, 42)
## The share that are medium.
@export_range(0, 1, 0.01) var medium_share: float = 0.28

var area: HeartArea
var kind: Kind = Kind.ROCK
var color: Color = Color("#8a8791")
var _wait: float = 0.0


func chunks() -> Array[HeartChunk]:
	var out: Array[HeartChunk] = []
	for n: Node in get_children():
		if n is HeartChunk and not n.is_queued_for_deletion():
			out.append(n)
	return out


func _physics_process(delta: float) -> void:
	if Combat.frozen():
		return
	_wait -= delta
	if _wait > 0.0 or rate <= 0.0:
		return
	_wait = 1.0 / rate
	if chunks().size() < most:
		var big: bool = randf() < medium_share
		var r: float = randf_range(medium.x, medium.y) if big else randf_range(small.x, small.y)
		drop(r)


## One comes in upstream.
func drop(r: float, ore: bool = false) -> HeartChunk:
	var at: Vector2 = upstream(r)
	return put(at, r, area.pull_here(at) * 150.0 + Vector2(randf_range(-50, 50), randf_range(-50, 50)), ore)


func put(at: Vector2, r: float, vel: Vector2, ore: bool = false) -> HeartChunk:
	var c: HeartChunk = HeartChunk.new()
	c.size = r
	c.kind = kind
	c.color = color
	c.ore = ore
	c.position = at
	c.linear_velocity = vel
	c.angular_velocity = randf_range(-4.0, 4.0)
	add_child(c)
	return c


## A spray of pieces out from a point.
func burst(at: Vector2, out: float, count: int, speed: float) -> void:
	for i: int in count:
		var d: Vector2 = Vector2.from_angle(TAU * i / count + randf_range(-0.2, 0.2))
		put(area.solids.push_out(at + d * out, 30.0), randf_range(12.0, 30.0), d * speed * randf_range(0.7, 1.2))


## An open point near where things fall in from: from anywhere, back against gravity to the wall (not in the
## heart's lee, if there's anywhere else).
func upstream(r: float) -> Vector2:
	var p: Vector2 = Vector2.ZERO
	for tries: int in 8:
		p = _back_from(area.size * Vector2(randf_range(0.08, 0.92), randf_range(0.1, 0.9)), r)
		if p != Vector2.INF:
			return p
	return area.solids.push_out(area.heart_at + Vector2.from_angle(randf() * TAU) * 700.0, r + 4.0)


func _back_from(p: Vector2, r: float) -> Vector2:
	if area.solids.has_point_fast(p) or p.distance_to(area.heart_at) < 380.0:
		return Vector2.INF
	var inside: Rect2 = Rect2(Vector2.ZERO, area.size).grow(-r - 10.0)
	for i: int in 160:
		var g: Vector2 = area.pull_here(p)
		if g.length() < 0.12:
			break
		var q: Vector2 = p - g.normalized() * 24.0
		if q.distance_to(area.heart_at) < 380.0:
			return Vector2.INF
		if not inside.has_point(q) or area.solids.has_point_fast(q):
			break
		p = q
	return area.solids.push_out(p, r + 4.0)
