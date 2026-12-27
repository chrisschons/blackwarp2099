@tool
class_name LongSwipeBehaviour
extends HeavyBehaviour
## A long, flat swipe: hits a long, low box in front and cuts enemy shots in it. Drawn as flat
## crescents sweeping from above the line to below (alternating). (Port of behaviours/heavies.js
## longswipe.)

## How long the crescents show.
@export_range(0, 1, 0.01, "suffix:s") var anim: float = 0.17
## Hits enemies this far in front…
@export_range(0, 400, 1, "suffix:px") var reach: float = 210.0
## …and this far above or below.
@export_range(0, 200, 1, "suffix:px") var half_height: float = 48.0


## Is an enemy at `offset` from the player (radius `r`) inside the long swipe, facing `face`?
static func reaches(offset: Vector2, r: float, face: float, reach_: float, half: float) -> bool:
	var dx: float = offset.x * face
	return dx >= -12.0 and dx <= reach_ + r and absf(offset.y) <= half + r


func strike(slot: HeavySlot, h: HeavyDef, st: Dictionary) -> void:
	var p: Player = slot.player
	var face: float = p.face
	var at: Vector2 = p.position
	st.anim = anim
	st.flip = not st.get("flip", false)
	for e: Enemy in Combat.current.enemies:
		if not e.alive():
			continue
		var part: Vector3 = e.nearest_part(at)  # (x, y, radius)
		var off: Vector2 = Vector2(part.x, part.y) - at
		if reaches(off, part.z, face, reach, half_height):
			slot.hit(e, Vector2(face, signf(off.y) * 0.2), h)
	slot.cut_shots(func(q: Vector2) -> bool:
		var dx: float = (q.x - at.x) * face
		return dx > -12.0 and dx < reach and absf(q.y - at.y) < half_height + 6.0, h.color)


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
	var mid: float = -1.6 + k * 2.2
	for i: int in 3:  # flat crescents spanning the space in front
		draw_ellipse_arc(canvas, Vector2(reach * 0.42, 0.0), Vector2(reach * 0.5 + i * 10.0, half_height - 10.0 + i * 8.0),
			mid - 0.9, mid + 0.9, c, (8.0 - 5.0 * k) * 2.0)
	canvas.draw_set_transform(Vector2.ZERO)
