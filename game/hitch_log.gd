class_name HitchLog
extends Node
## Debug: logs every frame that takes longer than THRESHOLD_MS, with what happened in it (nodes
## added and their types, effects played, sounds started, lighting redraws, how much video memory
## and how many objects it added, the physics time). For where the CPU time goes, use the
## editor's Profiler; Performance.TIME_PROCESS includes waiting, so it isn't logged here. A name marked * is that thing's
## first time in this area: first-time costs (a shader compiling, a pool filling) show up that way.
##
## The debug HUD (ui/debug_hud.gd) adds one; debug builds only. Lines go to the Output panel and to
## res://reports/hitches.log when run from the editor (user://hitches.log otherwise), a header per
## area. F1's readout shows the count and the last one.
##
## Elsewhere, mark what happened with HitchLog.note(&"fx", "hit-spark") (cheap; off in release).

## A frame longer than this (real time between frames) is a hitch.
const THRESHOLD_MS: float = 25.0
## Every this many seconds, a baseline line: average and worst frame, average physics
## time, and whether the game was paused in between.
const BASELINE_SECS: float = 5.0
## Frames after entering an area that aren't counted (the load itself).
const SKIP_FRAMES: int = 3
const FILE_EDITOR: String = "res://reports/hitches.log"
const FILE_GAME: String = "user://hitches.log"

static var on: bool = false
static var count: int = 0
static var last: String = ""
static var _notes: Dictionary = {}  ## category → Array[String] this frame
static var _seen: Dictionary = {}  ## "cat:name" → true, this area

var _last_usec: int = 0
var _skip: int = SKIP_FRAMES
var _nodes: int = 0
var _types: Dictionary = {}  ## class → count this frame
var _vram: float = 0.0
var _objects: float = 0.0
var _area: String = ""
var _was_paused: bool = false
var _base_t: float = 0.0
var _base_frames: int = 0
var _base_ms: float = 0.0
var _base_worst: float = 0.0
var _base_physics: float = 0.0


## Notes that `what` happened in category `cat` this frame (fx, sfx, air, …).
static func note(cat: StringName, what: String = "") -> void:
	if not on:
		return
	var key: String = "%s:%s" % [cat, what]
	var first: bool = not _seen.has(key)
	_seen[key] = true
	if not _notes.has(cat):
		_notes[cat] = []
	var list: Array = _notes[cat]
	var label: String = ("*" if first else "") + what
	if list.size() < 8 and not list.has(label):
		list.append(label)


## The line for one hitch (static so it can be tested).
static func line(ms: float, area: String, secs: float, physics_ms: float, nodes: int,
		types: Dictionary, notes: Dictionary, vram_mb: float, objects: int) -> String:
	var parts: PackedStringArray = ["[%s %.1fs] %.1f ms (physics %.1f)" % [area, secs, ms, physics_ms]]
	if nodes > 0:
		var top: Array = types.keys()
		top.sort_custom(func(a: String, b: String) -> bool: return types[a] > types[b])
		var named: PackedStringArray = []
		for t: String in top.slice(0, 3):
			named.append("%s %d" % [t, types[t]])
		parts.append("nodes +%d (%s)" % [nodes, ", ".join(named)])
	var cats: Array = notes.keys()
	cats.sort()
	for c: StringName in cats:
		parts.append("%s: %s" % [c, ", ".join(PackedStringArray(notes[c]))])
	if absf(vram_mb) >= 0.1:
		parts.append("vram %+.1f MB" % vram_mb)
	if objects != 0:
		parts.append("objects %+d" % objects)
	return " | ".join(parts)


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	on = true
	_seen.clear()
	_notes.clear()
	process_priority = -100000  # first each frame: measures the frame before
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	var a: Area = Area.current(self)
	_area = String(a.name) if a != null else "?"
	_write("--- %s  entered %s ---" % [Time.get_datetime_string_from_system(), _area])
	_reset()


func _exit_tree() -> void:
	on = false


func _on_node_added(n: Node) -> void:
	_nodes += 1
	var c: String = n.get_class()
	_types[c] = int(_types.get(c, 0)) + 1


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var ms: float = (now - _last_usec) / 1000.0
	var paused: bool = get_tree().paused
	if paused != _was_paused:
		_was_paused = paused
		_write("[%s %.1fs] %s" % [_area, now / 1000000.0, "paused" if paused else "unpaused"])
		if not paused:
			_skip = SKIP_FRAMES  # the frames you come back on aren't hitches
	var skipping: bool = _skip > 0 or paused
	if _skip > 0:
		_skip -= 1
	if skipping:
		pass
	elif ms > THRESHOLD_MS:
		var vram: float = (Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) - _vram) / 1048576.0
		var objects: int = int(Performance.get_monitor(Performance.OBJECT_COUNT) - _objects)
		var s: String = line(ms, _area, now / 1000000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, _nodes, _types, _notes, vram, objects)
		count += 1
		last = s
		print("HITCH ", s)
		_write(s)
	if not skipping:
		_baseline(ms)
	_reset()


## Adds a frame to the baseline and writes the line every BASELINE_SECS.
func _baseline(ms: float) -> void:
	if get_tree().paused:
		return
	_base_frames += 1
	_base_ms += ms
	_base_worst = maxf(_base_worst, ms)
	_base_physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	_base_t += ms / 1000.0
	if _base_t < BASELINE_SECS:
		return
	var n: float = float(_base_frames)
	_write("[%s %.1fs] baseline: frame %.1f ms avg, %.1f worst; physics %.1f avg; %d fps; nodes %d" % [
		_area, Time.get_ticks_usec() / 1000000.0, _base_ms / n, _base_worst, _base_physics / n,
		Engine.get_frames_per_second(), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
	_base_t = 0.0
	_base_frames = 0
	_base_ms = 0.0
	_base_worst = 0.0
	_base_physics = 0.0


func _reset() -> void:
	_last_usec = Time.get_ticks_usec()
	_nodes = 0
	_types.clear()
	_notes.clear()
	_vram = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	_objects = Performance.get_monitor(Performance.OBJECT_COUNT)


func _write(s: String) -> void:
	var path: String = FILE_EDITOR if OS.has_feature("editor") else FILE_GAME
	if path.begins_with("res://") and not DirAccess.dir_exists_absolute("res://reports"):
		DirAccess.make_dir_recursive_absolute("res://reports")
	var f: FileAccess = FileAccess.open(path, FileAccess.READ_WRITE) if FileAccess.file_exists(path) else FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(s)
	f.close()
