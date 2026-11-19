extends Node
## What persists between runs (autoload `Progress`): level, ink, scrap, what's unlocked and the
## keyholes found. Saved as JSON to `user://progress.json`; loaded on start, saved on quit.

signal changed
## A level was gained (ink reached the next level).
signal leveled(level: int)

const PATH: String = "user://progress.json"
const VERSION: int = 1
const START_WEAPONS: Array[String] = ["crystals", "bomb"]

var level: int = 1
var ink: int = 0
var scrap: int = 0
## Weapon and relic ids (their .tres file names).
var unlocked_weapons: Array[String] = []
var unlocked_relics: Array[String] = []
var keyholes: Array[String] = []
## Where it saves (tests point it elsewhere).
var path: String = PATH


# The old notes' curves (theblackwarp game/progress.js; there INK_LEVELS was off, here it's on).

## Ink needed to go from `lv` to the next level.
static func ink_to_next(lv: int) -> int:
	return roundi(12.0 * pow(1.6, lv - 1))


static func max_hp_for(lv: int) -> int:
	return roundi(Tune.hp_base * pow(1.15, lv - 1))


static func damage_for(lv: int) -> float:
	return pow(1.13, lv - 1)


## Add experience ink; levels up as often as it fills. Returns the levels gained.
func gain_ink(n: int) -> int:
	ink += n
	var gained: int = 0
	while ink >= ink_to_next(level):
		ink -= ink_to_next(level)
		level += 1
		gained += 1
		leveled.emit(level)
	changed.emit()
	return gained


func _ready() -> void:
	reset()
	load_file()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_file()


## Back to a new player's progress (doesn't touch the file).
func reset() -> void:
	level = 1
	ink = 0
	scrap = 0
	unlocked_weapons = START_WEAPONS.duplicate()
	unlocked_relics = []
	keyholes = []
	changed.emit()


func save_file() -> Error:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("Progress: can't write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(to_dict(), "\t"))
	return OK


## Loads the file if there is one. A missing file is fine (a new player); a broken one is reported
## and left alone.
func load_file() -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		push_error("Progress: %s isn't valid JSON; keeping what's loaded" % path)
		return ERR_PARSE_ERROR
	from_dict(data)
	return OK


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"level": level,
		"ink": ink,
		"scrap": scrap,
		"unlocked_weapons": unlocked_weapons,
		"unlocked_relics": unlocked_relics,
		"keyholes": keyholes,
	}


func from_dict(d: Dictionary) -> void:
	level = int(d.get("level", 1))
	ink = int(d.get("ink", 0))
	scrap = int(d.get("scrap", 0))
	unlocked_weapons = _strings(d.get("unlocked_weapons", START_WEAPONS))
	unlocked_relics = _strings(d.get("unlocked_relics", []))
	keyholes = _strings(d.get("keyholes", []))
	changed.emit()


static func _strings(a: Variant) -> Array[String]:
	var out: Array[String] = []
	if a is Array:
		for v: Variant in a:
			out.append(str(v))
	return out
