@tool
class_name QuillBehaviour
extends SpecialBehaviour
## Quill: the Scribe's attack in your hands. While you charge, ink trails behind you; fly it across itself and
## it makes a loop (one that's nearly there closes as you let go). Let go: the line burns from start to end, and every loop tears open into a warp that drags
## enemies in and hurts them (QuillWarp). More charge: bigger warps that hurt more and stay open longer, and a
## stronger burn. Without having flown anywhere it strokes a short line in front of you.
## A second copy draws the same again beside it.

## The most line there is; past that its start dries up.
@export_range(100, 5000, 50, "suffix:px") var longest: float = 1400.0
## A loop smaller than this (px²) doesn't count.
@export_range(0, 50000, 100) var loop_area: float = 2500.0
## A loop closes by itself as you let go if what's missing is at most this share of what you've flown of it.
@export_range(0, 0.6, 0.01) var snap: float = 0.35
## The most loops in one line; past that the oldest goes.
@export_range(1, 10, 1) var loops_max: int = 3
## The stroke in front of you when you've drawn less than this, from no charge to full.
@export_range(0, 1000, 10, "suffix:px") var stroke_min: float = 200.0
@export_range(0, 1000, 10, "suffix:px") var stroke_max: float = 380.0
## The lines of several copies are this far apart.
@export_range(0, 200, 1, "suffix:px") var apart: float = 44.0

@export_group("Burn")
## Once to each enemy on the line, from no charge to full.
@export_range(0, 100, 0.5) var damage_min: float = 8.0
@export_range(0, 100, 0.5) var damage_max: float = 20.0
@export_range(0, 1000, 10) var knock: float = 80.0
## Half its width as it burns.
@export_range(1, 100, 1, "suffix:px") var width: float = 18.0
## The whole line goes off in this long.
@export_range(0.05, 5, 0.05, "suffix:s") var runs: float = 0.3
## Each bit of it burns this long.
@export_range(0.05, 5, 0.05, "suffix:s") var burns: float = 0.25

@export_group("Warp")
## A warp's size, × the loop you drew, from no charge to full.
@export_range(0.1, 5, 0.05) var grow_min: float = 1.0
@export_range(0.1, 5, 0.05) var grow_max: float = 2.4
## Never bigger than this (radius).
@export_range(20, 500, 5, "suffix:px") var radius_max: float = 170.0
## It drags enemies in from this far past its edge.
@export_range(0, 1000, 10, "suffix:px") var pull_beyond: float = 200.0
@export_range(0, 10000, 100) var pull: float = 2400.0
## Damage a second to whatever touches it, from no charge to full.
@export_range(0, 100, 0.5) var dps_min: float = 12.0
@export_range(0, 100, 0.5) var dps_max: float = 30.0
@export_range(0.1, 20, 0.1, "suffix:s") var life_min: float = 2.0
@export_range(0.1, 20, 0.1, "suffix:s") var life_max: float = 3.5
## How strongly a warp's damage sets off relics, × the burn's (it hits often).
@export_range(0, 1, 0.05) var warp_proc: float = 0.2


## The radius of the warp that a loop makes at strength c.
func warp_radius(loop: PackedVector2Array, c: float) -> float:
	return minf(radius_max, QuillWarp.size_of(loop) * lerpf(grow_min, grow_max, c))


func tick_special(slot: SpecialSlot, _w: WeaponDef, st: Dictionary, _delta: float) -> void:
	var now: int = Engine.get_physics_frames()
	if st.get("ticked", -1) == now:  # (copies share the state)
		return
	st.ticked = now
	var ink: QuillLine = _ink(st)
	if slot.charge <= 0.0:
		if ink != null:  # charged for another Heavy, or called off
			ink.queue_free()
			st.erase("ink")
		return
	if ink == null:
		ink = QuillLine.new()
		ink.by = self
		Combat.current.zones.add_child(ink)
		st.ink = ink
	ink.write(slot.player.position, SpecialSlot.strength(slot.charge, slot.charge_limit()))


func release(slot: SpecialSlot, _w: WeaponDef, st: Dictionary, c: float, _n: int, source: HitSource) -> void:
	var now: int = Engine.get_physics_frames()
	if st.get("released", -1) != now:
		st.released = now
		st.copy = 0
		var ink: QuillLine = _ink(st)
		st.bits = [PackedVector2Array([slot.player.position])] as Array[PackedVector2Array]
		st.loops = [] as Array[PackedVector2Array]
		if ink != null:
			ink.finish()
			st.bits = ink.bits
			st.loops = ink.loops
			ink.queue_free()
			st.erase("ink")
		if (st.loops as Array).is_empty() and QuillLine.length(st.bits) < stroke_min:
			(st.bits as Array).append(stroke(slot.player.position, slot.player.face, lerpf(stroke_min, stroke_max, c)))
	else:
		st.copy += 1
	var off: Vector2 = lane(st.copy, apart)
	var combat: Combat = Combat.current
	var line: QuillLine = QuillLine.new()
	line.by = self
	line.position = off
	line.bits = (st.bits as Array[PackedVector2Array]).duplicate()
	line.light(lerpf(damage_min, damage_max, c), source)
	combat.zones.add_child(line)
	for loop: PackedVector2Array in st.loops:
		var warp: QuillWarp = QuillWarp.new()
		warp.loop = loop
		warp.position = WarpAnomaly.middle(loop) + off
		warp.radius = warp_radius(loop, c)
		warp.reach = warp.radius + pull_beyond
		warp.pull = pull
		warp.life = lerpf(life_min, life_max, c)
		warp.dps = lerpf(dps_min, dps_max, c)
		warp.color = color
		warp.source = HitSource.of_weapon(source.weapon, warp_proc)
		combat.zones.add_child(warp)


## The line being drawn, if there is one.
static func _ink(st: Dictionary) -> QuillLine:
	return st.ink if st.has("ink") and is_instance_valid(st.ink) and not (st.ink as Node).is_queued_for_deletion() else null


## Where the k-th copy's line runs: the first where you drew it, the others round it.
static func lane(k: int, apart_: float) -> Vector2:
	return Vector2.ZERO if k == 0 else Vector2.from_angle(0.7 + 2.4 * (k - 1)) * apart_ * (1.0 + 0.5 * ((k - 1) / 3))


## A flick of the quill, `long` px out the way you face.
static func stroke(from: Vector2, face: float, long: float) -> PackedVector2Array:
	var pts: PackedVector2Array = []
	var n: int = maxi(2, ceili(long / QuillLine.EVERY_PX))
	for i: int in n + 1:
		var u: float = float(i) / n
		pts.append(from + Vector2(face * long * u, -26.0 * sin(u * TAU) * (1.0 - 0.4 * u)))
	return pts
