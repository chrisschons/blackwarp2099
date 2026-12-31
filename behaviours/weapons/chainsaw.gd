@tool
class_name ChainsawBehaviour
extends WeaponBehaviour
## Hold for a saw out in front: chews anything touching the bar (every `cooldown`), holds it there
## and eats enemy shots. Slows you while out, more while chewing, and fights you a little.
## (Port of behaviours/melee.js chainsaw.)

@export_range(0, 300, 1, "suffix:px") var length: float = 78.0
## Half the bar's height.
@export_range(0, 50, 0.5, "suffix:px") var half: float = 7.0
## How far below you it sits.
@export_range(-50, 50, 0.5, "suffix:px") var low: float = 9.0
@export_range(0, 20, 0.05) var damage: float = 0.9
## How hard it pushes you back while chewing.
@export_range(0, 300, 1, "suffix:px/s") var kick: float = 30.0
## Your speed while it's out, and while it's chewing.
@export_range(0, 1, 0.05) var slow: float = 0.7
@export_range(0, 1, 0.05) var slow_biting: float = 0.4
## While surging the bar is this many times longer.
@export_range(1, 5, 0.1) var surge_length: float = 2.5

const SPARK: Color = Color("#ffd27a")
const BAR: Color = Color("#6a6470")


func tick(slot: PrimarySlot, w: WeaponDef, st: Dictionary, held: bool, delta: float) -> void:
	var combat: Combat = Combat.current
	var p: Player = slot.player
	st.on = held
	st.chain = fmod(st.get("chain", 0.0) + delta * 600.0, 1000.0)
	var bit: bool = st.get("biting", false)  # chewing last step: the saw labours, a little higher
	st.biting = false
	Sfx.hold("%d:chainsaw" % slot.get_instance_id(), &"fire_chainsaw", held and not (Tune.music_weapons and Tune.music_primary), p.position, 1.15 if bit else 1.0)
	if not held:
		return
	var face: float = p.face
	var x0: float = p.position.x + face * 10.0
	var y0: float = p.position.y + low
	var length: float = _length()
	st.tick = st.get("tick", 0.0) - delta
	for e: Enemy in combat.enemies:
		if not e.alive():
			continue
		var r: float = e.def.radius
		var along: float = (e.position.x - x0) * face
		if along < -r or along > length + r or absf(e.position.y - y0) > r + half:
			continue
		st.biting = true
		e.vel.x *= 0.6  # held on the bar, dragged toward its middle
		e.vel.y += (y0 - e.position.y) * 8.0 * delta
		if st.tick <= 0.0:
			combat.damage_enemy(e, damage * Combat.damage_scale(), Vector2(face, 0.0), 10.0, 0.0, 0.0, true,
				slot.source_of(w))
			combat.fx.sparks(Vector2(x0 + face * clampf(along, 0.0, length), y0), SPARK, 3, 0.7)
	if st.tick <= 0.0:
		st.tick = w.cooldown / Run.stack_rate(w)
	combat.bullets.cut_enemy_shots(func(q: Vector2, _r: float) -> bool:
		var a: float = (q.x - x0) * face
		return a > 0.0 and a < length + 6.0 and absf(q.y - y0) < half + 6.0, color)
	if st.biting:
		combat.shake = maxf(combat.shake, minf(Tune.shake_max, 1.6 * Tune.shake))
		if randf() < delta * 40.0:
			combat.fx.sparks(Vector2(x0 + face * length * randf(), y0 + (randf() - 0.5) * 8.0), SPARK, 2, 0.6)
		p.position.x -= face * kick * delta


func speed(st: Dictionary) -> float:
	if not st.get("on", false):
		return 1.0
	return slow_biting if st.get("biting", false) else slow


func draw(canvas: Node2D, slot: PrimarySlot, _w: WeaponDef, st: Dictionary) -> void:
	if not st.get("on", false):
		return
	var face: float = slot.player.face
	var o: Vector2 = Vector2(face * 10.0, low + (randf() - 0.5) * 1.5)  # judders
	var outline: PackedVector2Array = _bar_outline()
	var pts: PackedVector2Array = []
	for q: Vector2 in outline:
		pts.append(o + Vector2(q.x * face, q.y))
	canvas.draw_colored_polygon(pts, BAR)
	var dash: float = fmod(st.chain * 0.02, 1.0)  # the chain, running round: dashes along the outline
	for i: int in pts.size() - 1:
		if (i + int(dash * 4.0)) % 4 < 2:
			canvas.draw_line(pts[i], pts[i + 1], Color("#ece4d0"), 2.0)
	canvas.draw_rect(Rect2(o + Vector2(-10.0 if face > 0.0 else -2.0, -half - 3.0), Vector2(12, half * 2.0 + 6.0)), color)


func _length() -> float:
	return length * (surge_length if Run.surging else 1.0)


## The bar: a long rounded rectangle from 0 to its length, in many short segments (for the chain).
func _bar_outline() -> PackedVector2Array:
	var length: float = _length()
	var pts: PackedVector2Array = []
	var straight: float = length - half
	for i: int in 12:
		pts.append(Vector2(straight * i / 12.0, -half))
	for i: int in 9:
		var a: float = -PI / 2.0 + PI * i / 8.0
		pts.append(Vector2(straight + cos(a) * half, sin(a) * half))
	for i: int in range(12, -1, -1):
		pts.append(Vector2(straight * i / 12.0, half))
	return pts
