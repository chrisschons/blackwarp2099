extends Node
## What persists between runs (autoload `Progress`): level, ink, scrap, what's unlocked and the
## keyholes found; and where you are in the world (the room, the entrance you came in by, the
## rooms visited, flags, and enemies that stay dead), as the JS save did. Saved as JSON to `user://progress.json`; loaded on start, saved on quit.

signal changed
## A level was gained (ink reached the next level).
signal leveled(level: int)

const PATH: String = "user://progress.json"
const VERSION: int = 1
const START_WEAPONS: Array[String] = ["crystals", "shards"]
## A new game starts in the morning.
const START_HOUR: float = 9.0

var level: int = 1
var ink: int = 0
var scrap: int = 0
## Weapon and relic ids (their .tres file names).
var unlocked_weapons: Array[String] = []
var unlocked_relics: Array[String] = []
## The punch combos found while exploring (content/combos, their .tres file names).
var unlocked_combos: Array[String] = []
var keyholes: Array[String] = []
## The room you're in and the entrance you came in by (a new game: empty).
var room: String = ""
var at: String = ""
var visited: Array[String] = []
## Things that happened ("talked:<room>:<npc>", switches...): name → value.
var flags: Dictionary = {}
## Area id → the keys of enemies there that stay dead.
var cleared: Dictionary = {}
## The world clock's hour, 0–24 (WorldTime runs it).
var hour: float = START_HOUR
## Days gone by on the world clock (WorldTime counts them; the moons' phases read it).
var day: int = 0
## The world's weather (WorldWeather runs it): { id, t, dry }. Empty: a new game.
var weather: Dictionary = {}
## A dungeon run to come back to (DungeonRun.checkpoint): { number, kit, seed }. Empty: none.
var dungeon: Dictionary = {}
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
	unlocked_combos = []
	keyholes = []
	room = ""
	at = ""
	visited = []
	flags = {}
	cleared = {}
	hour = START_HOUR
	day = 0
	weather = {}
	dungeon = {}
	changed.emit()


func save_file() -> Error:
	# Keep the temporary file beside the checkpoint so publishing stays on the same filesystem.
	var temporary: String = "%s.%s.tmp" % [path, Crypto.new().generate_random_bytes(12).hex_encode()]
	var f: FileAccess = FileAccess.open(temporary, FileAccess.WRITE)
	if f == null:
		return _save_error(FileAccess.get_open_error())
	var data: String = JSON.stringify(to_dict(), "\t")
	var wrote: bool = f.store_string(data)
	f.close()
	# Closing also flushes buffered writes. Verify the complete file before publishing it.
	var result: Error = ERR_FILE_CANT_WRITE
	if wrote and FileAccess.get_file_as_string(temporary) == data:
		result = _publish_checkpoint(temporary)
	if result != OK:
		DirAccess.remove_absolute(temporary)
		return _save_error(result)
	return result


func _publish_checkpoint(temporary: String) -> Error:
	if OS.get_name() == "Windows" and FileAccess.file_exists(path) and _read_checkpoint(path) is Dictionary:
		# Godot's Windows rename removes the destination before moving the new file.
		# Keep the live save recoverable even if the process stops between the two moves.
		var error: Error = DirAccess.rename_absolute(path, path + ".bak")
		if error != OK:
			return error
	return DirAccess.rename_absolute(temporary, path)


func _save_error(error: Error) -> Error:
	push_error("Progress: can't save %s (%s)" % [path, error_string(error)])
	return error


## Loads the current checkpoint, or its backup if replacement was interrupted.
func load_file() -> Error:
	var found: bool = false
	for candidate: String in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		found = true
		var data: Variant = _read_checkpoint(candidate)
		if data is Dictionary:
			from_dict(data)
			return OK
	if found:
		push_error("Progress: no valid JSON checkpoint at %s; keeping what's loaded" % path)
		return ERR_PARSE_ERROR
	return ERR_FILE_NOT_FOUND


static func _read_checkpoint(file_path: String) -> Variant:
	var json: JSON = JSON.new()
	return json.data if json.parse(FileAccess.get_file_as_string(file_path)) == OK else null


func to_dict() -> Dictionary:
	return {
		"version": VERSION,
		"level": level,
		"ink": ink,
		"scrap": scrap,
		"unlocked_weapons": unlocked_weapons,
		"unlocked_relics": unlocked_relics,
		"unlocked_combos": unlocked_combos,
		"keyholes": keyholes,
		"room": room,
		"at": at,
		"visited": visited,
		"flags": flags,
		"cleared": cleared,
		"hour": hour,
		"day": day,
		"weather": weather,
		"dungeon": dungeon,
	}


func from_dict(d: Dictionary) -> void:
	level = int(d.get("level", 1))
	ink = int(d.get("ink", 0))
	scrap = int(d.get("scrap", 0))
	unlocked_weapons = _strings(d.get("unlocked_weapons", START_WEAPONS))
	unlocked_relics = _strings(d.get("unlocked_relics", []))
	unlocked_combos = _strings(d.get("unlocked_combos", []))
	keyholes = _strings(d.get("keyholes", []))
	room = str(d.get("room", ""))
	at = str(d.get("at", ""))
	visited = _strings(d.get("visited", []))
	hour = fposmod(float(d.get("hour", START_HOUR)), 24.0)
	day = maxi(0, int(d.get("day", 0)))
	var w: Variant = d.get("weather", {})
	weather = { "id": str(w.get("id", "")), "t": float(w.get("t", 0.0)), "dry": float(w.get("dry", -1.0)),
		"wet": float(w.get("wet", 0.0)) } \
		if w is Dictionary and not (w as Dictionary).is_empty() else {}
	dungeon = d.get("dungeon", {}) if d.get("dungeon") is Dictionary else {}
	flags = d.get("flags", {}) if d.get("flags") is Dictionary else {}
	cleared = {}
	var c: Variant = d.get("cleared", {})
	if c is Dictionary:
		for k: Variant in c:
			cleared[str(k)] = _strings(c[k])
	changed.emit()


static func _strings(a: Variant) -> Array[String]:
	var out: Array[String] = []
	if a is Array:
		for v: Variant in a:
			out.append(str(v))
	return out
