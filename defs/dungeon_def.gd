@tool
class_name DungeonDef
extends Resource
## How dungeon runs play (plans/dungeon-runs.md): what a dungeon is made of, how each one gets
## harder than the last, and what a run starts with. The one in use: content/dungeon/dungeon.tres.

const PATH: String = "res://content/dungeon/dungeon.tres"
const WEAPONS_DIR: String = "res://content/weapons"

@export_group("Rooms")
## Fight rooms before the boss.
@export_range(0, 12, 1) var fights: int = 2
## The areas fight rooms are drawn from (none repeats in a dungeon until all have been used).
@export var fight_rooms: Array[StringName] = []
@export var boss_room: StringName
## They take turns, dungeon by dungeon, in this order.
@export var bosses: Array[DungeonBoss] = []

@export_group("Each dungeon after the first")
## Enemies and bosses have this much more health (0.15 = 15% of dungeon 1's).
@export_range(0, 2, 0.01) var health_step: float = 0.15
## Fight rooms go up to this many more enemies at once, never past `count_cap`.
@export_range(0, 20, 1) var count_step: int = 2
@export_range(1, 200, 1) var count_cap: int = 34

@export_group("Reward")
## How many weapons and summons the boss offers. You keep one.
@export_range(1, 5, 1) var offers: int = 3

@export_group("Start")
## What a new run starts with.
@export var start_weapons: Array[WeaponDef] = []


static func main() -> DungeonDef:
	return load(PATH) as DungeonDef


## Dungeon n's health multiplier (n from 1).
func health_at(n: int) -> float:
	return 1.0 + health_step * maxi(0, n - 1)


## The most enemies at once in dungeon n, for a room whose wave goes up to `base`.
func count_at(base: int, n: int) -> int:
	return maxi(base, mini(count_cap, base + count_step * maxi(0, n - 1)))


## Dungeon n's boss.
func boss_at(n: int) -> DungeonBoss:
	return bosses[(maxi(1, n) - 1) % bosses.size()] if not bosses.is_empty() else null


## A dungeon's rooms in order: `fights` fight rooms, then the boss's.
func pick_rooms(rng: RandomNumberGenerator) -> Array[StringName]:
	var out: Array[StringName] = []
	var bag: Array[StringName] = []
	while out.size() < fights and not fight_rooms.is_empty():
		if bag.is_empty():
			bag = fight_rooms.duplicate()
		var id: StringName = bag.pop_at(rng.randi_range(0, bag.size() - 1))
		if bag.size() > 0 and not out.is_empty() and out.back() == id:  # (a fresh bag: not twice running)
			bag.append(id)
			continue
		out.append(id)
	out.append(boss_room)
	return out


## Everything a boss can offer: every weapon and summon but the legendaries.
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
