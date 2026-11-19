class_name Room
extends Node2D
## A level. Origin is the top-left corner; the player and camera stay inside `size`.
##
## Its pieces: DepthLayers (shapes and decor at a depth, scaled about the camera each frame),
## RoomShapes (solid ones become collision at load), a Backdrop, Entrances and Exits, ZoomZones,
## enemies, and the play kit (game/play.tscn: Combat, the player, shots, effects, camera, HUD).
## Rooms made from the JS scenes live in rooms/world/ (tools/room_import.gd).

## The black outline on play-layer shapes, in screen pixels.
const OUTLINE_PX: float = 3.0

## The room's id (as in content/world.tres and in exits' `to`).
@export var id: StringName
## Its name in pickers (the JS scene's name).
@export var title: String = ""
## World size of the room.
@export var size: Vector2 = Vector2(2400, 1400)
## View height in world units (540 = the old normal camera).
@export var view: float = 540.0
## Show the HUD in this room (the playground turns it off).
@export var show_hud: bool = true
## The air: depth fog on its layers. Empty: the JS defaults.
@export var atmosphere: AtmosphereDef

## Every solid polygon (StaticBody2D collision and solid RoomShapes), in world space.
var solids: Solids = Solids.new()
var _layers: Array[DepthLayer] = []
var _outlined: Dictionary = {}  ## DepthLayer → Array[RoomShape] with outlines


func _ready() -> void:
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
	_process(0.0)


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


## The player starts at the first entrance (rooms without entrances leave it where it is).
func _place_player() -> void:
	var e: Entrance = entrance(&"")
	var p: Player = Combat.current.player if Combat.current != null else null
	if e == null or p == null or Room.current(p) != self:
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


func _process(_delta: float) -> void:
	if _layers.is_empty():
		return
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


## A parallax layer's depth: its "depth" meta if set, else from how slowly it scrolls (0.6 → 12,
## the JS "background far"; faster than 1 → in front).
static func depth_of(layer: Parallax2D) -> float:
	if layer.has_meta(&"depth"):
		return float(layer.get_meta(&"depth"))
	return (1.0 - layer.scroll_scale.x) * 30.0


## The Room that contains `node`, or null.
static func current(node: Node) -> Room:
	var n: Node = node.get_parent()
	while n != null:
		if n is Room:
			return n
		n = n.get_parent()
	return null
