class_name WorldModel
extends RefCounted
## What the world editor edits (port of the JS editor's world map, editor/model.ts): the WorldDef
## (room order and map positions) and every room's entrances and exits. Areas are held as edit
## copies of their scenes; save() writes back the rooms that changed and the WorldDef (with its
## links rebuilt from the exits). Kept apart from the editor UI so tests can drive it.
## Undo: call checkpoint() before an edit; undo() / redo() put back the world and every room's
## pieces (exits, entrances) and settings as they were.

## Map units per room unit: a room's box on the map is its size × K (as in the JS editor).
const K: float = 0.1

var world: WorldDef
var world_path: String
var rooms_dir: String
var rooms: Dictionary = {}  ## id → Area (an edit copy of its scene)
var dirty: Dictionary = {}  ## id → true: the room changed since it was loaded or saved
var world_dirty: bool = false
var missing: Array[StringName] = []  ## rooms in the world whose scene is gone (dropped on load)
## How many edge exits load_all() fitted to their edge (EDGE_DEPTH deep, EDGE_MARGIN from the
## corners); the rooms are marked changed and Undo puts them back.
var fitted: int = 0


func _init(path: String = WorldDef.PATH, dir: String = WorldDef.AREAS_DIR) -> void:
	world_path = path
	rooms_dir = dir


func scene_path(id: StringName) -> String:
	return rooms_dir + String(id).replace("-", "_") + ".tscn"


## Load the world and every room in it (an empty world if there's no file yet).
func load_all() -> void:
	free_rooms()
	if ResourceLoader.exists(world_path):
		world = ResourceLoader.load(world_path, "", ResourceLoader.CACHE_MODE_REPLACE)
	else:
		world = WorldDef.new()
	dirty.clear()
	world_dirty = false
	missing.clear()
	renamed.clear()
	_fix_file_names()
	_find_renames()
	for id: StringName in world.order:
		var path: String = scene_path(id)
		if not FileAccess.file_exists(path):
			missing.append(id)
			continue
		var packed: PackedScene = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
		rooms[id] = packed.instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	_follow_renames()
	_sync_ids()
	_drop_missing()
	_mark_saved(rooms.keys().filter(func(id: StringName) -> bool: return not dirty.has(id)))
	if world_dirty:
		_saved_world = ""
	checkpoint("Fit edge exits")
	fitted = fit_all_edges()


## Area files named with hyphens (`biome-desert.tscn`) get the underscore name the game looks
## for (`biome_desert.tscn`); the editor is told to rescan. One already taken is left alone.
func _fix_file_names() -> void:
	var moved: bool = false
	for f: String in DirAccess.get_files_at(rooms_dir):
		if f.get_extension() != "tscn" or f.begins_with("_") or not f.contains("-"):
			continue
		var to: String = rooms_dir + f.replace("-", "_")
		if FileAccess.file_exists(to):
			push_warning("World editor: %s and %s both exist; rename one" % [f, to.get_file()])
			continue
		if DirAccess.rename_absolute(rooms_dir + f, to) == OK:
			moved = true
	if moved and Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan.call_deferred()


## Old id → new id: areas whose scene file was renamed since the world was saved (found on load).
var renamed: Dictionary = {}


## An area whose file is gone but whose scene is still in the folder under another name (a file
## renamed in the FileSystem dock keeps its root `id`): it takes the new file's id, keeping its
## place in the order, its map position and the start.
func _find_renames() -> void:
	var gone: Array[StringName] = []
	for id: StringName in world.order:
		if not FileAccess.file_exists(scene_path(id)):
			gone.append(id)
	if gone.is_empty():
		return
	var free_scenes: Dictionary = unlisted()
	for nid: StringName in free_scenes:
		var old: StringName = free_scenes[nid]
		if not gone.has(old) or renamed.has(old):
			continue
		renamed[old] = nid
		world.order[world.order.find(old)] = nid
		if world.positions.has(old):
			world.positions[nid] = world.positions[old]
			world.positions.erase(old)
		if world.start == old:
			world.start = nid
		world_dirty = true
	if not renamed.is_empty():
		push_warning("World editor: renamed %s (file renamed; Save to keep it)" % ", ".join(renamed.keys().map(func(o: StringName) -> String: return "%s → %s" % [o, renamed[o]])))


## Exits that led to a renamed area lead to its new id, and entrances named after it
## ("from-<old>", "from-<old>-2") take the new name.
func _follow_renames() -> void:
	if renamed.is_empty():
		return
	for id: StringName in rooms:
		for x: Exit in exits(id):
			if renamed.has(x.to):
				x.to = renamed[x.to]
				dirty[id] = true
	for old: StringName in renamed:
		rename_from_entrances(old, renamed[old])


## Entrances named after area `old` ("from-<old>", "from-<old>-2") are renamed after `new_id`;
## exits that lead to them follow.
func rename_from_entrances(old: StringName, new_id: StringName) -> void:
	var base: String = "from-" + String(old)
	for id: StringName in rooms:
		var es: Array[Entrance] = entrances(id)
		for i: int in es.size():
			var eid: String = String(es[i].id)
			var rest: String = eid.substr(base.length())
			if eid.begins_with(base) and (rest == "" or (rest.begins_with("-") and rest.substr(1).is_valid_int())):
				rename_entrance(id, i, StringName("from-" + String(new_id) + rest))


## An area's root `id` is its file's (the game finds areas by it): a mismatch is put right.
func _sync_ids() -> void:
	for id: StringName in rooms:
		if room(id).id != id:
			room(id).id = id
			dirty[id] = true


## The area id a scene file stands for (the_moon.tscn → the-moon), or &"" if its name can't be one.
static func id_of_file(file: String) -> StringName:
	var s: String = file.get_file().get_basename().replace("_", "-")
	return StringName(s) if valid_id(s) else &""


## Area scenes in the areas folder that aren't in the world: id (from the file name) → the root
## `id` saved in the scene. Files starting with _ (the template) are left out.
func unlisted() -> Dictionary:
	var out: Dictionary = {}
	for f: String in DirAccess.get_files_at(rooms_dir):
		if f.get_extension() != "tscn" or f.begins_with("_"):
			continue
		var id: StringName = id_of_file(f)
		if id == &"" or world.order.has(id) or rooms.has(id):
			continue
		var saved: Variant = _saved_area_id(rooms_dir + f)
		if saved != null:
			out[id] = saved
	return out


## The root `id` saved in an area scene (&"" if unset), or null if its root isn't an Area.
static func _saved_area_id(path: String) -> Variant:
	var packed: PackedScene = ResourceLoader.load(path, "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	if packed == null:
		return null
	var state: SceneState = packed.get_state()
	var is_area: bool = false
	var saved: StringName = &""
	for i: int in state.get_node_property_count(0):
		match state.get_node_property_name(0, i):
			&"script":
				var s: Script = state.get_node_property_value(0, i) as Script
				is_area = s != null and s.get_global_name() == &"Area"
			&"id":
				saved = state.get_node_property_value(0, i)
	return saved if is_area else null


## Put an area scene that isn't in the world yet (see unlisted()) on the map at `pos`.
func add_existing(id: StringName, pos: Vector2) -> Area:
	assert(not rooms.has(id), "a room %s already exists" % id)
	var packed: PackedScene = ResourceLoader.load(scene_path(id), "", ResourceLoader.CACHE_MODE_REPLACE)
	var r: Area = packed.instantiate(PackedScene.GEN_EDIT_STATE_MAIN) as Area
	rooms[id] = r
	world.order.append(id)
	world.positions[id] = pos.round()
	if r.id != id:
		r.id = id
		dirty[id] = true
	world_dirty = true
	return r


## Areas whose scene was deleted leave the world (order, map position, start) and every exit that
## led to them leads nowhere. The world and those rooms are marked changed; Save writes it.
func _drop_missing() -> void:
	if missing.is_empty():
		return
	push_warning("World editor: no scene for %s; dropped from the world (Save to keep it)" % ", ".join(missing))
	for id: StringName in missing:
		world.order.erase(id)
		world.positions.erase(id)
	if missing.has(world.start):
		world.start = world.order[0] if not world.order.is_empty() else &""
	for id: StringName in rooms:
		for x: Exit in exits(id):
			if missing.has(x.to):
				x.to = &""
				x.at = &""
				dirty[id] = true
	world_dirty = true


## True when a loaded room's scene was deleted on disk since load_all() (rooms made with
## new_room() and not saved yet don't count).
func scenes_changed() -> bool:
	for id: StringName in rooms:
		if not dirty.has(id) and not FileAccess.file_exists(scene_path(id)):
			return true
	return false


func free_rooms() -> void:
	_clear_history()
	var live: Array = rooms.values()
	for a: Area in _kept:
		if is_instance_valid(a) and not live.has(a):
			a.free()
	_kept.clear()
	for id: StringName in rooms:
		(rooms[id] as Node).free()
	rooms.clear()


func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in world.order:
		if rooms.has(id):
			out.append(id)
	return out


func room(id: StringName) -> Area:
	return rooms.get(id)


func entrances(id: StringName) -> Array[Entrance]:
	var out: Array[Entrance] = []
	for n: Node in room(id).find_children("*", "Entrance", true, false):
		out.append(n as Entrance)
	return out


func exits(id: StringName) -> Array[Exit]:
	var out: Array[Exit] = []
	for n: Node in room(id).find_children("*", "Exit", true, false):
		out.append(n as Exit)
	return out


## Where a room sits on the map (its top-left), and its box there.
func map_rect(id: StringName) -> Rect2:
	var pos: Vector2 = world.positions.get(id, Vector2.ZERO)
	return Rect2(pos, room(id).size * K)


func move(id: StringName, pos: Vector2) -> void:
	world.positions[id] = pos.round()
	world_dirty = true


# ---------------- connections ----------------

## Point an exit at a room's entrance.
func link(id: StringName, exit_i: int, to: StringName, entrance_i: int) -> void:
	var x: Exit = exits(id)[exit_i]
	x.to = to
	x.at = entrances(to)[entrance_i].id
	dirty[id] = true


## An exit that leads nowhere (yet).
func unlink(id: StringName, exit_i: int) -> void:
	var x: Exit = exits(id)[exit_i]
	x.to = &""
	x.at = &""
	dirty[id] = true


## The entrance an exit leads to, as [room id, entrance index], or [] if it leads nowhere known.
func target(id: StringName, exit_i: int) -> Array:
	var x: Exit = exits(id)[exit_i]
	if not rooms.has(x.to):
		return []
	var es: Array[Entrance] = entrances(x.to)
	for j: int in es.size():
		if es[j].id == x.at:
			return [x.to, j]
	return [x.to, default_entrance(x.to)] if x.at == &"" and not es.is_empty() else []


## A two-way passage between rooms a and b: in each, an exit on the side facing the other on the
## map (an edge exit, or a door if they overlap), and an entrance just inside it; each exit leads
## to the other's new entrance (model.ts makePassage).
func add_passage(a: StringName, b: StringName) -> void:
	var ra: Rect2 = map_rect(a)
	var rb: Rect2 = map_rect(b)
	var pa: Vector2 = (facing_point(ra, rb.get_center()) - ra.position) / K
	var pb: Vector2 = (facing_point(rb, ra.get_center()) - rb.position) / K
	var ea: Dictionary = place_end(room(a).size, pa)
	var eb: Dictionary = place_end(room(b).size, pb)
	var in_b: Entrance = _add_entrance(b, unique_entrance_id(b, "from-" + String(a)), eb.entrance, eb.face)
	var in_a: Entrance = _add_entrance(a, unique_entrance_id(a, "from-" + String(b)), ea.entrance, ea.face)
	_add_exit(a, ea.exit, ea.door, b, in_b.id)
	_add_exit(b, eb.exit, eb.door, a, in_a.id)


## A door in the middle of the room, leading nowhere yet.
func add_exit(id: StringName) -> Exit:
	var s: Vector2 = room(id).size
	return _add_exit(id, Rect2((s / 2.0 - Vector2(40, 70)).round(), Vector2(80, 140)), true, &"", &"")


## An entrance in the middle of the room.
func add_entrance(id: StringName) -> Entrance:
	return _add_entrance(id, unique_entrance_id(id, "entrance"), (room(id).size / 2.0).round(), 1)


func remove_exit(id: StringName, i: int) -> void:
	exits(id)[i].free()
	dirty[id] = true


## Removes an entrance; exits elsewhere that led to it now lead to that room's default entrance
## (if it was the default, the first one becomes it).
func remove_entrance(id: StringName, i: int) -> void:
	var e: Entrance = entrances(id)[i]
	var gone: StringName = e.id
	e.free()
	if room(id).default_entrance == gone:
		room(id).default_entrance = &""
	dirty[id] = true
	for other: StringName in rooms:
		for x: Exit in exits(other):
			if x.to == id and x.at == gone:
				x.at = &""
				dirty[other] = true


func unique_entrance_id(id: StringName, base: String) -> StringName:
	var taken: Array[StringName] = []
	for e: Entrance in entrances(id):
		taken.append(e.id)
	var out: String = base
	var n: int = 2
	while taken.has(StringName(out)):
		out = "%s-%d" % [base, n]
		n += 1
	return StringName(out)


func _add_entrance(id: StringName, eid: StringName, pos: Vector2, face: int) -> Entrance:
	var e: Entrance = AreaTools.add_entrance(room(id), eid, pos, face)
	e.owner = room(id)
	dirty[id] = true
	return e


func _add_exit(id: StringName, box: Rect2, door: bool, to: StringName, at: StringName) -> Exit:
	var x: Exit = AreaTools.add_exit(room(id), box, to, at, door)
	x.owner = room(id)
	dirty[id] = true
	return x


# ---------------- editing a room (the side panel) ----------------

## The room's colour (its backdrop's background colour): its box on the map.
func color_of(id: StringName) -> Color:
	var bd: Node = room(id).get_node_or_null(Backdrop.NAME)
	return bd.get(&"color") if bd != null else Color("#1a1726")


func set_color(id: StringName, c: Color) -> void:
	var bd: Node = room(id).get_node_or_null(Backdrop.NAME)
	if bd != null:
		bd.set(&"color", c)
		dirty[id] = true


## Its name in pickers (`title`), size and view. Resizing doesn't move anything inside it.
func set_room(id: StringName, title: String, size: Vector2, view: float) -> void:
	var r: Area = room(id)
	r.title = title
	_set_size(id, size.round().max(Vector2(200, 200)))
	r.view = view
	dirty[id] = true


## The step the map's resize handles snap a room's size to (room units).
const SIZE_SNAP: float = 100.0


## A room's size snapped to SIZE_SNAP (never under 200 × 200).
static func snap_size(size: Vector2) -> Vector2:
	return (size / SIZE_SNAP).round() * SIZE_SNAP


## Resize from the map's handles: the bounds (`size`) change and edge exits stay fitted to their
## edges (the arrival behind a right / bottom one moves with that edge); nothing else moves.
func resize(id: StringName, size: Vector2) -> void:
	var s: Vector2 = snap_size(size).max(Vector2(200, 200))
	if room(id).size == s:
		return
	_set_size(id, s)
	dirty[id] = true


## A new size; each edge exit is refitted to its side, and the arrival behind one on the right or
## bottom edge moves with that edge.
func _set_size(id: StringName, s: Vector2) -> void:
	var old: Vector2 = room(id).size
	if old == s:
		return
	var xs: Array[Exit] = exits(id)
	var sides: Array[String] = []
	var arrivals: Array[Entrance] = []
	for i: int in xs.size():
		sides.append(edge_side(id, i))
		arrivals.append(arrival_for(id, i) if not xs[i].door else null)
	room(id).size = s
	for i: int in xs.size():
		if xs[i].door:
			continue
		var band: Rect2 = fit_edge(s, sides[i])
		xs[i].position = band.position
		xs[i].size = band.size
		var e: Entrance = arrivals[i]
		if e == null:
			continue
		if sides[i] == "right":
			e.position.x += s.x - old.x
		elif sides[i] == "bottom":
			e.position.y += s.y - old.y
		e.position = e.position.clamp(Vector2.ZERO, s).round()


## What the room allows (Area.Category): Normal, or Peaceful (no shooting or specials, no spawns).
func category_of(id: StringName) -> Area.Category:
	return room(id).category


func set_category(id: StringName, c: Area.Category) -> void:
	if room(id).category == c:
		return
	room(id).category = c
	dirty[id] = true


## Rename an entrance; exits anywhere that led to it follow.
func rename_entrance(id: StringName, i: int, new_id: StringName) -> void:
	var e: Entrance = entrances(id)[i]
	if new_id == e.id or new_id == &"":
		return
	new_id = unique_entrance_id(id, String(new_id))
	for other: StringName in rooms:
		for x: Exit in exits(other):
			if x.to == id and x.at == e.id:
				x.at = new_id
				dirty[other] = true
	if room(id).default_entrance == e.id:
		room(id).default_entrance = new_id
	e.id = new_id
	e.name = "Entrance_" + String(new_id).replace("-", "_").validate_node_name()
	dirty[id] = true


func set_face(id: StringName, i: int, face: int) -> void:
	entrances(id)[i].face = 1 if face >= 0 else -1
	dirty[id] = true


## Where an exit leads: a room and one of its entrances (empty room: nowhere).
func set_target(id: StringName, i: int, to: StringName, at: StringName) -> void:
	var x: Exit = exits(id)[i]
	x.to = to
	x.at = at
	dirty[id] = true


## A door (80 × 140, drawn, prompt above it) or an edge exit (a band along the nearest edge),
## keeping it where it is.
func set_door(id: StringName, i: int, door: bool) -> void:
	var x: Exit = exits(id)[i]
	if x.door == door:
		return
	var c: Vector2 = x.position + x.size / 2.0
	var placed: Dictionary
	if door:
		var s: Vector2 = room(id).size
		placed = { "exit": Rect2((c - Vector2(40, 70)).clamp(Vector2.ZERO, s - Vector2(80, 140)).round(), Vector2(80, 140)) }
	else:  # fitted to the nearest edge
		placed = { "exit": fit_edge(room(id).size, nearest_side(room(id).size, c)) }
	x.position = placed.exit.position
	x.size = placed.exit.size
	x.door = door
	dirty[id] = true


## Move an exit (its top-left, room units). A door goes anywhere, even out of its room (the map
## shows it red: see out_of_bounds()); an edge exit fills whichever edge is nearest its new middle
## (move_edge). Where the passage back arrives (the entrance in this room another room's exit
## leads to, nearest this one) comes along, so you still arrive in front of it. Returns how far
## it moved.
func move_exit(id: StringName, i: int, pos: Vector2) -> Vector2:
	var x: Exit = exits(id)[i]
	if not x.door:
		var was: Vector2 = x.position
		move_edge(id, i, pos + x.size / 2.0)
		return x.position - was
	var s: Vector2 = room(id).size
	var p: Vector2 = pos.round()
	var d: Vector2 = p - x.position
	if d == Vector2.ZERO:
		return d
	var arrive: Entrance = arrival_for(id, i)
	x.position = p
	if arrive != null:
		arrive.position = (arrive.position + d).clamp(Vector2.ZERO, s).round()
	dirty[id] = true
	return d


## An edge exit moved to the edge nearest p (room units), filling it. If it changes edge, its
## arrival (if it has one) goes just past the new band, near p.
func move_edge(id: StringName, i: int, p: Vector2) -> void:
	var x: Exit = exits(id)[i]
	var s: Vector2 = room(id).size
	var was: String = edge_side(id, i)
	var side: String = nearest_side(s, p.clamp(Vector2.ZERO, s))
	var band: Rect2 = fit_edge(s, side)
	if x.position == band.position and x.size == band.size:
		return
	var arrive: Entrance = arrival_for(id, i)
	x.position = band.position
	x.size = band.size
	if arrive != null and side != was:
		var a: Dictionary = edge_arrival(s, side, p)
		arrive.position = a.entrance
		arrive.face = a.face
	dirty[id] = true


## A door whose middle is outside its room's bounds (dragged out): it can't be reached in game.
func out_of_bounds(id: StringName, i: int) -> bool:
	var x: Exit = exits(id)[i]
	return not Rect2(Vector2.ZERO, room(id).size).has_point(x.position + x.size / 2.0)


## The entrance in this room where the passage back through exit i arrives (null if one-way).
func arrival_for(id: StringName, i: int) -> Entrance:
	var x: Exit = exits(id)[i]
	if not rooms.has(x.to):
		return null
	var c: Vector2 = x.position + x.size / 2.0
	var best: Entrance = null
	var best_d: float = INF
	for back: Exit in exits(x.to):
		if back.to != id:
			continue
		for e: Entrance in entrances(id):
			if e.id == back.at and e.position.distance_to(c) < best_d:
				best_d = e.position.distance_to(c)
				best = e
	return best


## Move an entrance (room units), kept inside the room.
func move_entrance(id: StringName, i: int, pos: Vector2) -> void:
	var e: Entrance = entrances(id)[i]
	e.position = pos.clamp(Vector2.ZERO, room(id).size).round()
	dirty[id] = true


## Where an exit sits on the map (its middle), and where an entrance does.
func exit_map_point(id: StringName, i: int) -> Vector2:
	var x: Exit = exits(id)[i]
	return map_rect(id).position + (x.position + x.size / 2.0) * K


func entrance_map_point(id: StringName, at: StringName) -> Vector2:
	var es: Array[Entrance] = entrances(id)
	for e: Entrance in es:
		if e.id == at:
			return map_rect(id).position + e.position * K
	return map_rect(id).position + (es[default_entrance(id)].position * K if not es.is_empty() else map_rect(id).size / 2.0)


## The entrance you arrive at when nothing names one (Area.default_entrance, else the first): its
## index, or -1 if the room has none.
func default_entrance(id: StringName) -> int:
	var es: Array[Entrance] = entrances(id)
	for i: int in es.size():
		if es[i].id == room(id).default_entrance:
			return i
	return 0 if not es.is_empty() else -1


func set_default_entrance(id: StringName, i: int) -> void:
	var eid: StringName = entrances(id)[i].id
	if room(id).default_entrance == eid:
		return
	room(id).default_entrance = eid
	dirty[id] = true


# ---------------- connections drawn on the map (the Door and Edge tools) ----------------

## A two-way door passage: a door (80 × 140) centred on pa in room a and one on pb in room b (room
## units), each with an arrival in front of it; each door leads to the other's arrival.
func connect_doors(a: StringName, pa: Vector2, b: StringName, pb: Vector2) -> Exit:
	var da: Rect2 = Rect2((pa - Vector2(40, 70)).round(), Vector2(80, 140))
	var db: Rect2 = Rect2((pb - Vector2(40, 70)).round(), Vector2(80, 140))
	var in_b: Entrance = _add_entrance(b, unique_entrance_id(b, "from-" + String(a)), db.position + Vector2(40, 100), 1)
	var in_a: Entrance = _add_entrance(a, unique_entrance_id(a, "from-" + String(b)), da.position + Vector2(40, 100), 1)
	var x: Exit = _add_exit(a, da, true, b, in_b.id)
	_add_exit(b, db, true, a, in_a.id)
	return x


## A two-way edge passage: an edge exit filling the edge of room a nearest pa and one filling the
## edge of room b nearest pb (room units), each with an arrival just past its band near the
## point. An edge that already had an edge exit has its old connection removed first (one
## connection per edge). Returns { exit: the new exit in a, replaced: how many old connections
## that removed }.
func connect_edges(a: StringName, pa: Vector2, b: StringName, pb: Vector2) -> Dictionary:
	var side_a: String = nearest_side(room(a).size, pa)
	var side_b: String = nearest_side(room(b).size, pb)
	var replaced: int = 0
	for end: Array in [[a, side_a], [b, side_b]]:
		var old: int = edge_exit_on(end[0], end[1])
		if old >= 0:
			remove_connection(end[0], old)
			replaced += 1
	var ea: Dictionary = edge_arrival(room(a).size, side_a, pa)
	var eb: Dictionary = edge_arrival(room(b).size, side_b, pb)
	var in_b: Entrance = _add_entrance(b, unique_entrance_id(b, "from-" + String(a)), eb.entrance, eb.face)
	var in_a: Entrance = _add_entrance(a, unique_entrance_id(a, "from-" + String(b)), ea.entrance, ea.face)
	var x: Exit = _add_exit(a, fit_edge(room(a).size, side_a), false, b, in_b.id)
	_add_exit(b, fit_edge(room(b).size, side_b), false, a, in_a.id)
	return { "exit": x, "replaced": replaced }


## The edge exit on a side of a room (its index), or -1.
func edge_exit_on(id: StringName, side: String) -> int:
	var xs: Array[Exit] = exits(id)
	for i: int in xs.size():
		if not xs[i].door and edge_side(id, i) == side:
			return i
	return -1


## The exit in the room exit i leads to that comes back to this room (-1 if none: a one-way
## exit). With several, the best pair: it sits nearest where exit i arrives, and it arrives
## nearest exit i.
func way_back(id: StringName, i: int) -> int:
	var x: Exit = exits(id)[i]
	if not rooms.has(x.to):
		return -1
	var arrive: Vector2 = entrance_map_point(x.to, x.at)
	var here: Vector2 = exit_map_point(id, i)
	var best: int = -1
	var best_d: float = INF
	var xs: Array[Exit] = exits(x.to)
	for j: int in xs.size():
		if xs[j].to != id or (x.to == id and j == i):
			continue
		var d: float = exit_map_point(x.to, j).distance_to(arrive) + entrance_map_point(id, xs[j].at).distance_to(here)
		if d < best_d:
			best_d = d
			best = j
	return best


## Remove a connection: exit i, the way back (if there is one) and the arrivals they led to that
## nothing else leads to any more (only ones the editor made: ids starting "from-").
func remove_connection(id: StringName, i: int) -> void:
	var x: Exit = exits(id)[i]
	var back: int = way_back(id, i)
	var back_x: Exit = exits(x.to)[back] if back >= 0 else null
	var arrivals: Array = [[x.to, x.at]]
	if back_x != null:
		arrivals.append([id, back_x.at])
	x.free()
	dirty[id] = true
	if back_x != null:
		var to: StringName = arrivals[0][0]
		back_x.free()
		dirty[to] = true
	for a: Array in arrivals:
		_drop_unused_arrival(a[0], a[1])


func _drop_unused_arrival(id: StringName, eid: StringName) -> void:
	if not rooms.has(id) or not String(eid).begins_with("from-"):
		return
	for other: StringName in rooms:
		for x: Exit in exits(other):
			if x.to == id and x.at == eid:
				return
	for e: Entrance in entrances(id):
		if e.id == eid:
			e.free()
			dirty[id] = true
			return


# ---------------- rooms ----------------

## A new room from the template (AreaTools.TEMPLATE), placed on the map at `pos`. Saved with save().
func new_room(id: StringName, pos: Vector2, title: String = "") -> Area:
	assert(not rooms.has(id), "a room %s already exists" % id)
	var r: Area = AreaTools.from_template(id, title)
	rooms[id] = r
	world.order.append(id)
	world.positions[id] = pos.round()
	dirty[id] = true
	world_dirty = true
	return r


## The first free id "untitled-area-N" (not on the map and no scene file by that name).
func untitled_id() -> StringName:
	var n: int = 1
	while rooms.has(StringName("untitled-area-%d" % n)) or FileAccess.file_exists(scene_path(StringName("untitled-area-%d" % n))):
		n += 1
	return StringName("untitled-area-%d" % n)


static func valid_id(id: String) -> bool:
	return id != "" and id == id.to_lower() and id.is_valid_filename() and not id.contains(" ") \
		and id.replace("-", "_").is_valid_identifier()


# ---------------- saving ----------------

## Writes every changed room (except the ones `skip` names: open in the editor) and the world.
## Returns the ids it couldn't save.
func save(skip: Array[String] = []) -> Array[StringName]:
	var not_saved: Array[StringName] = []
	for id: StringName in dirty.keys():
		var path: String = scene_path(id)
		if skip.has(path):
			not_saved.append(id)
			continue
		var err: Error = AreaTools.save(room(id), path, false)
		if err != OK:
			push_error("World editor: couldn't save %s (%s)" % [path, error_string(err)])
			not_saved.append(id)
			continue
		dirty.erase(id)
		_mark_saved([id])
	world.links = links()
	DirAccess.make_dir_recursive_absolute(world_path.get_base_dir())
	world.take_over_path(world_path)
	ResourceSaver.save(world, world_path)
	world_dirty = false
	_saved_world = _world_sig()
	return not_saved


## Every exit, as the WorldDef keeps them: { room, to, at }.
func links() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in ids():
		for x: Exit in exits(id):
			if x.to != &"":
				out.append({ "room": id, "to": x.to, "at": x.at })
	return out


# ---------------- placing passage ends (model.ts placeEnd) ----------------

## The point on box `r`'s edge facing point `p` (on the map).
static func facing_point(r: Rect2, p: Vector2) -> Vector2:
	var c: Vector2 = r.get_center()
	if r.has_point(p):
		return p.clamp(r.position, r.end)
	var d: Vector2 = p - c
	var sx: float = absf(d.x) / maxf(r.size.x / 2.0, 0.001)
	var sy: float = absf(d.y) / maxf(r.size.y / 2.0, 0.001)
	var k: float = 1.0 / maxf(sx, sy)
	return c + d * k


## An exit's box and its arrival point for a passage end dropped at p (room units): near an edge,
## an edge exit filling it (fit_edge) with the arrival just past it, facing in;
## elsewhere, a door (80 × 140) with the arrival in front of it.
## Returns { exit: Rect2, door: bool, entrance: Vector2, face: int }.
static func place_end(size: Vector2, p: Vector2) -> Dictionary:
	var w: float = size.x
	var h: float = size.y
	var snap: float = maxf(80.0, minf(w, h) * 0.12)
	var d: Dictionary = { "left": p.x, "right": w - p.x, "top": p.y, "bottom": h - p.y }
	var side: String = "left"
	for k: String in d:
		if d[k] < d[side]:
			side = k
	if d[side] < snap:
		var a: Dictionary = edge_arrival(size, side, p)
		return { "exit": fit_edge(size, side), "door": false, "entrance": a.entrance, "face": a.face }
	var dx: float = roundf(clampf(p.x - 40.0, 0.0, w - 80.0))
	var dy: float = roundf(clampf(p.y - 70.0, 0.0, h - 140.0))
	return { "exit": Rect2(dx, dy, 80.0, 140.0), "door": true, "entrance": Vector2(dx + 40.0, dy + 100.0), "face": 1 }


# ---------------- edge exits ----------------

## How deep an edge exit reaches into its room, and how far its ends stay from the corners (room
## units; both shrink to a quarter of the room in small rooms).
const EDGE_DEPTH: float = 200.0
const EDGE_MARGIN: float = 200.0
## How far past an edge exit's band you arrive by default.
const EDGE_ARRIVE: float = 100.0


## The side of a room ("left", "right", "top", "bottom") nearest a point in it.
static func nearest_side(size: Vector2, p: Vector2) -> String:
	var d: Dictionary = { "left": p.x, "right": size.x - p.x, "top": p.y, "bottom": size.y - p.y }
	var side: String = "left"
	for k: String in d:
		if d[k] < d[side]:
			side = k
	return side


## An edge exit's box on a side: the whole side but EDGE_MARGIN at each end, EDGE_DEPTH deep.
static func fit_edge(size: Vector2, side: String) -> Rect2:
	var vertical: bool = side == "left" or side == "right"
	var along: float = size.y if vertical else size.x
	var across: float = size.x if vertical else size.y
	var m: float = minf(EDGE_MARGIN, roundf(along * 0.25))
	var d: float = minf(EDGE_DEPTH, roundf(across * 0.25))
	match side:
		"left":
			return Rect2(0, m, d, along - 2.0 * m)
		"right":
			return Rect2(size.x - d, m, d, along - 2.0 * m)
		"top":
			return Rect2(m, 0, along - 2.0 * m, d)
	return Rect2(m, size.y - d, along - 2.0 * m, d)


## Where you arrive through an edge on `side`, near p: EDGE_ARRIVE past its band, level with p
## (kept within the band's length), facing into the room. { entrance: Vector2, face: int }
static func edge_arrival(size: Vector2, side: String, p: Vector2) -> Dictionary:
	var b: Rect2 = fit_edge(size, side)
	var at: Vector2
	match side:
		"left":
			at = Vector2(b.end.x + EDGE_ARRIVE, clampf(p.y, b.position.y, b.end.y))
		"right":
			at = Vector2(b.position.x - EDGE_ARRIVE, clampf(p.y, b.position.y, b.end.y))
		"top":
			at = Vector2(clampf(p.x, b.position.x, b.end.x), b.end.y + EDGE_ARRIVE)
		_:
			at = Vector2(clampf(p.x, b.position.x, b.end.x), b.position.y - EDGE_ARRIVE)
	return { "entrance": at.clamp(Vector2.ZERO, size).round(), "face": -1 if side == "right" else 1 }


## Which side an exit sits on (the one nearest its middle).
func edge_side(id: StringName, i: int) -> String:
	var x: Exit = exits(id)[i]
	return nearest_side(room(id).size, x.position + x.size / 2.0)


## Fit every edge exit in a room to its edge; an arrival left inside the new band moves just past
## it. Returns how many changed.
func fit_edges(id: StringName) -> int:
	var n: int = 0
	var s: Vector2 = room(id).size
	var xs: Array[Exit] = exits(id)
	for i: int in xs.size():
		var x: Exit = xs[i]
		if x.door:
			continue
		var side: String = edge_side(id, i)
		var band: Rect2 = fit_edge(s, side)
		if x.position == band.position and x.size == band.size:
			continue
		var e: Entrance = arrival_for(id, i)
		x.position = band.position
		x.size = band.size
		if e != null and band.has_point(e.position):
			e.position = edge_arrival(s, side, e.position).entrance
		dirty[id] = true
		n += 1
	return n


func fit_all_edges() -> int:
	var n: int = 0
	for id: StringName in rooms:
		n += fit_edges(id)
	return n


# ---------------- undo ----------------

const UNDO_MAX: int = 100

## States to go back to (oldest first), and to go forward to after an undo. Each: { label, sig,
## world: [order, positions, start], rooms: id → Area, state: id → { size, title, view, category,
## color, pieces: [{ parent, index, node (a copy) }] } }.
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _merge: String = ""
## Rooms an undo took off the map (made after that point): kept for redo, freed with the rest.
var _kept: Array[Area] = []


## Call before an edit: Undo comes back to how things are now. Edits in a row with the same
## `merge` key (dragging a colour, typing a size) are one step.
func checkpoint(label: String, merge: String = "") -> void:
	if merge != "" and merge == _merge and not _undo.is_empty():
		return
	_merge = merge
	var s: Dictionary = _snapshot(label)
	if not _undo.is_empty() and _undo[-1].sig == s.sig:  # the step before changed nothing
		_free_state(_undo.pop_back())
	_undo.append(s)
	while _undo.size() > UNDO_MAX:
		_free_state(_undo.pop_front())
	for r: Dictionary in _redo:
		_free_state(r)
	_redo.clear()


## The next edit starts a new step even if its merge key is the same.
func end_merge() -> void:
	_merge = ""


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


## Back one step (steps that changed nothing are skipped). Returns its label, or "" if there was
## nothing to undo.
func undo() -> String:
	var now: String = _sig()
	while not _undo.is_empty() and _undo[-1].sig == now:
		_free_state(_undo.pop_back())
	if _undo.is_empty():
		return ""
	var s: Dictionary = _undo.pop_back()
	_redo.append(_snapshot(s.label))
	_restore(s)
	_free_state(s)
	return s.label


func redo() -> String:
	if _redo.is_empty():
		return ""
	var s: Dictionary = _redo.pop_back()
	_undo.append(_snapshot(s.label))
	_restore(s)
	_free_state(s)
	return s.label


func _clear_history() -> void:
	_saved.clear()
	_saved_world = ""
	for s: Dictionary in _undo + _redo:
		_free_state(s)
	_undo.clear()
	_redo.clear()
	_merge = ""


func _pieces(r: Area) -> Array[Node]:
	var out: Array[Node] = []
	for n: Node in r.find_children("*", "", true, false):
		if n is Exit or n is Entrance:
			out.append(n)
	return out


func _snapshot(label: String) -> Dictionary:
	var st: Dictionary = {}
	for id: StringName in rooms:
		var r: Area = room(id)
		var pieces: Array[Dictionary] = []
		for n: Node in _pieces(r):
			pieces.append({ "parent": r.get_path_to(n.get_parent()), "index": n.get_index(), "node": n.duplicate() })
		st[id] = { "size": r.size, "title": r.title, "view": r.view, "category": r.category,
			"color": color_of(id), "default_entrance": r.default_entrance, "pieces": pieces }
	return { "label": label, "sig": _sig(), "rooms": rooms.duplicate(), "state": st,
		"world": [world.order.duplicate(), world.positions.duplicate(), world.start] }


## Put a snapshot back. Rooms whose contents differ from before, and the world if it does, are
## marked changed (Save writes them).
func _restore(s: Dictionary) -> void:
	var before: Dictionary = {}
	for id: StringName in rooms:
		before[id] = _room_sig(id)
	var world_before: String = _world_sig()
	world.order = s.world[0].duplicate()
	world.positions = s.world[1].duplicate()
	world.start = s.world[2]
	for id: StringName in rooms:
		if not s.rooms.has(id) and not _kept.has(rooms[id]):
			_kept.append(rooms[id])
	rooms = s.rooms.duplicate()
	for id: StringName in rooms:
		var r: Area = rooms[id]
		var st: Dictionary = s.state[id]
		r.size = st.size
		r.title = st.title
		r.view = st.view
		r.category = st.category
		r.default_entrance = st.default_entrance
		var bd: Node = r.get_node_or_null(Backdrop.NAME)
		if bd != null:
			bd.set(&"color", st.color)
		for n: Node in _pieces(r):
			n.get_parent().remove_child(n)
			n.free()
		for p: Dictionary in st.pieces:  # in tree order, so each lands back at its index
			var parent: Node = r.get_node(p.parent)
			var c: Node = (p.node as Node).duplicate()
			parent.add_child(c)
			parent.move_child(c, mini(p.index, parent.get_child_count() - 1))
			c.name = (p.node as Node).name
			_own(c, r)
		var now: String = _room_sig(id)
		if _saved.get(id, "") == now:  # back to just as it is on disk
			dirty.erase(id)
		elif before.get(id, "") != now:
			dirty[id] = true
	for id: StringName in dirty.keys():
		if not rooms.has(id):
			dirty.erase(id)
	var w: String = _world_sig()
	if w == _saved_world:
		world_dirty = false
	elif w != world_before:
		world_dirty = true
	_merge = ""


## What's on disk (as _room_sig / _world_sig), so an undo back to it isn't "changed".
var _saved: Dictionary = {}
var _saved_world: String = ""


func _mark_saved(ids: Array) -> void:
	for id: StringName in ids:
		_saved[id] = _room_sig(id)
	_saved_world = _world_sig()


static func _own(n: Node, owner_node: Node) -> void:
	n.owner = owner_node
	for c: Node in n.get_children():
		_own(c, owner_node)


func _free_state(s: Dictionary) -> void:
	for id: StringName in s.state:
		for p: Dictionary in s.state[id].pieces:
			if is_instance_valid(p.node):
				(p.node as Node).free()


## Everything undo puts back, as text (to tell whether a step changed anything).
func _sig() -> String:
	var parts: PackedStringArray = [_world_sig()]
	var keys: Array = rooms.keys()
	keys.sort()
	for id: StringName in keys:
		parts.append(String(id) + "=" + _room_sig(id))
	return "\n".join(parts)


func _world_sig() -> String:
	return var_to_str([world.order, world.positions, world.start])


func _room_sig(id: StringName) -> String:
	var r: Area = room(id)
	var parts: Array = [r.size, r.title, r.view, r.category, color_of(id), r.default_entrance]
	for n: Node in _pieces(r):
		var where: Array = [r.get_path_to(n), n.get_index(), (n as Node2D).position]
		if n is Exit:
			var x: Exit = n
			parts.append(where + [x.size, x.to, x.at, x.door, x.label])
		else:
			var e: Entrance = n
			parts.append(where + [e.id, e.face])
	return var_to_str(parts)
