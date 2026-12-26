@tool
class_name DungeonDef
extends Resource
## A dungeon: its rooms, and the rules for joining them into a run (plans/dungeons.md).
## The generator is DungeonLayout. File: content/dungeon.tres.

const PATH: String = "res://content/dungeon.tres"

@export var rooms: Array[DungeonRoomDef] = []

@export_group("Main path")
## Rooms between the entry and the guardian (a random pick between min and max).
@export_range(1, 20, 1) var path_min: int = 5
@export_range(1, 20, 1) var path_max: int = 6
## Kinds every main path has, one each.
@export var path_always: Array[DungeonRoomDef.Kind] = [DungeonRoomDef.Kind.LONG, DungeonRoomDef.Kind.TALL,
	DungeonRoomDef.Kind.ARENA]
## The rest of the path is picked from these (list a kind twice to see it twice as often).
@export var path_fill: Array[DungeonRoomDef.Kind] = [DungeonRoomDef.Kind.SMALL, DungeonRoomDef.Kind.SMALL,
	DungeonRoomDef.Kind.MEDIUM]

@export_group("Side branches")
## Vaults right off the main path, vaults behind a small room, and rest rooms.
@export_range(0, 5, 1) var vaults: int = 1
@export_range(0, 5, 1) var hidden_vaults: int = 1
@export_range(0, 5, 1) var rests: int = 1

@export_group("Loops")
## At most this many unused doors that already face each other are joined up.
@export_range(0, 10, 1) var loops_max: int = 2
## A loop only joins rooms that are this many doors apart the other way round, so it's a real shortcut.
@export_range(2, 10, 1) var loop_steps_min: int = 3
## Layouts to try for one with a loop before settling for one without. 0: don't look for one.
@export_range(0, 50, 1) var loop_tries: int = 12

@export_group("Enemies")
@export var foes: Array[DungeonFoe] = []
## A room picks this many kinds of enemy (its waves bring the same ones).
@export_range(1, 10, 1) var kinds_min: int = 3
@export_range(1, 10, 1) var kinds_max: int = 4
## Each door further from the entry adds this share to a room's budget.
@export_range(0, 1, 0.01) var budget_growth: float = 0.08
## At most this many enemies waiting in a room, or alive in its waves.
@export_range(1, 200, 1) var foes_max: int = 40
## Danger starts at 1 and rises by this every minute of the run, up to `danger_max`. Budgets and
## waves are multiplied by it.
@export_range(0, 2, 0.05) var danger_per_minute: float = 0.25
@export_range(1, 10, 0.1) var danger_max: float = 3.0
## A cleared room fills up again when you come back after this long. One you left uncleared always does.
@export_range(0, 600, 5, "suffix:s") var reset_after: float = 30.0
## One of these is the guardian.
@export var guardians: Array[EnemyDef] = []

@export_group("Hazards")
@export var hazards: Array[HazardDef] = []
## A run uses this many kinds of hazard, and this many in each room that has any.
@export_range(0, 6, 1) var hazard_kinds_min: int = 1
@export_range(0, 6, 1) var hazard_kinds_max: int = 3
@export_range(1, 10, 1) var hazards_min: int = 1
@export_range(1, 10, 1) var hazards_max: int = 3
## The share of fight rooms with hazards.
@export_range(0, 1, 0.05) var hazard_rooms: float = 0.7

@export_group("Weapons and summons")
## You start with one of each and can hold this many of each.
@export_range(1, 8, 1) var weapons_max: int = 3
## Each kill without a drop makes the next one this much likelier to drop one.
@export_range(0, 0.5, 0.0005) var drop_step: float = 0.0025

@export_group("Length estimate")
@export_range(50, 1000, 5, "suffix:px/s") var flight_speed: float = 380.0
## Real flying takes this many times the straight distance.
@export_range(1, 4, 0.05) var flight_slack: float = 1.5
## Seconds for each door (the fade).
@export_range(0, 3, 0.05, "suffix:s") var door_time: float = 0.45


static func main() -> DungeonDef:
	return load(PATH) as DungeonDef


## The danger this long into a run.
func danger_at(seconds: float) -> float:
	return minf(danger_max, 1.0 + danger_per_minute * seconds / 60.0)


func of_kind(kind: DungeonRoomDef.Kind) -> Array[DungeonRoomDef]:
	return rooms.filter(func(r: DungeonRoomDef) -> bool: return r != null and r.kind == kind)
