class_name TendrilTarget
extends Enemy
## A planet core tendril's hit target (CoreField makes one per tendril): an Enemy so every weapon
## can hit it, sitting on the tendril's solid at the player layer. It doesn't move, think or hurt
## on touch; it takes hits (flashing the tendril's blob), lets out waves (its def's brain, a
## TendrilBrain) and, killed, tells CoreField to break the tendril.

signal broke

## The solid round its position (the tendril's crossing): hits land anywhere on it.
var solid: PackedVector2Array = PackedVector2Array()


## The def every tendril's target shares: `hp`, its radius about the solid's reach. No drops.
static func def_for(hp: float, radius: float, brain: EnemyBrain = null) -> EnemyDef:
	var d: EnemyDef = EnemyDef.new()
	d.name = "Tendril"
	d.color = Color.BLACK
	d.hp = hp
	d.radius = radius
	d.touch_damage = 0.0
	d.brain = brain
	return d


func _ready() -> void:
	respawns = false
	drops = false
	super._ready()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or Combat.frozen() or def == null or not alive():
		return
	flash = maxf(0.0, flash - delta)
	if def.brain != null and Combat.current != null:
		def.brain.think(self, Combat.current, delta)


## A circle at p (radius r) touches it if it reaches the solid.
func touches(p: Vector2, r: float) -> bool:
	if solid.size() < 3:
		return p.distance_to(position) <= r + def.radius
	return reaches(solid, p - position, r)


## Whether a circle at q (radius r) reaches `poly` (inside it, or within r of an edge).
static func reaches(poly: PackedVector2Array, q: Vector2, r: float) -> bool:
	if Geometry2D.is_point_in_polygon(q, poly):
		return true
	for k: int in poly.size():
		var a: Vector2 = poly[k]
		var b: Vector2 = poly[(k + 1) % poly.size()]
		if q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)) <= r:
			return true
	return false


## Killed: stays dead (no respawn, nothing drawn) and the tendril breaks.
func die() -> void:
	statuses.clear()
	dead = INF
	broke.emit()


func _draw() -> void:
	pass
