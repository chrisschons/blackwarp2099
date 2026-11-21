@tool
class_name StaffBehaviour
extends WeaponBehaviour
## A plain weapon held as a staff (the Frost Scepter): it fires exactly like a weapon with no
## behaviour (`on_fire` every `cooldown`); this only draws the staff, its head at the muzzle, and
## puffs mist there on each shot.

## The mist puffed at the head on each shot. Alpha 0: none.
@export var mist_color: Color = Color(0.8, 0.92, 1.0, 0.7)
@export_range(0, 40, 0.5) var mist_size: float = 6.0
## Glitter round the head (sparks a second).
@export_range(0, 30, 0.5) var glitter: float = 6.0

const SHAFT: Color = Color("#e8f6ff")


func tick(slot: PrimarySlot, w: WeaponDef, st: Dictionary, held: bool, delta: float) -> void:
	var combat: Combat = Combat.current
	var head: Vector2 = slot.player.position + _head(w, slot.player.face)
	if slot.plain_tick(w, st, held, delta) and mist_color.a > 0.0:
		combat.fx.play(EffectDef.find(&"smoke-puff"), { "at": head, "color": mist_color,
			"set": { "size": mist_size, "grow": mist_size * 2.0, "life": 0.6 } })
	if randf() < glitter * delta:
		combat.fx.sparks(head + Vector2(randf() - 0.5, randf() - 0.5) * 14.0, color.lightened(0.4), 1, 0.2)


## The head, from the player's centre: the muzzle.
static func _head(w: WeaponDef, face: float) -> Vector2:
	return Vector2(w.from.x * face, w.from.y)


func draw(canvas: Node2D, slot: PrimarySlot, w: WeaponDef, _st: Dictionary) -> void:
	var face: float = slot.player.face
	var head: Vector2 = _head(w, face)
	var hand: Vector2 = Vector2(-10.0 * face, 12.0)
	canvas.draw_line(hand, head, SHAFT.darkened(0.35), 5.0)
	canvas.draw_line(hand, head, SHAFT, 2.0)
	var t: float = Combat.current.t if Combat.current != null else 0.0
	var pts: PackedVector2Array = []  # a jagged ice crystal on top
	for i: int in 8:
		var a: float = TAU * i / 8.0 + t * 0.6
		pts.append(head + Vector2.from_angle(a) * (12.0 if i % 2 == 0 else 5.5))
	canvas.draw_colored_polygon(pts, color)
	pts.append(pts[0])
	canvas.draw_polyline(pts, Color.WHITE, 1.2, true)
	canvas.draw_circle(head, 2.5, Color.WHITE)
