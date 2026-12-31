class_name EnemyRush
extends EnemyTest2
## Both batches of enemies (tools/enemy_test and tools/enemy_test_2) sorted into three scenes: enemy_rush.tscn,
## midboss_rush.tscn and boss_rush.tscn. A batch at a time, and you can't die. The title screen opens them.
## N / B: the next or last kind. P: your weapons and relics, and the way back to the title screen.
## New enemies in content/enemies/ join by themselves, in the scene they belong to (part_of).

enum Part { ENEMIES, MIDBOSSES, BOSSES }

## One of the first batch with this much health is a midboss, if it hasn't a boss's health bar.
const MIDBOSS_HP: float = 90.0

@export var part: Part = Part.ENEMIES

static var _were_at: Dictionary[Part, int] = {}  ## the kind you were on in each, for Respawn


## The first batch's, then the second's.
func find_kinds() -> Array[DungeonFoe]:
	var out: Array[DungeonFoe] = EnemyTest.all_kinds()
	var second: Array[DungeonFoe] = super()  # (fills _how for its own)
	for f: DungeonFoe in out:
		_how[f.enemy.resource_path.get_file().get_basename()] = [size_by_cost(f), f.where, EnemyTest.company(f), ""]
	out.append_array(second)
	return out.filter(func(f: DungeonFoe) -> bool: return part_of(f) == part)


static func part_of(foe: DungeonFoe) -> Part:
	if foe.enemy.boss_bar:
		return Part.BOSSES
	if mid_size(foe) or (foe.enemy.hp >= MIDBOSS_HP and not foe.enemy.resource_path.begins_with(BATCH)):
		return Part.MIDBOSSES
	return Part.ENEMIES


func friends(foe: DungeonFoe) -> Array[EnemyDef]:
	var from: String = foe.enemy.resource_path.get_base_dir() + "/"
	var out: Array[EnemyDef] = []
	out.assign((_how_of(foe)[2] as Array).map(func(id: String) -> EnemyDef: return load(from + id + ".tres")))
	return out


func distances(_foe: DungeonFoe) -> Vector2:
	return Vector2(NEAR if part == Part.ENEMIES else BIG_NEAR, FAR)


func recall() -> int:
	return _were_at.get(part, 0)


func remember(i: int) -> void:
	_were_at[part] = i


func group(i: int) -> String:
	return "" if _how_of(kinds[i])[3] == "" else super(i)


func hint() -> String:
	return "N  next    B  back    P  weapons, title screen"


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k != null and k.physical_keycode in [KEY_H, KEY_G]:  # (nothing to skip to: they're all of one sort)
		return
	super(event)
