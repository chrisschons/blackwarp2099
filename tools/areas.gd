class_name AreaTools
extends RefCounted
## Building room scenes in code: a new room, its layers, shapes, decor and pieces, and saving it.
## The room importer uses these; the world plugin (T6) will call the same ones.
##
##   var room: Area = AreaTools.new_room(&"canyon", Vector2(3206, 1100), 540.0)
##   AreaTools.add_shape(room, 0.0, points, Color("#5a3f3a"))
##   AreaTools.add_exit(room, Rect2(0, 600, 20, 400), &"brute-outpost", &"from-canyon", false)
##   AreaTools.save(room, WorldDef.scene_path(&"canyon"))

const PLAY_KIT: String = "res://game/play.tscn"
const DEFAULT_COLOR: Color = Color("#3d3654")

## The template's layers (depth, label, solid), far to near.
const LAYERS: Array[Dictionary] = [
	{ "depth": -1000.0, "label": "backdrop", "solid": false },
	{ "depth": -600.0, "label": "", "solid": false },
	{ "depth": -300.0, "label": "", "solid": false },
	{ "depth": -100.0, "label": "", "solid": false },
	{ "depth": 0.0, "label": "play", "solid": true },
	{ "depth": 200.0, "label": "", "solid": false },
	{ "depth": 600.0, "label": "", "solid": false },
]


## A new room with a backdrop, the node groups pieces go in, and the play kit.
static func new_room(id: StringName, size: Vector2, view: float) -> Area:
	var room: Area = Area.new()
	room.name = _node_name(String(id))
	room.id = id
	room.size = size
	room.view = view
	var bd: Backdrop = Backdrop.new()
	bd.name = Backdrop.NAME
	room.add_child(bd)
	for group: String in ["Layers", "Pieces", "Enemies"]:
		var n: Node2D = Node2D.new()
		n.name = group
		room.add_child(n)
	var kit: Node = (load(PLAY_KIT) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	kit.name = "Play"
	room.add_child(kit)
	return room


## The layer at this depth (made if needed, named "<depth> <label>"). New ones are solid when
## `solid` (the play layer is by default).
static func layer_for(room: Area, depth: float, label: String = "", solid: int = -1) -> DepthLayer:
	var holder: Node = room.get_node("Layers")
	for n: Node in holder.get_children():
		var l: DepthLayer = n
		if is_equal_approx(l.depth, depth):
			return l
	var l: DepthLayer = DepthLayer.new()
	l.true_depth = depth == 0.0 if solid < 0 else solid == 1
	l.name = ("%d %s" % [roundi(depth), label]).strip_edges()
	holder.add_child(l)
	return l


## A flat shape at a depth. Solid: blocks things (the layer's own setting when left out). Shapes
## that cross themselves are split into clean pieces. Returns the shapes made.
static func add_shape(room: Area, depth: float, points: PackedVector2Array, color: Color,
		solid: int = -1) -> Array[AreaShape]:
	var l: DepthLayer = layer_for(room, depth)
	var made: Array[AreaShape] = []
	for poly: PackedVector2Array in clean_polygon(points):
		var s: AreaShape = AreaShape.new()
		s.name = "Shape%d" % l.get_child_count()
		s.polygon = poly
		s.color = color
		s.solid = l.true_depth if solid < 0 else solid == 1
		s.outlined = depth == 0.0
		l.add_child(s)
		made.append(s)
	return made


## A picture at a depth, `pos` its middle.
static func add_decor(room: Area, depth: float, tex: Texture2D, pos: Vector2, scale: float,
		flip: bool = false, rot: float = 0.0) -> Sprite2D:
	var l: DepthLayer = layer_for(room, depth)
	var s: Sprite2D = Sprite2D.new()
	s.name = "Decor%d" % l.get_child_count()
	s.texture = tex
	s.position = pos
	s.scale = Vector2(scale, scale)
	s.flip_h = flip
	s.rotation = rot
	l.add_child(s)
	return s


static func add_entrance(room: Area, id: StringName, pos: Vector2, face: int) -> Entrance:
	var e: Entrance = Entrance.new()
	e.name = "Entrance_" + _node_name(String(id))
	e.id = id
	e.position = pos
	e.face = 1 if face >= 0 else -1
	room.get_node("Pieces").add_child(e, true)
	return e


static func add_exit(room: Area, box: Rect2, to: StringName, at: StringName, door: bool, label: String = "") -> Exit:
	var x: Exit = Exit.new()
	x.name = "Exit_" + (_node_name(String(to)) if to != &"" else "nowhere")
	x.position = box.position
	x.size = box.size
	x.to = to
	x.at = at
	x.door = door
	x.label = label
	room.get_node("Pieces").add_child(x, true)
	return x


static func add_zoom_zone(room: Area, box: Rect2, view: float, air: AtmosphereDef = null) -> ZoomZone:
	var z: ZoomZone = ZoomZone.new()
	z.name = "ZoomZone%d" % room.get_node("Pieces").get_child_count()
	z.position = box.position
	z.size = box.size
	z.view = view
	z.atmosphere = air
	room.get_node("Pieces").add_child(z)
	return z


static func add_npc(room: Area, id: StringName, pos: Vector2, title: String, color: Color,
		lines: PackedStringArray, portrait: Texture2D = null, portrait_align: String = "center") -> Npc:
	var n: Npc = Npc.new()
	n.name = "Npc_" + _node_name(String(id))
	n.id = id
	n.position = pos
	n.title = title
	n.color = color
	n.lines = lines
	n.portrait = portrait
	n.portrait_align = portrait_align
	room.get_node("Pieces").add_child(n)
	return n


static func add_thing(room: Area, def: ThingDef, pos: Vector2) -> Thing:
	var t: Thing = Thing.new()
	t.def = def
	t.position = pos
	var holder: Node = room.get_node("Pieces")
	t.name = "Thing_" + _node_name(def.resource_path.get_file().get_basename())
	holder.add_child(t)
	return t


static func add_enemy(room: Area, def: EnemyDef, pos: Vector2, once: bool = false) -> Enemy:
	var e: Enemy = Enemy.new()
	e.def = def
	e.position = pos
	e.once = once
	var holder: Node = room.get_node("Enemies")
	e.name = _node_name(String(def.resource_path.get_file().get_basename())).capitalize().replace(" ", "") + str(holder.get_child_count())
	holder.add_child(e)
	return e


## Draw order: the layers behind (far first), the play layer, then the ones in front over the
## player. Also sorts them in the scene tree the same way.
static func sort_layers(room: Area) -> void:
	var holder: Node = room.get_node("Layers")
	var ls: Array[DepthLayer] = []
	for n: Node in holder.get_children():
		ls.append(n as DepthLayer)
	ls.sort_custom(func(a: DepthLayer, b: DepthLayer) -> bool: return a.depth < b.depth)
	var rank: Dictionary = { -1: 0, 0: 0, 1: 0 }
	for i: int in ls.size():
		var l: DepthLayer = ls[i]
		holder.move_child(l, i)
		var band: int = signi(int(l.depth))
		l.z_index = { -1: -200, 0: -60, 1: 200 }[band] + rank[band]
		rank[band] += 1


## Saves the room as a scene (everything it holds becomes part of it). `sort`: put the layers in
## draw order first (the importer does; the world editor leaves hand-made order alone).
static func save(room: Area, path: String, sort: bool = true) -> Error:
	if sort:
		sort_layers(room)
	_own(room, room)
	var packed: PackedScene = PackedScene.new()
	var err: Error = packed.pack(room)
	if err != OK:
		return err
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	packed.take_over_path(path)  # (so nothing keeps a stale copy of the old one cached)
	return ResourceSaver.save(packed, path)


## The template new areas start from: 2400 × 1200, a ceiling and a floor, an entrance "start" at
## the left, a default atmosphere, an empty layer at each depth in LAYERS. Edit areas/_template.tscn
## to change what new areas get (make_template() writes the built-in one).
const TEMPLATE: String = "res://areas/_template.tscn"
## On the template's root (shown as its tooltip in the scene tree).
const ROOM_HOWTO: String = "An area. To make a new one, duplicate this file (or use New area in the World tab).\nLayers: the number a layer's name starts with is its depth (0 play, negative behind, positive in front); rename to move it.\nTo make a room (a one-screen interior): turn on lock_camera, set size to one screen (960 x 540 at view 540), and delete the layers you don't need (a room usually keeps -300, 0 play and 200)."


static func make_template() -> Error:
	var room: Area = _plain_template()
	var err: Error = save(room, TEMPLATE)
	room.free()
	return err


## The built-in starter (what make_template saves), not saved.
static func _plain_template() -> Area:
	var room: Area = new_room(&"new-room", Vector2(2400, 1200), 540.0)
	(room.get_node(Backdrop.NAME) as Backdrop).color = Color("#1a1726")
	room.atmosphere = AtmosphereDef.new()
	room.editor_description = ROOM_HOWTO
	for info: Dictionary in LAYERS:  # a layer at every depth, ready for art
		layer_for(room, info.depth, info.label, 1 if info.solid else 0)
	add_shape(room, 0.0, PackedVector2Array([Vector2(0, 0), Vector2(2400, 0), Vector2(2400, 40), Vector2(0, 40)]), DEFAULT_COLOR)
	add_shape(room, 0.0, PackedVector2Array([Vector2(0, 1140), Vector2(2400, 1140), Vector2(2400, 1200), Vector2(0, 1200)]), DEFAULT_COLOR)
	add_entrance(room, &"start", Vector2(200, 600), 1)
	return room


## A new room from the template, with this id (not saved yet). Without a template file it starts
## from the built-in one.
static func from_template(id: StringName, title: String = "") -> Area:
	var room: Area = (load(TEMPLATE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_MAIN) \
		if ResourceLoader.exists(TEMPLATE) else _plain_template()
	room.name = _node_name(String(id))
	room.id = id
	room.title = title
	return room


## A polygon as clean simple pieces: as it is if it triangulates, else untangled (holes dropped).
static func clean_polygon(points: PackedVector2Array) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if points.size() < 3:
		return out
	if not Geometry2D.triangulate_polygon(points).is_empty():
		out.append(points)
		return out
	for p: PackedVector2Array in Geometry2D.merge_polygons(points, points):
		if not Geometry2D.is_polygon_clockwise(p) and p.size() >= 3:
			out.append(p)
	if out.is_empty():  # all came back wound the other way: keep them
		for p: PackedVector2Array in Geometry2D.merge_polygons(points, points):
			if p.size() >= 3:
				out.append(p)
	return out


static func _own(node: Node, owner_node: Node) -> void:
	for c: Node in node.get_children():
		c.owner = owner_node
		if c.scene_file_path == "":  # not an instanced scene: its children are ours too
			_own(c, owner_node)


static func _node_name(s: String) -> String:
	return s.replace("-", "_").validate_node_name()
