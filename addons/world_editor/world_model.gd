class_name WorldModel
extends RefCounted
## What the world editor edits (port of the JS editor's world map, editor/model.ts): the WorldDef
## (room order and map positions) and every room's entrances and exits. Areas are held as edit
## copies of their scenes; save() writes back the rooms that changed and the WorldDef (with its
## links rebuilt from the exits). Kept apart from the editor UI so tests can drive it.

## Map units per room unit: a room's box on the map is its size × K (as in the JS editor).
const K: float = 0.1

var world: WorldDef
var world_path: String
var rooms_dir: String
var rooms: Dictionary = {}  ## id → Area (an edit copy of its scene)
var dirty: Dictionary = {}  ## id → true: the room changed since it was loaded or saved
var world_dirty: bool = false
var missing: Array[StringName] = []  ## rooms in the world whose scene is gone (dropped on load)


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
	for id: StringName in world.order:
		var path: String = scene_path(id)
		if not FileAccess.file_exists(path):
			missing.append(id)
			continue
		var packed: PackedScene = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
		rooms[id] = packed.instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
	_drop_missing()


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
	return [x.to, 0] if x.at == &"" and not es.is_empty() else []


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


## Removes an entrance; exits elsewhere that led to it now lead to that room's first entrance.
func remove_entrance(id: StringName, i: int) -> void:
	var e: Entrance = entrances(id)[i]
	var gone: StringName = e.id
	e.free()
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
	var bd: Node = room(id).get_node_or_null("Backdrop")
	return bd.get(&"color") if bd != null else Color("#1a1726")


func set_color(id: StringName, c: Color) -> void:
	var bd: Node = room(id).get_node_or_null("Backdrop")
	if bd != null:
		bd.set(&"color", c)
		dirty[id] = true


## Its name in pickers (`title`), size and view. Resizing doesn't move anything inside it.
func set_room(id: StringName, title: String, size: Vector2, view: float) -> void:
	var r: Area = room(id)
	r.title = title
	r.size = size.round().max(Vector2(200, 200))
	r.view = view
	dirty[id] = true


## The step the map's resize handles snap a room's size to (room units).
const SIZE_SNAP: float = 100.0


## A room's size snapped to SIZE_SNAP (never under 200 × 200).
static func snap_size(size: Vector2) -> Vector2:
	return (size / SIZE_SNAP).round() * SIZE_SNAP


## Resize from the map's handles: only the bounds (`size`) change; nothing inside the scene moves.
func resize(id: StringName, size: Vector2) -> void:
	var s: Vector2 = snap_size(size).max(Vector2(200, 200))
	if room(id).size == s:
		return
	room(id).size = s
	dirty[id] = true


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
	else:  # snap it to the nearest edge
		var s: Vector2 = room(id).size
		var d: Dictionary = { "left": c.x, "right": s.x - c.x, "top": c.y, "bottom": s.y - c.y }
		var side: String = "left"
		for k: String in d:
			if d[k] < d[side]:
				side = k
		var on_edge: Vector2 = { "left": Vector2(0, c.y), "right": Vector2(s.x, c.y), "top": Vector2(c.x, 0), "bottom": Vector2(c.x, s.y) }[side]
		placed = place_end(s, on_edge)
	x.position = placed.exit.position
	x.size = placed.exit.size
	x.door = door
	dirty[id] = true


## Move an exit (its top-left, room units), kept inside the room. A door goes anywhere; an edge
## exit slides along its edge. Where the passage back arrives (the entrance in this room another
## room's exit leads to, nearest this one) comes along, so you still arrive in front of it.
## Returns how far it moved.
func move_exit(id: StringName, i: int, pos: Vector2) -> Vector2:
	var x: Exit = exits(id)[i]
	var s: Vector2 = room(id).size
	var p: Vector2 = pos.clamp(Vector2.ZERO, (s - x.size).max(Vector2.ZERO)).round()
	if not x.door:  # an edge exit stays on its edge
		if x.size.y >= x.size.x:  # a band down the left or right edge
			p.x = x.position.x
		else:
			p.y = x.position.y
	var d: Vector2 = p - x.position
	if d == Vector2.ZERO:
		return d
	var arrive: Entrance = arrival_for(id, i)
	x.position = p
	if arrive != null:
		arrive.position = (arrive.position + d).clamp(Vector2.ZERO, s).round()
	dirty[id] = true
	return d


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
	return map_rect(id).position + (es[0].position * K if not es.is_empty() else map_rect(id).size / 2.0)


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
	world.links = links()
	DirAccess.make_dir_recursive_absolute(world_path.get_base_dir())
	world.take_over_path(world_path)
	ResourceSaver.save(world, world_path)
	world_dirty = false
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
## an edge exit along it (20 thick, up to 400 long) with the arrival just inside, facing in;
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
		if side == "left" or side == "right":
			var len: float = roundf(minf(400.0, h * 0.4))
			var y: float = roundf(clampf(p.y - len / 2.0, 0.0, h - len))
			return { "exit": Rect2(0.0 if side == "left" else w - 20.0, y, 20.0, len), "door": false,
				"entrance": Vector2(120.0 if side == "left" else w - 120.0, roundf(clampf(p.y, 40.0, h - 40.0))),
				"face": 1 if side == "left" else -1 }
		var len2: float = roundf(minf(400.0, w * 0.4))
		var x: float = roundf(clampf(p.x - len2 / 2.0, 0.0, w - len2))
		return { "exit": Rect2(x, 0.0 if side == "top" else h - 20.0, len2, 20.0), "door": false,
			"entrance": Vector2(roundf(clampf(p.x, 40.0, w - 40.0)), 140.0 if side == "top" else h - 140.0), "face": 1 }
	var dx: float = roundf(clampf(p.x - 40.0, 0.0, w - 80.0))
	var dy: float = roundf(clampf(p.y - 70.0, 0.0, h - 140.0))
	return { "exit": Rect2(dx, dy, 80.0, 140.0), "door": true, "entrance": Vector2(dx + 40.0, dy + 100.0), "face": 1 }
