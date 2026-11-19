@tool
class_name CrawlerBrain
extends EnemyBrain
## Clings to the outline of the terrain and crawls round it. When you're near it skitters about
## (quick dashes one way or the other) and stops dead to fire bursts of needles at you, with a
## flash first; otherwise it roams, now and then turning back. Its body parts follow the path it
## took, each a little smaller; any of them can be hit and hurts to touch. (Port of enemies.js
## crawler, crawlerNeedles, crawlerBody.)

@export_range(1, 20, 1) var parts: int = 6
## Notices you within this.
@export_range(0, 2000, 10, "suffix:px") var range_: float = 440.0
## A burst of `burst` needles every `every`, `gap` apart, spread by up to `spread`.
@export_range(0, 10, 0.05, "suffix:s") var every: float = 1.8
@export_range(1, 20, 1) var burst: int = 5
@export_range(0, 1, 0.01, "suffix:s") var gap: float = 0.08
@export_range(0, 1.5, 0.01, "suffix:rad") var spread: float = 0.3
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 380.0
@export var shot: ProjectileDef

const TELL: float = 0.35


func moves_itself() -> bool:
	return true


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var room: Room = combat.get_parent() as Room
	if room == null:
		return
	var solids: Solids = room.solids
	var r: float = e.def.radius
	if not e.state.has("at"):  # stick to the nearest surface
		var at: Dictionary = solids.nearest_edge(e.position, 400.0)
		if at.is_empty():
			return  # nothing to cling to: just a head
		e.state.at = at
		e.state.way = 1
		_lay_out(e, solids, r)
	var to: Vector2 = combat.player.position - e.position
	var near: bool = to.length() < range_ and not e.confused()
	if near:
		_needles(e, to, delta)
		var firing: bool = e.state.get("burst", 0) > 0 or e.tell > 0.0
		e.state.skitter = e.state.get("skitter", 0.0) - delta
		if e.state.skitter <= 0.0:
			e.state.skitter = 0.25 + randf() * 0.5
			if randf() < 0.5:
				e.state.way = -e.state.way
			e.state.dash = 0.8 + randf() * 1.2
		if not firing:
			_crawl(e, solids, speed * e.state.get("dash", 1.0) * delta)
	else:
		e.state.burst = 0
		e.tell = 0.0
		e.fire = maxf(e.fire, 0.6)  # a moment's notice before the first burst when you come close
		e.state.roam = e.state.get("roam", 3.0 + randf() * 5.0) - delta
		if e.state.roam <= 0.0:
			e.state.roam = 3.0 + randf() * 5.0
			e.state.way = -e.state.way
		_crawl(e, solids, speed * delta)
	var q: Dictionary = solids.edge_point(e.state.at)
	e.state.normal = q.normal
	e.position = q.point + q.normal * r * 0.8
	e.state.walk = e.state.get("walk", 0.0) + delta * (14.0 if near else 7.0)
	_body(e, r)


## Crawl along; an edge buried in another shape (solid just outside it, like the bottom of a mound
## sitting on the floor) is a dead end: it turns back. (The JS hopped onto the next shape there.)
func _crawl(e: Enemy, solids: Solids, dist: float) -> void:
	var before: Dictionary = (e.state.at as Dictionary).duplicate()
	solids.crawl(e.state.at, dist, e.state.way)
	var q: Dictionary = solids.edge_point(e.state.at)
	if solids.has_point_fast(q.point + q.normal * 4.0):
		e.state.at = before
		e.state.way = -e.state.way


## Bursts of needles at the player: a quick spray of `burst`, then a pause.
func _needles(e: Enemy, to: Vector2, delta: float) -> void:
	e.fire -= delta
	var bursting: bool = e.state.get("burst", 0) > 0
	e.tell = 1.0 - e.fire / TELL if e.fire < TELL and not bursting else 0.0  # flashes before a burst
	if e.fire > 0.0:
		return
	if not bursting:
		e.state.burst = burst
	var a: float = to.angle() + (randf() - 0.5) * spread
	e.shoot(shot, Vector2.from_angle(a) * shot_speed, e.state.get("normal", Vector2.UP) * 4.0)
	e.state.burst -= 1
	e.fire = gap if e.state.burst > 0 else every
	e.tell = 0.0


## The body starts laid out along the surface behind the head.
func _lay_out(e: Enemy, solids: Solids, r: float) -> void:
	var back: Dictionary = (e.state.at as Dictionary).duplicate()
	var trail: Array = []
	var total: float = r * 1.45 * parts
	var d: float = total
	while d > 0.0:
		var b: Dictionary = back.duplicate()
		solids.crawl(b, d, -1)
		var q: Dictionary = solids.edge_point(b)
		trail.append({ "p": q.point + q.normal * r * 0.8, "n": q.normal })
		d -= 2.0
	e.state.trail = trail


## The parts follow the head along the path it took (so they wrap round corners the same way).
func _body(e: Enemy, r: float) -> void:
	var trail: Array = e.state.trail
	var last: Dictionary = trail[trail.size() - 1] if not trail.is_empty() else {}
	if last.is_empty() or e.position.distance_to(last.p) >= 2.0:
		trail.append({ "p": e.position, "n": e.state.normal })
	var spacing: float = r * 1.45
	var keep: int = ceili(spacing * parts / 2.0) + 12
	if trail.size() > keep:
		trail = trail.slice(trail.size() - keep)
		e.state.trail = trail
	var pts: PackedVector2Array = []
	var radii: PackedFloat32Array = []
	var normals: Array = []
	for k: int in parts:
		var i: int = maxi(0, trail.size() - 1 - int((k + 1) * spacing / 2.0))
		pts.append(trail[i].p)
		normals.append(trail[i].n)
		radii.append(r * maxf(0.5, 0.95 - 0.07 * k))
	e.parts = pts
	e.part_radius = radii
	e.state.part_normals = normals
