@tool
class_name SlamBehaviour
extends BeastBehaviour
## The Shockwave: a ring grows from where you were, hitting each enemy once as it passes (pushed
## straight away from the centre) and wiping enemy shots inside it. A thump of screen shake at the
## start. Drawn as two rings. (Port of behaviours/heavies.js slam.)

## The ring's final radius and how long it takes to get there.
@export_range(0, 600, 1, "suffix:px") var reach: float = 170.0
@export_range(0, 2, 0.01, "suffix:s") var time: float = 0.28
## Screen shake when it goes off (on top of the hits' shake).
@export_range(0, 20, 0.5) var thump: float = 4.0


## The ring's radius `left` seconds before it ends.
static func ring_radius(left: float, reach_: float, time_: float) -> float:
	return reach_ * (1.0 - left / time_) if time_ > 0.0 else reach_


## Does the ring of radius `ring` touch an enemy at `offset` from its centre (radius `r`)?
static func touches(offset: Vector2, r: float, ring: float) -> bool:
	return offset.length() - r <= ring


func strike(slot: BeastSlot, h: BeastDef, st: Dictionary) -> void:
	st.left = time
	st.hit = {}
	st.at = slot.player.position
	Combat.current.add_shake(thump)
	_sweep(slot, h, st)


func tick(slot: BeastSlot, h: BeastDef, st: Dictionary, delta: float) -> void:
	var left: float = st.get("left", 0.0)
	if left <= 0.0:
		return
	st.left = maxf(0.0, left - delta)
	if st.left > 0.0:
		_sweep(slot, h, st)


func _sweep(slot: BeastSlot, h: BeastDef, st: Dictionary) -> void:
	var at: Vector2 = st.at
	var r: float = ring_radius(st.left, reach, time)
	for e: Enemy in Combat.current.enemies:
		if not e.alive():
			continue
		var part: Vector3 = e.nearest_part(at)  # (x, y, radius)
		var off: Vector2 = Vector2(part.x, part.y) - at
		if touches(off, part.z, r) and first_touch(st.hit, e):
			slot.hit(e, off / maxf(off.length(), 1.0), h)
	slot.cut_shots(func(q: Vector2) -> bool: return q.distance_to(at) < r, h.color)


func draw(canvas: Node2D, slot: BeastSlot, h: BeastDef, st: Dictionary) -> void:
	var left: float = st.get("left", 0.0)
	if left <= 0.0 or time <= 0.0:
		return
	var k: float = 1.0 - left / time
	var c: Color = h.color
	c.a = 1.0 - k
	var at: Vector2 = (st.at as Vector2) - slot.player.position  # it stays where it went off
	canvas.draw_arc(at, maxf(1.0, reach * k), 0.0, TAU, 48, c, (10.0 - 7.0 * k) * 2.0, true)
	canvas.draw_arc(at, maxf(1.0, reach * k * 0.75), 0.0, TAU, 40, c, 3.0, true)
