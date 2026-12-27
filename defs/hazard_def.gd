@tool
class_name HazardDef
extends Resource
## One kind of hazard in the terrain (plans/dungeons.md, "Hazards"): where it can go, how it's timed
## and how hard it hits. Drawn and run by DungeonHazard. The ones a dungeon can have: DungeonDef.hazards.

## FLAME: a jet of fire. GEYSER: a column of hot water that throws you up. ENGINE: a thruster's burst,
## half the screen high. ARC: a gate of electricity to the terrain opposite. SPIKE: a stalactite that
## falls when you pass under it. TENTACLES: a nest of arms that reach for you.
enum Kind { FLAME, GEYSER, ENGINE, ARC, SPIKE, TENTACLES }
enum Phase { IDLE, WARN, ACTIVE }

@export var kind: Kind = Kind.FLAME
@export var name: String = ""
@export var color: Color = Color("#ff7a2e")

@export_group("Timing")
@export_range(0, 60, 0.1, "suffix:s") var idle: float = 3.0
## The warning before it goes off.
@export_range(0, 10, 0.1, "suffix:s") var warn: float = 1.2
@export_range(0, 20, 0.1, "suffix:s") var active: float = 2.0

@export_group("Reach")
@export_range(0, 1000, 5, "suffix:px") var width: float = 120.0
@export_range(0, 4000, 10, "suffix:px") var length: float = 460.0
## It's only put where it has this much room in front of it.
@export_range(0, 4000, 10, "suffix:px") var length_min: float = 300.0

@export_group("Hit")
@export_range(0, 20, 0.5) var damage: float = 1.0
## Hurts enemies too, this much every quarter second.
@export_range(0, 100, 0.5) var enemy_damage: float = 4.0
## Pushes you along at up to this speed.
@export_range(0, 3000, 10, "suffix:px/s") var push: float = 0.0

@export_group("Where")
@export var on_floor: bool = true
@export var on_walls: bool = true
@export var on_ceiling: bool = true
## This many of them in a room.
@export_range(1, 10, 1) var most: int = 3

@export_group("Tentacles")
@export var tentacle: TentacleDef
@export_range(1, 8, 1) var arms: int = 3


func cycle() -> float:
	return maxf(0.1, idle + warn + active)


## Which part of its cycle it's in at time t, and how far through that part (0–1).
func phase_at(t: float) -> Dictionary:
	var at: float = fposmod(t, cycle())
	if at < idle:
		return { "phase": Phase.IDLE, "k": at / maxf(idle, 0.001) }
	at -= idle
	if at < warn:
		return { "phase": Phase.WARN, "k": at / maxf(warn, 0.001) }
	return { "phase": Phase.ACTIVE, "k": clampf((at - warn) / maxf(active, 0.001), 0.0, 1.0) }


## Can it go on terrain facing this way?
func takes(normal: Vector2) -> bool:
	if normal.y < -0.8:
		return on_floor
	if normal.y > 0.8:
		return on_ceiling
	return on_walls and absf(normal.x) > 0.8
