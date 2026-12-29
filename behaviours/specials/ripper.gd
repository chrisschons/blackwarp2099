@tool
class_name RipperBehaviour
extends SpecialBehaviour
## Ripper: claws the air open. Each charge is one rip, at the nearest enemies in reach (one each, then
## round again; with none, in front of you). A rip cuts what's on it, and stays open as a tear that
## hurts whatever touches it (RipTear). More charge: longer rips that cut harder and stay open longer.
## Rips at the same enemy land as claw marks: three side by side, the next three crossing them.

## The rips come out this far apart.
@export_range(0, 1, 0.005, "suffix:s") var every: float = 0.06
## How far away it can rip.
@export_range(0, 1000, 5, "suffix:px") var reach: float = 300.0
## With nothing in reach, it rips this far in front of you.
@export_range(0, 1000, 5, "suffix:px") var ahead: float = 130.0
## Claw marks at the same place are this far apart.
@export_range(0, 100, 1, "suffix:px") var gap: float = 24.0

@export_group("Rip")
## A tear's length and its width in the middle, from no charge to full.
@export_range(10, 600, 5, "suffix:px") var length_min: float = 120.0
@export_range(10, 600, 5, "suffix:px") var length_max: float = 200.0
@export_range(2, 100, 1, "suffix:px") var width: float = 24.0
## The cut itself, once, from no charge to full.
@export_range(0, 50, 0.1) var damage_min: float = 2.0
@export_range(0, 50, 0.1) var damage_max: float = 3.0
@export_range(0, 1000, 10) var knock: float = 40.0

@export_group("Tear")
## How long a tear stays open, from no charge to full.
@export_range(0.1, 20, 0.1, "suffix:s") var life_min: float = 2.5
@export_range(0.1, 20, 0.1, "suffix:s") var life_max: float = 4.0
## Damage a second to whatever touches it (each tear on its own).
@export_range(0, 50, 0.1) var dps: float = 2.0
## How strongly a tear's damage sets off relics, × the cut's (it hits often).
@export_range(0, 1, 0.05) var tear_proc: float = 0.2


func release(_slot: SpecialSlot, _w: WeaponDef, st: Dictionary, c: float, n: int, source: HitSource) -> void:
	if not st.has("volleys"):
		st.volleys = []
	(st.volleys as Array).append({ "n": n, "i": 0, "t": 0.0, "c": c, "source": source, "marks": {}, "ahead": 0 })


func tick_special(slot: SpecialSlot, _w: WeaponDef, st: Dictionary, delta: float) -> void:
	if not st.has("volleys") or (st.volleys as Array).is_empty():
		return
	for v: Dictionary in st.volleys:
		while v.i < v.n and v.t >= v.i * every:
			_rip(slot.player, v)
			v.i += 1
		v.t += delta
	st.volleys = (st.volleys as Array).filter(func(v: Dictionary) -> bool: return v.i < v.n)


func _rip(p: Player, v: Dictionary) -> void:
	var combat: Combat = Combat.current
	var e: Enemy = _pick(combat, p.position, v.marks)
	var at: Vector2 = p.position + Vector2(ahead * p.face, 0.0)
	var k: int = v.ahead
	if e != null:
		var part: Vector3 = e.nearest_part(p.position)
		at = Vector2(part.x, part.y)
		k = v.marks.get(e.get_instance_id(), 0)
		v.marks[e.get_instance_id()] = k + 1
	else:
		v.ahead += 1
	var toward: float = (at - p.position).angle() if at.distance_to(p.position) > 1.0 else 0.0
	var m: Transform2D = mark(k, toward, gap)
	var source: HitSource = v.source
	var tear: RipTear = RipTear.new()
	tear.position = at + m.origin
	tear.rotation = m.get_rotation()
	tear.length = lerpf(length_min, length_max, v.c)
	tear.width = width
	tear.life = lerpf(life_min, life_max, v.c)
	tear.dps = dps
	tear.color = color
	tear.source = HitSource.of_weapon(source.weapon, tear_proc)
	combat.zones.add_child(tear)
	tear.cut(combat, lerpf(damage_min, damage_max, v.c), knock, source)
	Sfx.play(&"tear", tear.position)


## The enemy the next rip goes for: the nearest in reach with the fewest marks from this release.
func _pick(combat: Combat, from: Vector2, marks: Dictionary) -> Enemy:
	var passed: Array[Enemy] = []
	var best: Enemy = null
	var fewest: int = 1 << 30
	while true:
		var e: Enemy = combat.nearest_target(from, reach, passed)
		if e == null or (e is Breakable and best != null):  # (enemies first)
			return best
		var n: int = marks.get(e.get_instance_id(), 0)
		if n < fewest:
			fewest = n
			best = e
		if n == 0:
			return best
		passed.append(e)
	return best


## Where the k-th rip at one place goes: its turn, and its shift from the middle. Three side by side
## (middle, then either side of it), slanting across the way you face it; the next three slant the other way.
static func mark(k: int, toward: float, gap_: float) -> Transform2D:
	var turn: float = toward + (0.9 if (k / 3) % 2 == 0 else -0.9) + (k / 6) * 0.35
	var side: float = [0.0, 1.0, -1.0][k % 3]
	return Transform2D(turn, Vector2.from_angle(turn).orthogonal() * side * gap_)
