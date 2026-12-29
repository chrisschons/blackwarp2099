@tool
class_name SwipeBehaviour
extends HeavyBehaviour
## A wide claw swipe: hits a tall half-disc in front, pushes enemies straight away from you, and
## cuts enemy shots near the front. Alternates an up-swipe and a down-swipe. Three claw arcs.
## (Port of behaviours/heavies.js swipe.)

## How long the claws show.
@export_range(0, 1, 0.01, "suffix:s") var anim: float = 0.16
## Hits enemies this far from you, in front…
@export_range(0, 400, 1, "suffix:px") var reach: float = 105.0
## …and this far above or below.
@export_range(0, 200, 1, "suffix:px") var half_height: float = 90.0
## Enemy shots within `cut_reach` of a point `cut_ahead` in front are cut.
@export_range(0, 200, 1, "suffix:px") var cut_ahead: float = 45.0
@export_range(0, 200, 1, "suffix:px") var cut_reach: float = 70.0


## Is an enemy at `offset` from the player (radius `r`) inside the swipe, facing `face`?
static func reaches(offset: Vector2, r: float, face: float, reach_: float, half: float) -> bool:
	return offset.length() <= reach_ + r and offset.x * face >= -10.0 and absf(offset.y) <= half + r


func strike(slot: HeavySlot, h: HeavyDef, st: Dictionary) -> void:
	var p: Player = slot.player
	var face: float = p.face
	st.anim = anim
	st.flip = not st.get("flip", false)
	for e: Enemy in Combat.current.enemies:
		if not e.alive():
			continue
		var part: Vector3 = e.nearest_part(p.position)  # (x, y, radius)
		var off: Vector2 = Vector2(part.x, part.y) - p.position
		if reaches(off, part.z, face, reach, half_height):
			var d: float = maxf(off.length(), 1.0)
			slot.hit(e, off / d, h)
	var front: Vector2 = p.position + Vector2(face * cut_ahead, 0.0)
	slot.cut_shots(func(at: Vector2) -> bool: return at.distance_to(front) < cut_reach, h.color)


func tick(_slot: HeavySlot, _h: HeavyDef, st: Dictionary, delta: float) -> void:
	st.anim = maxf(0.0, st.get("anim", 0.0) - delta)


func draw(canvas: Node2D, slot: HeavySlot, h: HeavyDef, st: Dictionary) -> void:
	var left: float = st.get("anim", 0.0)
	if left <= 0.0 or anim <= 0.0:
		return
	var k: float = 1.0 - left / anim
	var c: Color = h.color
	c.a = 1.0 - k * 0.7
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2(slot.player.face, -1.0 if st.get("flip", false) else 1.0))
	var mid: float = -1.3 + k * 1.8
	for i: int in 3:  # three claw marks, out to its reach
		canvas.draw_arc(Vector2.ZERO, (58.0 + i * 16.0) * reach / 105.0, mid - 0.55, mid + 0.55, 16, c, (8.0 - 5.0 * k) * 2.0, true)
	canvas.draw_set_transform(Vector2.ZERO)
