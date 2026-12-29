@tool
class_name RamBehaviour
extends BeastBehaviour
## A shoulder charge: a short, fast dash forward. Hits each enemy it touches once along the way,
## and reflects shots in front while dashing. Sparks behind. (Port of behaviours/heavies.js ram.)

## The dash's speed and length.
@export_range(0, 3000, 10, "suffix:px/s") var speed: float = 1100.0
@export_range(0, 1, 0.01, "suffix:s") var time: float = 0.16
## How much of your vertical speed the dash keeps.
@export_range(0, 1, 0.05) var keep_vertical: float = 0.3
## Touches enemies within this of a point just in front of you (plus their radius).
@export_range(0, 200, 1, "suffix:px") var radius: float = 26.0
## Enemy shots this close in front fly back while dashing.
@export_range(0, 400, 1, "suffix:px") var reflect_reach: float = 40.0
@export_range(0, 50, 0.1) var reflect_damage: float = 2.0


## Does the ram, facing `face`, touch an enemy at `offset` from the player (radius `r`)?
static func touches(offset: Vector2, r: float, face: float, radius_: float) -> bool:
	return (offset - Vector2(face * 12.0, 0.0)).length() <= r + radius_


func strike(slot: BeastSlot, h: BeastDef, st: Dictionary) -> void:
	var p: Player = slot.player
	st.left = time
	st.hit = {}
	p.dash(time, Vector2(p.face * speed, p.velocity.y * keep_vertical))
	_sweep(slot, h, st, 0.0)


func tick(slot: BeastSlot, h: BeastDef, st: Dictionary, delta: float) -> void:
	var left: float = st.get("left", 0.0)
	if left <= 0.0:
		return
	st.left = maxf(0.0, left - delta)
	if st.left > 0.0:
		_sweep(slot, h, st, delta)


func _sweep(slot: BeastSlot, h: BeastDef, st: Dictionary, delta: float) -> void:
	var p: Player = slot.player
	var face: float = p.face
	for e: Enemy in Combat.current.enemies:
		if not e.alive():
			continue
		var part: Vector3 = e.nearest_part(p.position)  # (x, y, radius)
		var off: Vector2 = Vector2(part.x, part.y) - p.position
		if touches(off, part.z, face, radius) and first_touch(st.hit, e):
			slot.hit(e, Vector2(face, off.y / 60.0), h)
	slot.reflect(reflect_reach, reflect_damage)
	if randf() < delta * 60.0:
		Combat.current.fx.sparks(p.position + Vector2(-face * 10.0, (randf() - 0.5) * 14.0), h.color, 1, 0.3)


func draw(canvas: Node2D, slot: BeastSlot, h: BeastDef, st: Dictionary) -> void:
	var left: float = st.get("left", 0.0)
	if left <= 0.0 or time <= 0.0:
		return
	var k: float = left / time
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2(slot.player.face, 1.0))
	var wedge: Color = h.color
	wedge.a = 0.25 + 0.5 * k  # the shoulder
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(34, 0), Vector2(10, -22), Vector2(10, 22)]), wedge)
	var line: Color = h.color
	line.a = 0.6 * k  # speed lines
	for y: float in [-14.0, 0.0, 14.0]:
		canvas.draw_line(Vector2(-8.0, y), Vector2(-8.0 - 70.0 * k, y), line, 3.0, true)
	canvas.draw_set_transform(Vector2.ZERO)
