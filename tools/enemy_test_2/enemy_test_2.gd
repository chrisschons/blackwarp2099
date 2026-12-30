class_name EnemyTest2
extends EnemyTest
## The second batch of enemies (content/enemies/batch2/), the same way as the first: a batch at a time, and you
## can't die. Open enemy_test_2.tscn and press F6. The small ones first, one faction after another; then the
## mid-size ones; then the bosses.
## N / B: the next or last kind. H: the next mid-size one. G: the next boss.
## P: your weapons and relics (Respawn there starts this kind again).

const BATCH: String = "res://content/enemies/batch2/"
const AIR: DungeonFoe.Where = DungeonFoe.Where.AIR
const SURFACE: DungeonFoe.Where = DungeonFoe.Where.SURFACE
const GROUND: DungeonFoe.Where = DungeonFoe.Where.GROUND
## In the order they come: how many at once, where, and who comes with them.
const SMALL: Dictionary[String, Dictionary] = {
	"The Loud": { "tweeter": [6], "metronome": [4], "cymbal": [4], "woofer": [3], "axeman": [3], "bassist": [3], "feedback": [3], "vinyl": [4],
		"boombox": [2], "accordion": [2], "roadie": [1, AIR, ["axeman", "bassist", "woofer"]] },
	"The Overgrowth": { "seedling": [8], "snapper": [4, SURFACE], "pitcher": [4, SURFACE], "sundew": [4, SURFACE], "sporepuff": [6], "dandelion": [4],
		"bramble": [3], "sunflare": [3, SURFACE], "corpse-bloom": [2, SURFACE] },
	"The Cold": { "frostling": [5], "rime": [4], "hailstone": [4], "cryo": [2] },
	"The Fleet": { "trooper": [6], "grenadier": [4], "sniper": [3], "mine-layer": [4], "torpedo": [6], "bomber": [2], "grappler": [2],
		"medic": [2, AIR, ["trooper", "trooper", "trooper", "grenadier"]] },
	"The Odd": { "leech": [5], "cuckoo": [6], "kite": [3], "mimic": [2], "lurker": [4], "boxer": [3], "bubbler": [3], "magnet": [2], "cubit": [2], "prism": [2], "wrecker": [2],
		"ouroboros": [1], "gate": [1] },
}
const MID: Dictionary[String, Dictionary] = {
	"The Fleet": { "captain": [1], "gunship": [1], "dropship": [1] },
	"The Loud": { "stack": [1], "shredder": [1], "drummer": [1] },
	"The Overgrowth": { "hydra-trap": [1, GROUND], "strangler": [1] },
	"The Cold": { "hoarfrost": [1] },
	"The Odd": { "claw": [1] },
}
const BOSS: Dictionary[String, Dictionary] = {
	"The Fleet": { "dreadnought": [1] },
	"The Loud": { "headliner": [1], "choir": [1] },
	"The Overgrowth": { "mawrose": [1, GROUND] },
	"The Cold": { "winter": [1], "skywhale": [1] },
	"The Odd": { "geode": [1], "puppeteer": [1], "rider": [1], "clockwork": [1] },
}
## The big ones start further off.
const BIG_NEAR: float = 520.0

static var _was_at: int = 0

## id → [how many, where, who with, faction]
var _how: Dictionary[String, Array] = {}


func find_kinds() -> Array[DungeonFoe]:
	var out: Array[DungeonFoe] = []
	for part: Dictionary in [SMALL, MID, BOSS]:
		for faction: String in part:
			for id: String in part[faction]:
				var how: Array = part[faction][id]
				var f: DungeonFoe = DungeonFoe.new()
				f.enemy = load(BATCH + id + ".tres")
				f.where = how[1] if how.size() > 1 else AIR
				f.wave_weight = 0.5 if part == MID else 1.0
				out.append(f)
				_how[id] = [how[0], f.where, how[2] if how.size() > 2 else [], faction]
	return out


func _how_of(foe: DungeonFoe) -> Array:
	return _how[foe.enemy.resource_path.get_file().get_basename()]


func batch_size(foe: DungeonFoe) -> int:
	return _how_of(foe)[0]


func friends(foe: DungeonFoe) -> Array[EnemyDef]:
	var out: Array[EnemyDef] = []
	out.assign((_how_of(foe)[2] as Array).map(func(id: String) -> EnemyDef: return load(BATCH + id + ".tres")))
	return out


func distances(foe: DungeonFoe) -> Vector2:
	return Vector2(BIG_NEAR, FAR) if foe.enemy.boss_bar or mid_size(foe) else Vector2(NEAR, FAR)


func recall() -> int:
	return _was_at


func remember(i: int) -> void:
	_was_at = i


## G: the next boss.
func newest_after(i: int) -> int:
	for k: int in range(1, kinds.size() + 1):
		if kinds[(i + k) % kinds.size()].enemy.boss_bar:
			return (i + k) % kinds.size()
	return i


func group(i: int) -> String:
	return "%s   ·   " % _how_of(kinds[i])[3]


func hint() -> String:
	return "N  next    B  back    H  next mid-size    G  next boss    P  weapons"
