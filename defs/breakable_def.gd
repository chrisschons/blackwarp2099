@tool
class_name BreakableDef
extends EnemyDef
## One kind of breakable thing in a dungeon room (plans/dungeons.md, "Breakables"): how tough it is
## (`hp`, `radius`), what it leaves (`ink`, `scrap`, `meter`) and where it can go. Drawn and run by
## Breakable. The ones a dungeon can have: DungeonDef.breakables.

## URN: a clay pot. CRYSTALS: a cluster out of any surface. SAC: a bulb full of ink. POD: hangs from
## the ceiling on a thread. FIRE_POT: blows up, and takes what's near with it (never you).
enum Kind { URN, CRYSTALS, SAC, POD, FIRE_POT }

@export var kind: Kind = Kind.URN

@export_group("Drops")
## The share of the super's meter breaking it fills (its ink fills a little more).
@export_range(0, 1, 0.005) var meter: float = 0.01

@export_group("Blast")
## 0: it just breaks.
@export_range(0, 1000, 5, "suffix:px") var blast_radius: float = 0.0
@export_range(0, 500, 1) var blast_damage: float = 0.0

@export_group("Where")
@export var on_floor: bool = true
@export var on_walls: bool = false
@export var on_ceiling: bool = false
## It hangs this far off the surface.
@export_range(0, 400, 5, "suffix:px") var hang: float = 0.0
## Picked this often against the others.
@export_range(0, 10, 0.1) var weight: float = 1.0


## Can it go on terrain facing this way?
func takes(normal: Vector2) -> bool:
	if normal.y < -0.75:
		return on_floor
	if normal.y > 0.75:
		return on_ceiling
	return on_walls


## Its middle, on a surface at `point`. One that hangs does so straight down.
func centre(point: Vector2, normal: Vector2) -> Vector2:
	return point + out_of(normal) * (hang + radius * 0.85)


## The way it points out of a surface facing `normal`.
func out_of(normal: Vector2) -> Vector2:
	return Vector2.DOWN if hang > 0.0 else normal
