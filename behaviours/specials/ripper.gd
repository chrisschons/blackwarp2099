@tool
class_name RipperBehaviour
extends SpecialBehaviour
## Ripper: one claw of a shot, straight ahead (its projectile in `on_fire`). Where it hits an enemy the
## air tears open, from there on the way it was flying: the tip races on, cutting what it reaches, and
## the tear stays open and hurts whatever touches it (RipTear). More charge: a bigger shot that hits
## harder, and a longer, wider, stronger tear that stays open longer. A miss leaves nothing.

@export_group("Shot")
## Its size, from no charge to full.
@export_range(1, 60, 0.5, "suffix:px") var radius_min: float = 9.0
@export_range(1, 60, 0.5, "suffix:px") var radius_max: float = 20.0
## The hit, and the cut to what the tip reaches after it, from no charge to full.
@export_range(0, 50, 0.1) var damage_min: float = 3.0
@export_range(0, 50, 0.1) var damage_max: float = 9.0

@export_group("Tear")
## From no charge to full: how long it is, and how wide in the middle.
@export_range(10, 1500, 5, "suffix:px") var length_min: float = 130.0
@export_range(10, 1500, 5, "suffix:px") var length_max: float = 520.0
@export_range(2, 200, 1, "suffix:px") var width_min: float = 22.0
@export_range(2, 200, 1, "suffix:px") var width_max: float = 72.0
## How long it stays open, from no charge to full.
@export_range(0.1, 20, 0.1, "suffix:s") var life_min: float = 2.5
@export_range(0.1, 20, 0.1, "suffix:s") var life_max: float = 4.0
## Damage a second to whatever touches it (each tear on its own), from no charge to full.
@export_range(0, 50, 0.1) var dps_min: float = 2.0
@export_range(0, 50, 0.1) var dps_max: float = 12.0
## How fast its tip races on from the hit.
@export_range(100, 5000, 50, "suffix:px/s") var tip_speed: float = 1500.0
## How strongly a tear's damage sets off relics, × the cut's (it hits often).
@export_range(0, 1, 0.05) var tear_proc: float = 0.2

## A tear starts this far before the hit, so its point is just outside the enemy…
const BACK: float = 14.0
## …and terrain never makes it shorter than this.
const LENGTH_LEAST: float = 60.0


func release(slot: SpecialSlot, w: WeaponDef, _st: Dictionary, c: float, _n: int, source: HitSource) -> void:
	var p: Player = slot.player
	for shot: ProjectileDef in w.on_fire:
		var over: Dictionary = { "radius": lerpf(radius_min, radius_max, c), "damage": lerpf(damage_min, damage_max, c),
			"on_hit": tear_open.bind(c, source) }
		Combat.current.bullets.add(shot, p.position + Vector2(w.from.x * p.face, w.from.y),
			Vector2(p.face * shot.speed, 0.0), null, source, false, 1.0, 0, over)


## The shot hit `e` at `at`, flying at `vel`: a tear opens there.
func tear_open(e: Enemy, at: Vector2, vel: Vector2, c: float, source: HitSource) -> void:
	var combat: Combat = Combat.current
	var dir: float = -1.0 if vel.x < 0.0 else 1.0
	var start: Vector2 = at - Vector2(BACK * dir, 0.0)
	var area: Area = Area.current(combat)
	var tear: RipTear = RipTear.new()
	tear.length = clear_length(area.solids if area != null else null, start, dir, lerpf(length_min, length_max, c))
	tear.width = lerpf(width_min, width_max, c)
	tear.life = lerpf(life_min, life_max, c)
	tear.dps = lerpf(dps_min, dps_max, c)
	tear.damage = lerpf(damage_min, damage_max, c)
	tear.tip_speed = tip_speed
	tear.color = color
	tear.cut_source = source
	tear.source = HitSource.of_weapon(source.weapon, tear_proc)
	tear.done = [e]  # (the shot itself hit this one)
	tear.position = start
	tear.rotation = 0.0 if dir > 0.0 else PI
	combat.zones.add_child(tear)
	Sfx.play(&"tear", at)


## How long a tear from `start` can be before it runs into terrain.
static func clear_length(solids: Solids, start: Vector2, dir: float, length: float) -> float:
	if solids == null:
		return length
	var l: float = LENGTH_LEAST
	while l < length:
		if solids.has_point_fast(start + Vector2(dir * l, 0.0)):
			return l
		l += 8.0
	return length
