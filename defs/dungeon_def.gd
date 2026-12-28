@tool
class_name DungeonDef
extends Resource
## A dungeon: its rooms, and the rules for joining them into a run (plans/dungeons.md).
## The generator is DungeonLayout. File: content/dungeon.tres.

const PATH: String = "res://content/dungeon.tres"
const WEAPONS_DIR: String = "res://content/weapons"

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
## At most this many enemies in a room at the highest danger; fewer below it, in proportion.
@export_range(1, 200, 1) var foes_max: int = 40
## The danger a run starts at. Budgets and waves are multiplied by it.
@export_range(0.1, 5, 0.05) var danger_start: float = 0.5
## Each dungeon after the first starts this much higher, and every minute in one adds
## `danger_per_minute`, by `danger_rise_max` at most. Never past `danger_max`.
@export_range(0, 2, 0.05) var danger_per_dungeon: float = 0.35
@export_range(0, 2, 0.01) var danger_per_minute: float = 0.08
@export_range(0, 5, 0.05) var danger_rise_max: float = 0.5
@export_range(1, 10, 0.1) var danger_max: float = 3.0
## A cleared room fills up again when you come back after this long. One you left uncleared always does.
@export_range(0, 600, 5, "suffix:s") var reset_after: float = 30.0
## One of these is the guardian.
@export var guardians: Array[EnemyDef] = []
## Its health in dungeon 1, against its def's.
@export_range(0.05, 5, 0.05) var guardian_health: float = 0.25
## Each dungeon after the first, enemies and guardians have this much more health (0.15 = 15%).
@export_range(0, 2, 0.01) var health_step: float = 0.15

@export_group("Guardian's fight")
## Enemies alive in the guardian's room, its own small eyes included, once the fight has built up.
## One number for each dungeon from the first; deeper ones use the last.
@export var guardian_crowd: PackedInt32Array = [8, 16, 28, 42, 54]
## Seconds the fight takes to build up to that in dungeon 1; quicker in later ones, down to 0.6 of it in
## the fifth.
@export_range(0, 120, 1, "suffix:s") var guardian_build_up: float = 15.0
## From this dungeon on, enemies that shoot come as well as ones that rush you, and big ones arrive.
@export_range(1, 20, 1) var guardian_wild_from: int = 4
## When the big ones arrive: the first in `guardian_wild_from`, one more in each dungeon after it.
@export var guardian_big_at: PackedFloat32Array = [10.0, 24.0]

@export_group("Hazards")
@export var hazards: Array[HazardDef] = []
## A run uses this many kinds of hazard, and this many in each room that has any.
@export_range(0, 6, 1) var hazard_kinds_min: int = 1
@export_range(0, 6, 1) var hazard_kinds_max: int = 3
@export_range(1, 10, 1) var hazards_min: int = 1
@export_range(1, 10, 1) var hazards_max: int = 3
## The share of fight rooms with hazards.
@export_range(0, 1, 0.05) var hazard_rooms: float = 0.7

@export_group("Breakables")
@export var breakables: Array[BreakableDef] = []
## Groups of them for each cell of the room: where nobody fights (entry, vaults, rest), and in a fight room.
@export_range(0, 20, 0.5) var clusters_quiet: float = 5.0
@export_range(0, 20, 0.5) var clusters_fight: float = 3.0
## How many in a group.
@export_range(1, 20, 1) var cluster_min: int = 3
@export_range(1, 20, 1) var cluster_max: int = 6

@export_group("Weapons and summons")
## What a run starts with. (How many you can hold: Tune.primaries_max, specials_max.)
@export var start_weapons: Array[WeaponDef] = []
## How many weapons and summons a guardian offers. You keep one.
@export_range(1, 5, 1) var offers: int = 3
## From this dungeon on, summons come faster: winning the arena offers as many summons too, and one of
## each set of offers is a summon you already hold, to stack.
@export_range(1, 10, 1) var summons_from: int = 2

@export_group("Length estimate")
@export_range(50, 1000, 5, "suffix:px/s") var flight_speed: float = 380.0
## Real flying takes this many times the straight distance.
@export_range(1, 4, 0.05) var flight_slack: float = 1.5
## Seconds for each door (the fade).
@export_range(0, 3, 0.05, "suffix:s") var door_time: float = 0.45


static func main() -> DungeonDef:
	return load(PATH) as DungeonDef


## The danger this long into dungeon `n` of a run (from 1).
func danger_at(n: int, seconds: float) -> float:
	return minf(danger_max, danger_start + danger_per_dungeon * maxi(0, n - 1) \
		+ minf(danger_rise_max, danger_per_minute * seconds / 60.0))


## The most enemies in a room at this danger.
func crowd_at(danger: float) -> int:
	return maxi(1, roundi(foes_max * minf(1.0, danger / danger_max)))


## The most enemies in the guardian's room in dungeon `n`.
func guardian_crowd_at(n: int) -> int:
	return guardian_crowd[clampi(n - 1, 0, guardian_crowd.size() - 1)] if not guardian_crowd.is_empty() else 0


## Dungeon n's health multiplier.
func health_at(n: int) -> float:
	return 1.0 + health_step * maxi(0, n - 1)


## Everything a guardian can offer: every weapon and summon but the legendaries.
static func pool() -> Array[WeaponDef]:
	var out: Array[WeaponDef] = []
	for f: String in ResourceLoader.list_directory(WEAPONS_DIR):
		if f.ends_with(".tres"):
			var w: WeaponDef = load(WEAPONS_DIR.path_join(f)) as WeaponDef
			if w != null and not w.legendary:
				out.append(w)
	return out


## `n` different ones, every one as likely as any other.
static func draw_offers(from: Array[WeaponDef], n: int, rng: RandomNumberGenerator) -> Array[WeaponDef]:
	var bag: Array[WeaponDef] = from.duplicate()
	var out: Array[WeaponDef] = []
	while out.size() < n and not bag.is_empty():
		out.append(bag.pop_at(rng.randi_range(0, bag.size() - 1)))
	return out


## The same, but one of them (at random) is a summon you hold. Unchanged if one already is, or you
## hold none that stacks.
static func with_a_copy(offers_now: Array[WeaponDef], held: Array[WeaponDef], rng: RandomNumberGenerator) -> Array[WeaponDef]:
	var stacks: Array[WeaponDef] = held.filter(func(w: WeaponDef) -> bool: return not w.legendary)
	var out: Array[WeaponDef] = offers_now.duplicate()
	if out.is_empty() or stacks.is_empty() or out.any(func(w: WeaponDef) -> bool: return stacks.has(w)):
		return out
	out[rng.randi_range(0, out.size() - 1)] = stacks[rng.randi_range(0, stacks.size() - 1)]
	return out


func of_kind(kind: DungeonRoomDef.Kind) -> Array[DungeonRoomDef]:
	return rooms.filter(func(r: DungeonRoomDef) -> bool: return r != null and r.kind == kind)
