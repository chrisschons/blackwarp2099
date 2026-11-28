@tool
class_name CoreField
extends Node2D
## The planet core's generator (plans/planet-core.md): one node in the area that owns the seed and
## builds everything generated from it at load (and in the editor on any change): the landmarks
## (chunks of terrain sucked in from across time and space, PC1). Same seed, same core.
##
## Everything it makes is an internal child (never saved into the scene) placed by its own depth
## projection each frame, the same rule as DepthLayer (scaled about the camera, Tune.parallax for
## decor), at its copy nearest the camera so the area loops with no seam. The editor shows it at
## the area's first entrance.

## The look of a far layer when the game's Tune isn't running (the editor): Tune.parallax's default.
const EDITOR_PARALLAX: float = 6.0
## Draw order (z) for a depth: behind the play layer (z -60) the deeper the lower, in front of the
## player (z 0) the nearer the higher.
const Z_BEHIND: int = -61
const Z_FRONT: int = 61
const Z_PER_DEPTH: float = 0.25

## The layout's seed. Reroll picks a new one.
@export var seed: int = 1:
	set(v):
		seed = v
		_queue_build()
@export_tool_button("Reroll", "RandomNumberGenerator") var reroll_button: Callable = reroll

@export_group("Landmarks")
## The pool of terrain chunks (TerrainPiece scenes); collision is taken off (decor only).
@export var landmarks: Array[PackedScene] = []:
	set(v):
		landmarks = v
		_queue_build()
@export_range(0, 200) var landmark_count: int = 22:
	set(v):
		landmark_count = v
		_queue_build()
## Depths they float at: most between these (behind the play layer)...
@export_range(-20000, 0, 10) var landmark_far: float = -4500.0:
	set(v):
		landmark_far = v
		_queue_build()
@export_range(-20000, 0, 10) var landmark_near: float = -200.0:
	set(v):
		landmark_near = v
		_queue_build()
## ...a share of them in front (between landmark_front.x and .y).
@export_range(0, 1, 0.01) var front_share: float = 0.08:
	set(v):
		front_share = v
		_queue_build()
@export var landmark_front: Vector2 = Vector2(150, 400):
	set(v):
		landmark_front = v
		_queue_build()
## Scale per landmark, a random pick between these.
@export var landmark_scale: Vector2 = Vector2(0.5, 1.3):
	set(v):
		landmark_scale = v
		_queue_build()
## The "you are here" anchors: big ones just behind the play layer (part of landmark_count).
@export_range(0, 20) var anchors: int = 4:
	set(v):
		anchors = v
		_queue_build()
@export var anchor_scale: Vector2 = Vector2(1.4, 2.0):
	set(v):
		anchor_scale = v
		_queue_build()
@export var anchor_depth: Vector2 = Vector2(-160, -60):
	set(v):
		anchor_depth = v
		_queue_build()
## The least world distance between two landmarks (round the loop).
@export_range(0, 4000, 10) var landmark_gap: float = 700.0:
	set(v):
		landmark_gap = v
		_queue_build()
## Front landmarks and anchors keep this far from entrances and exits (so the way in stays clear).
@export_range(0, 4000, 10) var door_clear: float = 1100.0:
	set(v):
		door_clear = v
		_queue_build()
## Slow spin (radians a second, up to) and drift (px a second, up to).
@export_range(0, 1, 0.005) var spin: float = 0.05
@export_range(0, 200, 1) var drift: float = 10.0
@export_group("")

var _area: Area
var _built: bool = false
var _build_queued: bool = false
## Landmarks as made: { node (the holder), p (home), depth, scale, rot, spin, drift, flip, mat }.
var _marks: Array[Dictionary] = []


func _ready() -> void:
	process_priority = 1000  # after the camera has moved this frame (like the area)
	build()


func _exit_tree() -> void:
	_untrack()


## A new random seed (the editor's Reroll).
func reroll() -> void:
	seed = randi() % 1000000


func _queue_build() -> void:
	if not is_inside_tree() or _build_queued:
		return
	_build_queued = true
	(func() -> void:
		_build_queued = false
		build()).call_deferred()


## Makes everything again from the seed and settings.
func build() -> void:
	_area = Area.current(self)
	_untrack()
	for m: Dictionary in _marks:
		if is_instance_valid(m.node):
			(m.node as Node).queue_free()
	_marks.clear()
	for d: Dictionary in plan_landmarks():
		_make_landmark(d)
	_built = true
	_place()


func _untrack() -> void:
	if _area == null or not is_instance_valid(_area):
		return
	for m: Dictionary in _marks:
		if m.get("mat") != null:
			_area.untrack_look(m.mat)


func _loop_size() -> Vector2:
	return _area.size if _area != null else Vector2(8640, 3240)


# ---------------- the plan (pure: same seed, same list) ----------------

## The landmarks the seed gives: { scene (index into `landmarks`), p, depth, scale, rot, spin,
## drift, flip }. The anchors come first. Kept `landmark_gap` apart round the loop (a few tries
## each; one that finds no room is left out).
func plan_landmarks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if landmarks.is_empty():
		return out
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([seed, "landmarks"])
	var size: Vector2 = _loop_size()
	var doors: Array[Vector2] = _doors()
	for i: int in landmark_count:
		var anchor: bool = i < anchors
		var d: float
		var s: float
		if anchor:
			d = rng.randf_range(anchor_depth.x, anchor_depth.y)
			s = rng.randf_range(anchor_scale.x, anchor_scale.y)
		elif rng.randf() < front_share:
			d = rng.randf_range(landmark_front.x, landmark_front.y)
			s = rng.randf_range(landmark_scale.x, landmark_scale.y)
		else:
			d = rng.randf_range(landmark_far, landmark_near)
			s = rng.randf_range(landmark_scale.x, landmark_scale.y)
		var near: bool = anchor or d > 0.0
		var p: Vector2 = Vector2.INF
		for t: int in 12:
			var c: Vector2 = Vector2(rng.randf() * size.x, rng.randf() * size.y)
			if _clear_of(c, out, size) and (not near or _clear_of_doors(c, doors, size)):
				p = c
				break
		var item: Dictionary = { "scene": rng.randi() % landmarks.size(), "p": p, "depth": d, "scale": s,
			"rot": rng.randf_range(-PI, PI), "spin": rng.randf_range(-spin, spin),
			"drift": Vector2.from_angle(rng.randf() * TAU) * rng.randf() * drift, "flip": rng.randf() < 0.5 }
		if p != Vector2.INF:
			out.append(item)
	return out


## Where the area's entrances and exits are (area space; none outside an area).
func _doors() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if _area == null:
		return out
	for n: Node in _area.find_children("*", "Entrance") + _area.find_children("*", "Exit"):
		out.append(_area.to_local((n as Node2D).global_position))
	return out


func _clear_of_doors(c: Vector2, doors: Array[Vector2], size: Vector2) -> bool:
	for d: Vector2 in doors:
		if Area.nearest_copy(d, c, size).distance_to(c) < door_clear:
			return false
	return true


func _clear_of(c: Vector2, out: Array[Dictionary], size: Vector2) -> bool:
	for o: Dictionary in out:
		if Area.nearest_copy(o.p, c, size).distance_to(c) < landmark_gap:
			return false
	return true


# ---------------- making and placing ----------------

func _make_landmark(d: Dictionary) -> void:
	var scene: PackedScene = landmarks[d.scene]
	if scene == null:
		return
	var holder: Node2D = Node2D.new()
	holder.name = "Landmark%d" % _marks.size()
	holder.z_as_relative = false
	holder.z_index = z_for(d.depth)
	var piece: Node = scene.instantiate()
	if piece is TerrainPiece:
		(piece as TerrainPiece).occlude = Occluder.Mode.NONE
	if piece is CollisionObject2D:  # decor only: nothing to bump into, so nothing traps you at the seam
		(piece as CollisionObject2D).collision_layer = 0
		(piece as CollisionObject2D).collision_mask = 0
	for c: Node in piece.find_children("*", "CollisionPolygon2D", true, false):
		c.free()
	holder.add_child(piece)
	if piece is CanvasItem:
		(piece as CanvasItem).use_parent_material = true
	_use_parent_material(piece)
	add_child(holder, false, INTERNAL_MODE_BACK)
	var m: ShaderMaterial = null
	if _area != null:
		m = AtmosphereDef.material(_area.air().look(d.depth))
		holder.material = m
		_area.track_look_at(m, d.depth)
	var mark: Dictionary = d.duplicate()
	mark.node = holder
	mark.mat = m
	_marks.append(mark)


static func _use_parent_material(n: Node) -> void:
	for c: Node in n.get_children():
		if c is CanvasItem and (c as CanvasItem).material == null:
			(c as CanvasItem).use_parent_material = true
		_use_parent_material(c)


func _process(delta: float) -> void:
	if not _built:
		return
	if not Engine.is_editor_hint():
		var size: Vector2 = _loop_size()
		for m: Dictionary in _marks:
			m.p = Area.wrap_point((m.p as Vector2) + (m.drift as Vector2) * delta, size)
			m.rot = float(m.rot) + float(m.spin) * delta
	_place()


## The camera's centre and view height now (the editor: the area's first entrance at its view).
func camera_now() -> Array:
	if Engine.is_editor_hint() or _area == null or not _area.is_inside_tree():
		var at: Vector2 = _loop_size() / 2.0
		if _area != null:
			var e: Entrance = _area.entrance(&"")
			if e != null:
				at = _area.to_local(e.global_position)
		return [at, _area.view if _area != null else 810.0]
	var r: Rect2 = _area.view_rect()
	var cam: Camera2D = get_viewport().get_camera_2d()
	var v: float = float(cam.get(&"view")) if cam != null and cam.get(&"view") != null else r.size.y
	return [_area.to_local(r.get_center()), v]


func _place() -> void:
	var cv: Array = camera_now()
	var c: Vector2 = cv[0]
	var v: float = cv[1]
	var size: Vector2 = _loop_size()
	var looping: bool = _area != null and _area.loop
	for m: Dictionary in _marks:
		var h: Node2D = m.node
		if not is_instance_valid(h):
			continue
		var k: float = scale_at(m.depth, v)
		var p: Vector2 = Area.nearest_copy(m.p, c, size) if looping else (m.p as Vector2)
		h.position = project(p, c, k)
		h.scale = Vector2(-k if m.flip else k, k) * float(m.scale)
		h.rotation = m.rot


# ---------------- the depth projection (shared with the tendrils) ----------------

## How big something at `depth` shows with the camera showing `view` world units high: a decor
## DepthLayer's scale at that depth (Tune.parallax included).
static func scale_at(depth: float, view: float) -> float:
	var par: float = EDITOR_PARALLAX if Engine.is_editor_hint() else Tune.parallax
	return DepthLayer.depth_scale(DepthLayer.z_of(depth) * par, view / DepthLayer.VIEW_PER_Z)


## Where world point `p` at scale `k` shows with the camera centred on `c` (scaled about it).
static func project(p: Vector2, c: Vector2, k: float) -> Vector2:
	return c + (p - c) * k


## The draw order (z) for a depth.
static func z_for(depth: float) -> int:
	if depth < 0.0:
		return maxi(RenderingServer.CANVAS_ITEM_Z_MIN + 8, Z_BEHIND - int(-depth * Z_PER_DEPTH))
	return mini(RenderingServer.CANVAS_ITEM_Z_MAX - 8, Z_FRONT + int(depth * Z_PER_DEPTH))
