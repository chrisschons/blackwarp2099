@tool
class_name PunchBehaviour
extends HeavyBehaviour
## A straight punch, left and right in turn: a small lunge, hits a box in front, and knocks enemy shots back.
## (Port of behaviours/heavies.js punch.)

## How long the fist shows.
@export_range(0, 1, 0.01, "suffix:s") var anim: float = 0.18
## The player jumps forward this far.
@export_range(0, 100, 1, "suffix:px") var lunge: float = 14.0
## Hits enemies this far in front…
@export_range(0, 400, 1, "suffix:px") var reach: float = 120.0
## …and this far above or below.
@export_range(0, 200, 1, "suffix:px") var half_height: float = 45.0
## Enemy shots this close in front fly back.
@export_range(0, 400, 1, "suffix:px") var reflect_reach: float = 110.0
@export_range(0, 50, 0.1) var reflect_damage: float = 2.0


## Is an enemy at `offset` from the player (radius `r`) inside the punch's box, facing `face`?
static func reaches(offset: Vector2, r: float, face: float, reach_: float, half: float) -> bool:
	var dx: float = offset.x * face
	return dx >= -10.0 and dx <= reach_ + r and absf(offset.y) <= half + r


func strike(slot: HeavySlot, h: HeavyDef, st: Dictionary) -> void:
	var p: Player = slot.player
	var face: float = p.face
	st.anim = anim
	st.flip = not st.get("flip", false)
	p.position.x += face * lunge
	for e: Enemy in Combat.current.enemies:
		if not e.alive():
			continue
		var part: Vector3 = e.nearest_part(p.position)  # (x, y, radius)
		var off: Vector2 = Vector2(part.x, part.y) - p.position
		if reaches(off, part.z, face, reach, half_height):
			slot.hit(e, Vector2(face, off.y / 100.0), h)
	if slot.reflect(reflect_reach, reflect_damage):
		Combat.current.add_shake(2.0)


func tick(_slot: HeavySlot, _h: HeavyDef, st: Dictionary, delta: float) -> void:
	st.anim = maxf(0.0, st.get("anim", 0.0) - delta)


func draw(canvas: Node2D, slot: HeavySlot, h: HeavyDef, st: Dictionary) -> void:
	var left: float = st.get("anim", 0.0)
	if left <= 0.0 or anim <= 0.0:
		return
	var k: float = 1.0 - left / anim  # the fist, swinging out and back
	var c: Color = h.color
	c.a = 0.9 - k * 0.6
	var side: float = -9.0 if st.get("flip", false) else 9.0
	canvas.draw_circle(Vector2(slot.player.face * (30.0 + (reach - 60.0) * sin(k * PI)), side), 14.0, c)
