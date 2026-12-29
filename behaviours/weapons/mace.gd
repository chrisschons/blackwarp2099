@tool
class_name MaceBehaviour
extends WeaponBehaviour
## THE BURNING MACE (L4): hold for a heavy overhead swing every `cooldown`. It lands partway
## through the swing: everything in the arc in front takes a big hit (hitstop, shake) and catches
## `burns` (green fire, which spreads through a crowd). A black spiked head wrapped in green flames.
## (A primary for now; as a Beast attack, the arc would move into a BeastBehaviour.)

## How far the swing reaches, and half its width (each way from straight ahead).
@export_range(0, 400, 1, "suffix:px") var reach: float = 110.0
@export_range(0, 3.1416, 0.01, "suffix:rad") var half_arc: float = 1.4
@export_range(0, 100, 0.1) var damage: float = 9.0
@export_range(0, 2000, 10) var knock: float = 600.0
@export_range(0, 0.3, 0.005, "suffix:s") var hitstop: float = 0.05
## Screen shake when it lands on something (a miss shakes a little).
@export_range(0, 20, 0.5) var hit_shake: float = 4.0
## The status every hit puts on.
@export var burns: StringName = &"burn_green"
## Your speed while it's out.
@export_range(0, 1, 0.05) var slow: float = 0.8
## How long a swing lasts, and how far through it the blow lands (0 to 1).
@export_range(0.05, 1, 0.01, "suffix:s") var anim: float = 0.24
@export_range(0, 1, 0.05) var lands_at: float = 0.45

const HANDLE: float = 44.0
const HEAD: float = 15.0
const PIVOT: Vector2 = Vector2(-2.0, 2.0)
const REST: float = -2.2  ## the handle's angle at rest: up, over the shoulder
const FROM: float = -2.7  ## a swing goes from behind your head…
const TO: float = 1.2  ## …down to in front, low
const IRON: Color = Color("#16121a")
const WOOD: Color = Color("#4a3426")
const FLAME_TIP: Color = Color("#d8ff9a")


func tick(slot: PrimarySlot, w: WeaponDef, st: Dictionary, held: bool, delta: float) -> void:
	var combat: Combat = Combat.current
	var p: Player = slot.player
	st.on = held
	st.cool = maxf(0.0, st.get("cool", 0.0) - delta)
	var was: float = st.get("anim", 0.0)
	st.anim = maxf(0.0, was - delta)
	if was > 0.0 and not st.get("landed", true) and 1.0 - st.anim / anim >= lands_at:
		st.landed = true
		land(slot, w, st)
	var head: Vector2 = p.position + head_at(_angle(st), p.face)
	var trail: Array = st.get("trail", [])
	trail.append(head)
	if trail.size() > 8:
		trail.pop_front()
	st.trail = trail
	if st.anim > 0.0 and randf() < delta * 40.0:  # green flames trailing the swing
		combat.fx.play(EffectDef.find(&"smoke-puff"), { "at": head, "color": Color(color, 0.6),
			"set": { "size": 5.0, "grow": 12.0, "life": 0.5 } })
		combat.fx.sparks(head, color, 1, 0.5)
	elif randf() < delta * 4.0:  # it smoulders at rest
		combat.fx.sparks(head, color, 1, 0.2)
	if held and st.cool == 0.0:
		st.cool = Combat.cooldown_of(w)
		st.anim = anim
		st.landed = false
		st.face = p.face
		Sfx.play(Sfx.id_for("fire", w, &"fire"), p.position)
		slot.shots += 1


## The blow: everything in the arc takes the hit and catches fire. Returns the enemies it hit.
func land(slot: PrimarySlot, w: WeaponDef, _st: Dictionary) -> Array[Enemy]:
	var combat: Combat = Combat.current
	var p: Player = slot.player
	var face: float = p.face
	var hit: Array[Enemy] = []
	for e: Enemy in combat.enemies:
		if e.alive() and in_arc(e.position - p.position, e.def.radius, face, reach, half_arc):
			hit.append(e)
	for e: Enemy in hit:
		var off: Vector2 = e.position - p.position
		combat.apply_status(e, burns)
		combat.damage_enemy(e, damage * Combat.damage_scale(), off / maxf(off.length(), 1.0), knock, 0.0, hitstop,
			false, slot.source_of(w))
		combat.fx.sparks(e.position, color, 6, 1.0)  # green embers
		combat.fx.sparks(e.position, FLAME_TIP, 3, 0.7)
	if hit.is_empty():
		combat.add_shake(1.0)
	else:
		combat.add_shake(hit_shake)
		Sfx.play(&"mace_hit", p.position)
	return hit


func speed(st: Dictionary) -> float:
	return slow if st.get("on", false) or st.get("anim", 0.0) > 0.0 else 1.0


# ---------------- the look ----------------

## The handle's angle now (from straight ahead, facing right): swinging over, else at rest.
func _angle(st: Dictionary) -> float:
	var left: float = st.get("anim", 0.0)
	if left <= 0.0:
		return REST
	var k: float = 1.0 - left / anim
	return lerpf(FROM, TO, k * k * (3.0 - 2.0 * k))


## The head's centre from the player's, for a handle angle.
static func head_at(a: float, face: float) -> Vector2:
	var q: Vector2 = Vector2.from_angle(a) * HANDLE + PIVOT
	return Vector2(q.x * face, q.y)


func draw(canvas: Node2D, slot: PrimarySlot, _w: WeaponDef, st: Dictionary) -> void:
	var face: float = slot.player.face
	var a: float = _angle(st)
	var hand: Vector2 = Vector2(PIVOT.x * face, PIVOT.y)
	var head: Vector2 = head_at(a, face)
	var t: float = Combat.current.t if Combat.current != null else 0.0
	var origin: Vector2 = slot.player.position
	var trail: Array = st.get("trail", [])
	if st.get("anim", 0.0) > 0.0:  # the flame trail behind the head
		for i: int in range(1, trail.size()):
			var k: float = float(i) / trail.size()
			canvas.draw_line(trail[i - 1] - origin, trail[i] - origin, Color(color, 0.5 * k), HEAD * 1.6 * k)
	canvas.draw_line(hand, head, IRON, 7.0)
	canvas.draw_line(hand, head, WOOD, 4.0)
	var dir: float = Vector2(cos(a) * face, sin(a)).angle()
	for i: int in 7:  # flames licking up off the head (always up, whichever way it points)
		var fx: float = (i - 3.0) * HEAD * 0.32
		var h: float = HEAD * (0.9 + 0.7 * absf(sin(t * 15.0 + i * 1.7)))
		canvas.draw_colored_polygon([head + Vector2(fx - 4.0, -HEAD * 0.3), head + Vector2(fx * 0.7, -HEAD * 0.3 - h),
			head + Vector2(fx + 4.0, -HEAD * 0.3)], Color(color, 0.85) if i % 2 == 0 else FLAME_TIP)
	for i: int in 8:  # the spikes
		var sa: float = dir + TAU * i / 8.0
		var u: Vector2 = Vector2.from_angle(sa)
		var v: Vector2 = u.orthogonal()
		var spike: PackedVector2Array = [head + u * (HEAD - 2.0) + v * 4.5, head + u * (HEAD + 10.0),
			head + u * (HEAD - 2.0) - v * 4.5]
		canvas.draw_colored_polygon(spike, IRON)
		canvas.draw_polyline(spike, Color(color, 0.75), 1.2, true)  # lit green by the flames
	canvas.draw_circle(head, HEAD, IRON)
	canvas.draw_circle(head + Vector2(-3.0, -4.0), HEAD * 0.35, Color(color, 0.35))  # green light on the iron
	canvas.draw_arc(head, HEAD, 0.0, TAU, 20, Color(color, 0.7), 1.5, true)
