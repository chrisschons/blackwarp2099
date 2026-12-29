@tool
class_name UppercutBehaviour
extends HeavyBehaviour
## A rising strike with a hop: hits a tall box in front, launches enemies upward, and cuts enemy
## shots in that box. Drawn as a tall crescent sweeping from low-front up overhead.
## (Port of behaviours/heavies.js uppercut.)

## How long the crescent shows.
@export_range(0, 1, 0.01, "suffix:s") var anim: float = 0.22
## The hop: this long, at this speed forward and up.
@export_range(0, 1, 0.01, "suffix:s") var hop: float = 0.09
@export_range(0, 2000, 10, "suffix:px/s") var hop_forward: float = 120.0
@export_range(0, 2000, 10, "suffix:px/s") var hop_up: float = 520.0
## Hits enemies this far in front, this far above and this far below.
@export_range(0, 400, 1, "suffix:px") var reach: float = 100.0
@export_range(0, 400, 1, "suffix:px") var up: float = 150.0
@export_range(0, 400, 1, "suffix:px") var down: float = 50.0


## Is an enemy at `offset` from the player (radius `r`) inside the uppercut's box, facing `face`?
static func reaches(offset: Vector2, r: float, face: float, reach_: float, up_: float, down_: float) -> bool:
	var dx: float = offset.x * face
	return dx >= -20.0 and dx <= reach_ + r and offset.y >= -up_ - r and offset.y <= down_ + r


func strike(slot: HeavySlot, h: HeavyDef, st: Dictionary) -> void:
	var p: Player = slot.player
	var face: float = p.face
	var at: Vector2 = p.position
	st.anim = anim
	p.dash(hop, Vector2(face * hop_forward, -hop_up))
	for e: Enemy in Combat.current.enemies:
		if not e.alive():
			continue
		var part: Vector3 = e.nearest_part(at)  # (x, y, radius)
		if reaches(Vector2(part.x, part.y) - at, part.z, face, reach, up, down):
			slot.hit(e, Vector2(face * 0.3, -1.0), h)
	slot.cut_shots(func(q: Vector2) -> bool:
		var dx: float = (q.x - at.x) * face
		var dy: float = q.y - at.y
		return dx > -20.0 and dx < reach and dy > -up and dy < down, h.color)


func tick(_slot: HeavySlot, _h: HeavyDef, st: Dictionary, delta: float) -> void:
	st.anim = maxf(0.0, st.get("anim", 0.0) - delta)


func draw(canvas: Node2D, slot: HeavySlot, h: HeavyDef, st: Dictionary) -> void:
	var left: float = st.get("anim", 0.0)
	if left <= 0.0 or anim <= 0.0:
		return
	var k: float = 1.0 - left / anim
	var c: Color = h.color
	c.a = 1.0 - k * 0.8
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2(slot.player.face, 1.0))
	var mid: float = 0.9 - k * 2.4
	var big: Vector2 = Vector2(reach / 100.0, up / 150.0)
	for i: int in 2:  # a tall crescent, low-front up overhead, as big as its box
		draw_ellipse_arc(canvas, Vector2(18, -30) * big, Vector2(50.0 + i * 14.0, 85.0 + i * 14.0) * big, mid - 0.7, mid + 0.5,
			c, (9.0 - 6.0 * k) * 2.0)
	canvas.draw_set_transform(Vector2.ZERO)
