@tool
class_name ScytheBehaviour
extends WeaponBehaviour
## THE ??? SCYTHE (L2): hold for a long sweep in front every `cooldown`, hitting each enemy in the
## arc once. Every sweep also fires the weapon's `on_fire` (the icicles: harmless, they push). A
## sweep that hits rolls `tentidrill_chance` for tentacles bursting up out of the ground under the
## enemy it hit, through it. Glows purple. (Hold timing like the Chainsaw, arc like the Swipe.)

## How far the sweep reaches, and half its width (each way from straight ahead).
@export_range(0, 400, 1, "suffix:px") var reach: float = 170.0
@export_range(0, 3.1416, 0.01, "suffix:rad") var half_arc: float = 1.22
@export_range(0, 50, 0.1) var damage: float = 4.0
@export_range(0, 1000, 10) var knock: float = 300.0
## Screen shake on a sweep that hits.
@export_range(0, 10, 0.1) var hit_shake: float = 1.5
## Your speed while it's out.
@export_range(0, 1, 0.05) var slow: float = 0.85
## How long a sweep shows.
@export_range(0.05, 1, 0.01, "suffix:s") var anim: float = 0.2

@export_group("Tentidrills")
## The chance a sweep that hits brings them up.
@export_range(0, 1, 0.01) var tentidrill_chance: float = 0.5
@export_range(1, 6, 1) var tentidrill_count: int = 2
## How far they reach (at least far enough to go up through the enemy).
@export_range(0, 600, 5, "suffix:px") var tentidrill_reach: float = 200.0
@export_range(0, 50, 0.1) var tentidrill_damage: float = 3.0
## Their hits' proc, × the Scythe's.
@export_range(0, 2, 0.05) var tentidrill_proc: float = 0.5
@export_range(0, 1000, 10) var tentidrill_knock: float = 200.0
@export_range(1, 40, 0.5, "suffix:px") var tentidrill_width: float = 12.0
@export_range(0.05, 2, 0.01, "suffix:s") var tentidrill_time: float = 0.4
## They come out of the ground this far below the enemy at most; with none, just below it.
@export_range(0, 600, 5, "suffix:px") var ground_search: float = 300.0

const HANDLE: float = 72.0
const PIVOT: Vector2 = Vector2(-4.0, 4.0)
const REST: float = -2.0  ## the handle's angle at rest: up, over the shoulder
const EDGE: Color = Color("#f2e6ff")
const SHAFT: Color = Color("#3a2850")


## Is an enemy at `offset` from the player (radius `r`) inside the sweep, facing `face`? Its radius
## counts both for the reach and for the angle.
static func in_arc(offset: Vector2, r: float, face: float, reach_: float, half: float) -> bool:
	var d: float = offset.length()
	if d > reach_ + r:
		return false
	if d <= r:
		return true  # on top of you
	var off_angle: float = absf(Vector2(face, 0.0).angle_to(offset))
	return off_angle <= half + asin(minf(1.0, r / d))


## Does this sweep bring tentidrills up? Only a sweep that hit something rolls.
static func tentidrills_roll(chance: float, hit_any: bool) -> bool:
	return hit_any and randf() < chance


## Where tentidrills come out for an enemy at `at`: the ground below it within `search`, else
## just below it.
static func ground_below(at: Vector2, solids: Solids, search: float) -> Vector2:
	if solids != null:
		var y: float = 0.0
		while y <= search:
			var q: Vector2 = at + Vector2(0.0, y)
			if solids.has_point_fast(q):
				var edge: Dictionary = solids.nearest_edge(q, 24.0)
				return solids.edge_point(edge).point if not edge.is_empty() else q
			y += 8.0
	return at + Vector2(0.0, 40.0)


func tick(slot: PrimarySlot, w: WeaponDef, st: Dictionary, held: bool, delta: float) -> void:
	var combat: Combat = Combat.current
	st.on = held
	st.cool = maxf(0.0, st.get("cool", 0.0) - delta)
	st.anim = maxf(0.0, st.get("anim", 0.0) - delta)
	_glow_node(slot, w, st).queue_redraw()
	_tick_lashes(w, st, delta, combat)
	if held and st.cool == 0.0:
		st.cool = Combat.cooldown_of(w)
		sweep(slot, w, st)


## One sweep: hits everything in the arc, fires the icicles, maybe brings up tentidrills. Returns
## the enemies it hit.
func sweep(slot: PrimarySlot, w: WeaponDef, st: Dictionary) -> Array[Enemy]:
	var combat: Combat = Combat.current
	var p: Player = slot.player
	var face: float = p.face
	st.anim = anim
	st.face = face
	st.flip = not st.get("flip", false)
	var hit: Array[Enemy] = []
	for e: Enemy in combat.enemies:
		if e.alive() and in_arc(e.position - p.position, e.def.radius, face, reach, half_arc):
			hit.append(e)
	hit.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		return a.position.distance_to(p.position) < b.position.distance_to(p.position))
	var target_at: Vector2 = hit[0].position if not hit.is_empty() else Vector2.ZERO
	for e: Enemy in hit:
		var off: Vector2 = e.position - p.position
		combat.damage_enemy(e, damage * Combat.damage_scale(), off / maxf(off.length(), 1.0), knock, 0.0, 0.0,
			false, slot.source_of(w))
		combat.fx.sparks(e.position, color, 3, 0.6)
	if not hit.is_empty():
		combat.add_shake(hit_shake)
	slot.fire(w)  # the icicles (and the sweep's sound)
	for i: int in 4:  # purple sparkle along the edge of the sweep
		var a: float = lerpf(-half_arc, half_arc, randf())
		combat.fx.sparks(p.position + Vector2(cos(a) * face, sin(a)) * reach * (0.75 + randf() * 0.25), color, 1, 0.4)
	if tentidrills_roll(tentidrill_chance, not hit.is_empty()):
		var target: Enemy = null
		for e: Enemy in hit:
			if e.alive():
				target = e
				break
		_tentidrills(w, st, target, target.position if target != null else target_at, combat)
	return hit


func _tentidrills(w: WeaponDef, st: Dictionary, target: Enemy, at: Vector2, combat: Combat) -> void:
	var room: Room = Room.current(combat)
	var base: Vector2 = ground_below(at, room.solids if room != null else null, ground_search)
	if not st.has("lashes"):
		st.lashes = []
	var n: int = tentidrill_count
	for i: int in n:
		var b: Vector2 = base + Vector2(((float(i) / (n - 1)) - 0.5) * 30.0 if n > 1 else 0.0, 0.0)
		var r: float = maxf(tentidrill_reach, b.distance_to(at) + 40.0)  # up through it
		st.lashes.append({ "base": b, "ang": (at - b).angle(), "target": target, "hit": [], "anim": tentidrill_time,
			"reach": r, "damage": tentidrill_damage, "amp": 6.0 + randf() * 8.0, "waves": 4.0 + randf() * 3.0,
			"phase": randf() * TAU })
	combat.fx.sparks(base, color, 8, 0.8)
	combat.fx.ink(base, Vector2.UP, Fx.INK, 8, 1.0)
	Sfx.play(&"scythe_tentidrill", at)
	st.drills = st.get("drills", 0) + 1


func _tick_lashes(w: WeaponDef, st: Dictionary, delta: float, combat: Combat) -> void:
	if not st.has("lashes") or (st.lashes as Array).is_empty():
		return
	if not st.has("drill_source"):
		st.drill_source = HitSource.of_weapon(w, tentidrill_proc)
	for L: Dictionary in st.lashes:
		L.anim -= delta
		if L.anim <= 0.0:
			continue
		var target: Enemy = L.target
		if target != null and target.alive():  # keeps tracking it
			L.ang = (target.position - L.base).angle()
		TentaclesBehaviour.lash_hits(TentaclesBehaviour.lash_points(L.base, L, tentidrill_time, combat.t), L, combat,
			tentidrill_width, tentidrill_knock, st.drill_source)
	st.lashes = (st.lashes as Array).filter(func(L: Dictionary) -> bool: return L.anim > 0.0)


func speed(st: Dictionary) -> float:
	return slow if st.get("on", false) else 1.0


# ---------------- the look ----------------

## The handle's angle now (from straight ahead, facing right): swinging through the arc, else at rest.
func _angle(st: Dictionary) -> float:
	var left: float = st.get("anim", 0.0)
	if left <= 0.0:
		return REST
	var k: float = 1.0 - left / anim
	var e: float = 1.0 - (1.0 - k) * (1.0 - k)
	return lerpf(half_arc, -half_arc, e) if st.get("flip", false) else lerpf(-half_arc, half_arc, e)


## The blade: a crescent off the top of the handle, its edge leading the swing. Handle frame: the
## handle runs along +x from the hand; `side` is which way the edge faces (+1: +y).
static func blade(side: float) -> PackedVector2Array:
	var pts: PackedVector2Array = []
	var o: Vector2 = Vector2(HANDLE - 40.0, 0.0)
	for i: int in 13:  # the outer curve (the edge), from the handle's top round to the tip
		var a: float = i / 12.0 * 2.5
		pts.append(o + Vector2(cos(a), sin(a) * side) * 40.0)
	for i: int in range(11, -1, -1):  # the back, thick at the handle, tapering to the tip
		var a: float = i / 12.0 * 2.5
		pts.append(o + Vector2(cos(a), sin(a) * side) * (40.0 - 13.0 * (1.0 - i / 12.0) - 1.0))
	return pts


static func _turned(pts: PackedVector2Array, a: float, face: float) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for q: Vector2 in pts:
		var r: Vector2 = q.rotated(a) + PIVOT
		out.append(Vector2(r.x * face, r.y))
	return out


func _parts(slot: PrimarySlot, st: Dictionary) -> Dictionary:
	var face: float = slot.player.face
	var a: float = _angle(st)
	var swinging: bool = st.get("anim", 0.0) > 0.0
	var side: float = (-1.0 if st.get("flip", false) else 1.0) if swinging else 1.0
	return { "shaft": _turned(PackedVector2Array([Vector2.ZERO, Vector2(HANDLE, 0.0)]), a, face),
		"blade": _turned(blade(side), a, face), "face": face }


func draw(canvas: Node2D, slot: PrimarySlot, _w: WeaponDef, st: Dictionary) -> void:
	var parts: Dictionary = _parts(slot, st)
	var shaft: PackedVector2Array = parts.shaft
	canvas.draw_line(shaft[0], shaft[1], SHAFT, 5.0)
	canvas.draw_line(shaft[0], shaft[1], color.darkened(0.3), 2.0)
	var bl: PackedVector2Array = parts.blade
	canvas.draw_colored_polygon(bl, color)
	canvas.draw_polyline(bl.slice(0, 13), EDGE, 1.5, true)  # the bright cutting edge
	var origin: Vector2 = slot.player.position
	for L: Dictionary in st.get("lashes", []):
		var pts: PackedVector2Array = TentaclesBehaviour.lash_points(L.base, L, tentidrill_time, Combat.current.t)
		TentaclesBehaviour.draw_lash(canvas, pts, -origin, Color("#5a2a8a"), tentidrill_width)
		TentaclesBehaviour.draw_lash(canvas, pts, -origin, color, tentidrill_width * 0.45)


## An additive layer over the player for the glow: round the blade, and the trail of a sweep.
func _glow_node(slot: PrimarySlot, w: WeaponDef, st: Dictionary) -> Node2D:
	var n: Variant = st.get("glow")
	if n != null and is_instance_valid(n):
		return n
	var node: Node2D = Node2D.new()
	var m: CanvasItemMaterial = CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	node.material = m
	node.draw.connect(func() -> void:
		if is_instance_valid(slot) and slot.list().has(w):
			_draw_glow(node, slot, st))
	slot.player.add_child(node)
	st.glow = node
	return node


func _draw_glow(n: Node2D, slot: PrimarySlot, st: Dictionary) -> void:
	var parts: Dictionary = _parts(slot, st)
	var bl: PackedVector2Array = parts.blade
	var ring: PackedVector2Array = bl.duplicate()
	ring.append(bl[0])
	var pulse: float = 0.8 + 0.2 * sin((Combat.current.t if Combat.current != null else 0.0) * 6.0)
	n.draw_polyline(ring, Color(color, 0.12 * pulse), 14.0, true)
	n.draw_polyline(ring, Color(color, 0.25 * pulse), 6.0, true)
	var left: float = st.get("anim", 0.0)
	if left <= 0.0:
		return
	var k: float = 1.0 - left / anim
	var face: float = st.get("face", parts.face)
	var now: float = _angle(st)
	var from: float = half_arc if st.get("flip", false) else -half_arc
	n.draw_set_transform(Vector2.ZERO, 0.0, Vector2(face, 1.0))
	for i: int in 4:  # the trail: bands out to the reach, fading
		var r: float = reach * (0.55 + 0.15 * i)
		n.draw_arc(PIVOT, r, minf(from, now), maxf(from, now), 24, Color(color, (0.5 - 0.1 * i) * (1.0 - k)),
			(10.0 - 2.0 * i) * (1.0 - k * 0.6), true)
	n.draw_set_transform(Vector2.ZERO)
