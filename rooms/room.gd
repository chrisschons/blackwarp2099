@tool
class_name Room
extends Node2D
## A level. Origin is the top-left corner; the player and camera stay inside `size`.
##
## Its pieces: DepthLayers (shapes and decor at a depth, scaled about the camera each frame),
## RoomShapes (solid ones become collision at load), a Backdrop, Entrances and Exits, ZoomZones,
## enemies, and the play kit (game/play.tscn: Combat, the player, shots, effects, camera, HUD).
## Rooms made from the JS scenes live in rooms/world/ (tools/room_import.gd). A tool script (so
## the world editor can read rooms in the editor), but it only does anything while playing.

## The black outline on play-layer shapes, in screen pixels.
const OUTLINE_PX: float = 3.0

## The room's id (as in content/world.tres and in exits' `to`).
@export var id: StringName
## Its name in pickers (the JS scene's name).
@export var title: String = ""
## World size of the room (drawn as its bounds in the editor).
@export var size: Vector2 = Vector2(2400, 1400):
	set(v):
		size = v
		if _bounds != null:
			_bounds.queue_redraw()
## View height in world units (540 = the old normal camera).
@export var view: float = 540.0
## Show the HUD in this room (the playground turns it off).
@export var show_hud: bool = true
## The air: depth fog on its layers. Empty: the JS defaults.
@export var atmosphere: AtmosphereDef
## Music while in this room (`content/music/*.tres`). Empty: the general game music.
@export var music: MusicDef
## What the room allows. Normal: everything. Peaceful: no primaries or specials (every heavy is
## fine) and no enemies (placed ones don't appear, waves don't run). Set in the World tab.
@export var category: Category = Category.NORMAL

enum Category { NORMAL, PEACEFUL }

## Every solid polygon (StaticBody2D collision and solid RoomShapes), in world space.
var solids: Solids = Solids.new()
var _layers: Array[DepthLayer] = []
var _outlined: Dictionary = {}  ## DepthLayer → Array[RoomShape] with outlines
## The air: a zone's eases in over AIR_EASE seconds while the player is inside it.
const AIR_EASE: float = 0.6
var _air_zone: ZoomZone
var _air_k: float = 0.0
var _air_drawn: Array = [null, -1.0]  ## the zone and k last put on the layers
## Editor only: draws the room's bounds over everything (not saved: it has no owner).
var _bounds: Node2D

const BOUNDS_COLOR: Color = Color(1.0, 0.35, 0.75, 0.9)


func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(false)
		_add_bounds()
		return
	process_priority = 1000  # after the camera has moved this frame
	for body: Node in find_children("*", "StaticBody2D"):
		for shape: Node in body.find_children("*", "CollisionPolygon2D"):
			var cp: CollisionPolygon2D = shape
			solids.add(cp.global_transform * cp.polygon)
	_build_collision()
	solids.bake(size)
	if atmosphere == null:
		atmosphere = AtmosphereDef.new()
	for n: Node in find_children("*", "Parallax2D"):  # hand-made parallax layers
		atmosphere.apply(n as Parallax2D, depth_of(n as Parallax2D))
	for n: Node in find_children("*", "DepthLayer"):
		var l: DepthLayer = n
		_layers.append(l)
		if l.z != 0.0:
			atmosphere.apply(l, l.z)
		var lines: Array[RoomShape] = []
		for s: Node in l.get_children():
			if s is RoomShape and (s as RoomShape).outlined:
				lines.append(s)
		if not lines.is_empty():
			_outlined[l] = lines
	_place_player()
	Sfx.music(music)
	_process(0.0)


## Editor only: an outline of (0, 0)–size on top of the room's layers, with the size at the corner.
func _add_bounds() -> void:
	_bounds = Node2D.new()
	_bounds.name = "_Bounds"
	_bounds.z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	_bounds.draw.connect(func() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		_bounds.draw_rect(r, BOUNDS_COLOR, false, -1.0)  # (a hairline: 1 px at any zoom)
		_bounds.draw_rect(r.grow(-6.0), Color(BOUNDS_COLOR, 0.35), false, 12.0)
		_bounds.draw_string(ThemeDB.fallback_font, Vector2(16, 44), "%d × %d" % [size.x, size.y],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 32, BOUNDS_COLOR))
	add_child(_bounds, false, Node.INTERNAL_MODE_FRONT)


## Solid RoomShapes become one StaticBody2D, at their true place (their layers aren't scaled yet).
func _build_collision() -> void:
	var body: StaticBody2D
	for n: Node in find_children("*", "RoomShape"):
		var s: RoomShape = n
		if not s.solid or s.polygon.size() < 3:
			continue
		if body == null:
			body = StaticBody2D.new()
			body.name = "Collision"
			add_child(body)
		var poly: PackedVector2Array = s.global_transform * s.polygon
		var cp: CollisionPolygon2D = CollisionPolygon2D.new()
		cp.polygon = poly
		body.add_child(cp)
		solids.add(poly)


## The player starts at the entrance Rooms picks (rooms without entrances leave it where it is).
func _place_player() -> void:
	var p: Player = Combat.current.player if Combat.current != null else null
	if p == null or Room.current(p) != self:
		return
	var e: Entrance = Rooms.arrive(self, p)
	if e == null:
		return
	p.position = e.global_position
	p.face = e.face
	p.reset_physics_interpolation()
	var cam: Node = get_viewport().get_camera_2d()
	if cam != null and cam.has_method(&"snap"):
		cam.snap()


## The entrance with this id, else the first one; null if the room has none.
func entrance(want: StringName) -> Entrance:
	var first: Entrance
	for n: Node in find_children("*", "Entrance"):
		var e: Entrance = n
		if first == null:
			first = e
		if e.id == want:
			return e
	return first


## The world rectangle the camera shows now.
func view_rect() -> Rect2:
	var ct: Transform2D = get_viewport().get_canvas_transform()
	var inv: Transform2D = ct.affine_inverse()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var a: Vector2 = inv * Vector2.ZERO
	return Rect2(a, inv * vp - a)


func _process(delta: float) -> void:
	if _layers.is_empty():
		return
	_ease_air(delta)
	var r: Rect2 = view_rect()
	var center: Vector2 = r.get_center()
	var cam: Camera2D = get_viewport().get_camera_2d()
	var v: float = float(cam.get(&"view")) if cam != null and cam.get(&"view") != null else r.size.y
	var px: float = r.size.y / get_viewport().get_visible_rect().size.y  # world units per screen pixel
	for l: DepthLayer in _layers:
		var k: float = l.place(center, v)
		if _outlined.has(l):
			for s: RoomShape in _outlined[l]:
				s.outline_width = OUTLINE_PX * px / k


## A zone's air eases in while the player is inside it, and out after (draw.js airOf): it
## eases out of the old zone before easing into a new one.
func _ease_air(delta: float) -> void:
	var p: Player = Combat.current.player if Combat.current != null else null
	var want: ZoomZone = ZoomZone.air_at(get_tree(), p.position) if p != null and is_inside_tree() else null
	if want != _air_zone:
		_air_k -= delta / AIR_EASE
		if _air_k <= 0.0:
			_air_k = 0.0
			_air_zone = want
	elif _air_zone != null:
		_air_k = minf(1.0, _air_k + delta / AIR_EASE)
	if _air_drawn[0] == _air_zone and is_equal_approx(_air_drawn[1], _air_k):
		return
	_air_drawn = [_air_zone, _air_k]
	for l: DepthLayer in _layers:
		if l.z == 0.0 or not l.material is ShaderMaterial:
			continue
		var look: Dictionary = atmosphere.look(l.z)
		if _air_zone != null and _air_k > 0.0:
			look = AtmosphereDef.blend(look, _air_zone.atmosphere.look(l.z), _air_k)
		AtmosphereDef.set_look(l.material, look)


## A parallax layer's depth: its "depth" meta if set, else from how slowly it scrolls (0.6 → 12,
## the JS "background far"; faster than 1 → in front).
static func depth_of(layer: Parallax2D) -> float:
	if layer.has_meta(&"depth"):
		return float(layer.get_meta(&"depth"))
	return (1.0 - layer.scroll_scale.x) * 30.0


## May primaries and specials fire in a room of this category? (Heavies always may.)
static func weapons_allowed(c: Category) -> bool:
	return c != Category.PEACEFUL


## May enemies appear (placed ones, waves) in a room of this category?
static func spawns_allowed(c: Category) -> bool:
	return c != Category.PEACEFUL


## True when `node` is inside a peaceful room (outside any room, like the playground: false).
static func peaceful(node: Node) -> bool:
	var r: Room = current(node)
	return r != null and r.category == Category.PEACEFUL


## The Room that contains `node`, or null.
static func current(node: Node) -> Room:
	var n: Node = node.get_parent()
	while n != null:
		if n is Room:
			return n
		n = n.get_parent()
	return null
