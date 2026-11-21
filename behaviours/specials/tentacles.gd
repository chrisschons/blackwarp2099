@tool
class_name TentaclesBehaviour
extends SpecialBehaviour
## Tentacles: letting go lashes out at the nearest enemies in reach (one each; with none left,
## fanned out the way you face). A charge lashes out with more, longer and harder tentacles.
## (Port of behaviours/specials.js tentacles + relics.js lashPoints.)

## Tentacles on a tap / at full charge.
@export_range(1, 20, 1) var count_min: int = 2
@export_range(1, 20, 1) var count_max: int = 6
## Reach on a tap; at full charge this × (1 + longer).
@export_range(0, 1000, 5, "suffix:px") var reach: float = 260.0
@export_range(0, 3, 0.05) var longer: float = 0.8
@export_range(1, 40, 0.5, "suffix:px") var width: float = 12.0
## How long a lash lasts.
@export_range(0.05, 2, 0.01, "suffix:s") var time: float = 0.32
@export_range(0, 50, 0.1) var damage: float = 3.0
## Damage at full charge is this × (1 + harder).
@export_range(0, 3, 0.05) var harder: float = 0.6
@export_range(0, 1000, 10) var knock: float = 260.0


func release(slot: SpecialSlot, _w: WeaponDef, st: Dictionary, c: float, _n: int, source: HitSource) -> void:
	var combat: Combat = Combat.current
	var p: Player = slot.player
	var n: int = maxi(1, roundi(count_min + (count_max - count_min) * c))
	var r: float = reach * (1.0 + longer * c)
	var dmg: float = damage * (1.0 + harder * c)
	if not st.has("lashes"):
		st.lashes = []
	var taken: Array[Enemy] = []
	for i: int in n:
		var off: Vector2 = Vector2.from_angle(randf() * TAU) * (10.0 + randf() * 22.0)
		var e: Enemy = _nearest(combat, p.position + off, r, taken)
		if e != null:
			taken.append(e)
		var fan: float = ((float(i) / (n - 1) - 0.5) if n > 1 else 0.0) * 1.6
		var ang: float = (e.position - (p.position + off)).angle() if e != null else (0.0 if p.face > 0.0 else PI) + fan * p.face
		st.lashes.append({ "off": off, "ang": ang, "target": e, "hit": [], "anim": time, "reach": r,
			"damage": dmg, "amp": 14.0 + randf() * 16.0, "waves": 5.0 + randf() * 4.0, "phase": randf() * TAU,
			"source": source })


func tick_special(slot: SpecialSlot, _w: WeaponDef, st: Dictionary, delta: float) -> void:
	if not st.has("lashes") or (st.lashes as Array).is_empty():
		return
	var combat: Combat = Combat.current
	var p: Player = slot.player
	for L: Dictionary in st.lashes:
		L.anim -= delta
		if L.anim <= 0.0:
			continue
		var target: Enemy = L.target if is_instance_valid(L.target) else null
		if target != null and target.alive():  # keeps tracking it
			L.ang = (target.position - (p.position + L.off)).angle()
		lash_hits(_points(p.position, L, combat.t), L, combat, width, knock, L.source)
	st.lashes = (st.lashes as Array).filter(func(L: Dictionary) -> bool: return L.anim > 0.0)


func _nearest(combat: Combat, at: Vector2, r: float, taken: Array[Enemy]) -> Enemy:
	var best: Enemy = null
	var bd: float = r
	for e: Enemy in combat.enemies:
		if not e.alive() or taken.has(e):
			continue
		var d: float = at.distance_to(e.position) - e.def.radius
		if d < bd:
			bd = d
			best = e
	return best


## The lash from the player (origin) + its offset.
func _points(origin: Vector2, L: Dictionary, t: float) -> PackedVector2Array:
	return lash_points(origin + L.off, L, time, t)


# ---------------- the lash, shared (the Tentacle relic, the Scythe's tentidrills) ----------------
# A lash is a Dictionary: { ang, anim (seconds left), reach, damage, amp, waves, phase, hit: [] }.

## The lash from `base` along L.ang: shoots out, holds, draws back over `time`; a travelling wiggle.
static func lash_points(base: Vector2, L: Dictionary, time_: float, t: float) -> PackedVector2Array:
	var k: float = 1.0 - L.anim / time_
	var r: float = L.reach * sin(minf(1.0, k * 1.6) * PI * 0.5) * ((1.0 - k) / 0.25 if k > 0.75 else 1.0)
	var along_dir: Vector2 = Vector2.from_angle(L.ang)
	var across: Vector2 = along_dir.orthogonal()
	var pts: PackedVector2Array = []
	for i: int in 15:
		var s: float = i / 14.0
		var wig: float = sin(s * L.waves - t * 30.0 + L.phase) * L.amp * s
		pts.append(base + along_dir * (8.0 + r * s) + across * wig)
	return pts


## Every enemy the lash's points touch, once per lash (L.hit), takes L.damage (× the damage scale).
static func lash_hits(pts: PackedVector2Array, L: Dictionary, combat: Combat, width_: float, knock_: float,
		source: HitSource) -> void:
	for q: Vector2 in pts:
		for e: Enemy in combat.enemies:
			if not e.alive() or (L.hit as Array).has(e) or e.position.distance_to(q) > e.def.radius + width_ * 0.7:
				continue
			L.hit.append(e)
			combat.damage_enemy(e, L.damage * Combat.damage_scale(), Vector2.from_angle(L.ang), knock_, 2.0,
				0.0, false, source)


## Draw a lash, tapering, its points shifted by `offset` (into the canvas's coordinates).
static func draw_lash(canvas: CanvasItem, pts: PackedVector2Array, offset: Vector2, c: Color, width_: float) -> void:
	for i: int in range(1, pts.size()):
		canvas.draw_line(pts[i - 1] + offset, pts[i] + offset, c, width_ * (1.0 - 0.85 * i / pts.size()))


func draw_special(slot: SpecialSlot, _w: WeaponDef, st: Dictionary) -> void:
	var t: float = Combat.current.t if Combat.current != null else 0.0
	var origin: Vector2 = slot.player.position
	for L: Dictionary in st.get("lashes", []):
		draw_lash(slot, _points(origin, L, t), -origin, color, width)
