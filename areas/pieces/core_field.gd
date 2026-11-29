@tool
class_name CoreField
extends Node2D
## The planet core's generator (plans/planet-core.md): one node in the area that owns the seed and
## builds everything generated from it at load (and in the editor on any change): the landmarks
## (chunks of terrain sucked in from across time and space, PC1) and the tendrils (look pass 2,
## PC6–PC9: roots strung from the globe to where they cross the play layer, drawn as contour lines
## of a height field by fx/core_tendril.gdshader). Same seed, same core.
##
## Everything it makes is an internal child (never saved into the scene) placed by its own depth
## projection each frame, the same rule as DepthLayer (scaled about the camera, Tune.parallax for
## decor), at its copy nearest the camera so the area loops with no seam. The editor shows it at
## the area's first entrance.

## The look of a far layer when the game's Tune isn't running (the editor): Tune.parallax's default.
const EDITOR_PARALLAX: float = 6.0
## Draw order: behind the play layer from Z_BEHIND down, in front from Z_FRONT up, by depth.
const Z_BEHIND: int = -61
const Z_FRONT: int = 61
const Z_PER_DEPTH: float = 0.25
const SHADER: Shader = preload("res://fx/core_tendril.gdshader")
## Rings per row of the ring data texture (4 texels each; the shader's layout).
const RINGS_PER_ROW: int = 512
## Segments per drawn chunk, and how far a chunk looks either way for segments reaching it.
const CHUNK: int = 6
const MAX_WINDOW: int = 250


## The layout's seed. Reroll picks a new one.
@export var seed: int = 1:
	set(v):
		seed = v
		_queue_build()
@export_tool_button("Reroll", "RandomNumberGenerator") var reroll_button: Callable = reroll

## A big pulse rolled out from the core (PulseDef: big_every); the globe and later sound follow it.
signal big_pulse

## The tendrils' settings (content/core/tendrils.tres). Empty: no tendrils.
@export var tendrils: TendrilDef:
	set(v):
		if tendrils != null and tendrils.changed.is_connected(_queue_build):
			tendrils.changed.disconnect(_queue_build)
		tendrils = v
		if tendrils != null and Engine.is_editor_hint():
			tendrils.changed.connect(_queue_build)
		_queue_build()

## The debug view it starts in (debug builds; see debug_view): the tendril bench starts in the
## black-and-white look.
@export_range(0, 3) var start_view: int = 0
## The globe the tendrils' roots gather on (CoreGlobe). Missing: the middle of the screen.
@export var globe: NodePath = ^"../CoreGlobe"
## How they move: sway, pulses, the big pulse (content/core/pulse.tres). Empty: still.
@export var pulse: PulseDef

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
## Tendrils as made (CoreTendrils.make, fill_rings) plus prow (their first profile's row) and, as
## placed each frame, cross_rot (the heading at the crossing) and cross_swell.
var _tends: Array[Dictionary] = []
var _drawers: Dictionary = {}  ## depth band → its Node2D
var _geo: Dictionary = {}  ## depth band → [points, uvs, indices, colours] this frame
var _mat: ShaderMaterial
var _ring_tex: ImageTexture
var _ring_rows: int = 0
var _prof_tex: ImageTexture
var _t: float = 0.0  ## seconds playing (the colours' drift, the motion)
## Where the tendrils cross the play layer: { at (world, home copy), poly }.
var _crossings: Array[Dictionary] = []
var _body: StaticBody2D  ## the crossings' collision (in game)
## Debug builds: DEBUG_KEY steps through the views: 0 none, 1 the crossings' collision outlines,
## 2 the black-and-white look (PC7), 3 the paths as dots (PC6). The editor shows 1.
const DEBUG_KEY: Key = KEY_F10
var debug_view: int = 0:
	set(v):
		debug_view = v
		_show_debug()
var _debug: Node2D  ## the crossings' outlines
var _dots: Node2D  ## the paths as dots on white
var _white: CanvasLayer  ## the white page under the black-and-white look
var _dot_paths: Array = []  ## per drawn tendril: [points, depths, A, C]
var _big_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _big_wait: float = 0.0  ## seconds to the next big pulse
var _big_t: float = -1.0e9  ## when the last big pulse started (_t)
var _frame: int = 0
## How long the last frame's placing took (µs; for keeping an eye on the cost), and how many rings
## and chunks it drew.
var place_usec: int = 0
var move_usec: int = 0
var drawn_rings: int = 0
var drawn_chunks: int = 0


func _ready() -> void:
	process_priority = 1000  # after the camera has moved this frame (like the area)
	_make_debug()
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
	for b: int in _drawers:
		(_drawers[b] as Node).queue_free()
	_drawers.clear()
	_geo.clear()
	for d: Dictionary in plan_landmarks():
		_make_landmark(d)
	_make_tendrils()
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
		_t += delta
		_tick_big(delta)
		var size: Vector2 = _loop_size()
		for m: Dictionary in _marks:
			m.p = Area.wrap_point((m.p as Vector2) + (m.drift as Vector2) * delta, size)
			m.rot = float(m.rot) + float(m.spin) * delta
	_place()


## Counts down to the next big pulse and sends it (the globe flares with it).
func _tick_big(delta: float) -> void:
	if pulse == null:
		return
	_big_wait -= delta
	if _big_wait <= 0.0:
		_big_wait = pulse.next_big(_big_rng)
		_big_t = _t
		big_pulse.emit()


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
	var t0: int = Time.get_ticks_usec()
	_place_all()
	place_usec = Time.get_ticks_usec() - t0


func _place_all() -> void:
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
	_frame += 1
	_place_tendrils(c, v, size, looping)
	var t0: int = Time.get_ticks_usec()
	if Engine.is_editor_hint() or _frame % 2 == 0:  # (every other frame is plenty for something this slow)
		_make_crossings()
	move_usec = Time.get_ticks_usec() - t0
	if _debug != null and _debug.visible:
		_debug.queue_redraw()
	if _dots != null and _dots.visible:
		_dots.queue_redraw()


# ---------------- crossings: solid where tendrils pass the play layer (PC3, PC9) ----------------

## Works out the crossings from the tendrils as they are now and hands their shapes to the area's
## solids (moving shapes: Solids.set_live) and a physics body.
func _make_crossings() -> void:
	_crossings.clear()
	if tendrils != null:
		for t: Dictionary in _tends:
			if t.behind:
				continue
			var at: Vector2 = t.at
			var r: float = float(t.r) * float(t.get("cross_swell", 1.0))
			var rot: float = t.get("cross_rot", 0.0)
			var cached: Dictionary = t.get("cross_shape", {})
			if cached.is_empty() or absf(angle_difference(float(cached.rot), rot)) > 0.01 or absf(float(cached.r) - r) > 0.5:
				var prof: PackedFloat32Array = (t.profiles as Array)[int(t.cross)]
				var poly: PackedVector2Array = CoreTendrils.crossing_polygon(at, r, prof, rot, tendrils.crossing_points)
				# A varied shape can be concave: convex pieces for the physics.
				var pieces: Array[PackedVector2Array] = Geometry2D.decompose_polygon_in_convex(poly)
				if pieces.is_empty():
					pieces = [poly]
				cached = { "rot": rot, "r": r, "poly": poly, "pieces": pieces }
				t.cross_shape = cached
			_crossings.append({ "at": at, "poly": cached.poly, "pieces": cached.pieces })
	_apply_crossings()


## The crossings' shapes with their copies round the loop (any copy that reaches into the area,
## with room for the player).
func crossing_shapes(pieces: Array[PackedVector2Array] = []) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var size: Vector2 = _loop_size()
	var looping: bool = _area != null and _area.loop
	var room: Rect2 = Rect2(Vector2.ZERO, size).grow(80.0)
	for c: Dictionary in _crossings:
		var poly: PackedVector2Array = c.poly
		var parts: Array = c.get("pieces", [poly])
		if not looping:
			out.append(poly)
			for q: PackedVector2Array in parts:
				pieces.append(q)
			continue
		var box: Rect2 = Rect2(poly[0], Vector2.ZERO)
		for q: Vector2 in poly:
			box = box.expand(q)
		# (wrapped so its middle is inside the area, then every neighbouring copy that reaches in)
		var home: Vector2 = Area.wrap_point(box.get_center(), size) - box.get_center()
		for sx: int in [-1, 0, 1]:
			for sy: int in [-1, 0, 1]:
				var shift: Vector2 = home + Vector2(sx * size.x, sy * size.y)
				if room.intersects(Rect2(box.position + shift, box.size)):
					out.append(_shifted(poly, shift))
					for q: PackedVector2Array in parts:
						pieces.append(_shifted(q, shift))
	return out


static func _shifted(poly: PackedVector2Array, shift: Vector2) -> PackedVector2Array:
	var moved: PackedVector2Array = poly.duplicate()
	for k: int in moved.size():
		moved[k] += shift
	return moved


func _apply_crossings() -> void:
	if Engine.is_editor_hint() or _area == null:
		return
	var pieces: Array[PackedVector2Array] = []
	var shapes: Array[PackedVector2Array] = crossing_shapes(pieces)
	_area.solids.set_live(shapes)
	if _body == null:
		_body = StaticBody2D.new()
		_body.name = "CrossingBody"
		add_child(_body, false, INTERNAL_MODE_BACK)
	var have: Array[Node] = _body.get_children()
	for k: int in maxi(have.size(), pieces.size()):
		if k >= pieces.size():
			(have[k] as CollisionShape2D).disabled = true
			continue
		var cs: CollisionShape2D
		if k < have.size():
			cs = have[k]
		else:
			cs = CollisionShape2D.new()
			cs.shape = ConvexPolygonShape2D.new()
			_body.add_child(cs)
		cs.disabled = false
		(cs.shape as ConvexPolygonShape2D).points = pieces[k]


# ---------------- debug views ----------------

func _make_debug() -> void:
	_debug = Node2D.new()
	_debug.name = "CrossingDebug"
	_debug.z_as_relative = false
	_debug.z_index = RenderingServer.CANVAS_ITEM_Z_MAX - 2
	_debug.draw.connect(_draw_crossings)
	add_child(_debug, false, INTERNAL_MODE_BACK)
	_dots = Node2D.new()
	_dots.name = "PathDots"
	_dots.z_as_relative = false
	_dots.z_index = RenderingServer.CANVAS_ITEM_Z_MAX - 3
	_dots.draw.connect(_draw_dots)
	add_child(_dots, false, INTERNAL_MODE_BACK)
	_white = CanvasLayer.new()
	_white.name = "WhitePage"
	_white.layer = -8
	var page: ColorRect = ColorRect.new()
	page.color = Color.WHITE
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_white.add_child(page)
	add_child(_white, false, INTERNAL_MODE_BACK)
	if Engine.is_editor_hint():
		debug_view = 1
	elif OS.is_debug_build():
		debug_view = start_view
	_show_debug()


func _show_debug() -> void:
	if _debug == null:
		return
	_debug.visible = debug_view == 1
	_dots.visible = debug_view == 3
	_white.visible = debug_view == 2
	if _mat != null:
		_mat.set_shader_parameter(&"bw", debug_view == 2)


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not OS.is_debug_build():
		return
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == DEBUG_KEY:
		debug_view = (debug_view + 1) % 4


func _draw_crossings() -> void:
	var cv: Array = camera_now()
	var size: Vector2 = _loop_size()
	var looping: bool = _area != null and _area.loop
	var w: float = float(cv[1]) / 540.0 * 2.0
	for c: Dictionary in _crossings:
		var poly: PackedVector2Array = c.poly
		var off: Vector2 = Area.nearest_copy(c.at, cv[0], size) - (c.at as Vector2) if looping else Vector2.ZERO
		var pts: PackedVector2Array = PackedVector2Array()
		for q: Vector2 in poly:
			pts.append(q + off)
		pts.append(pts[0])
		_debug.draw_polyline(pts, Color(0.3, 1.0, 0.5, 0.95), w)


## PC6's check: every drawn path as dots on white, red behind the plane, black past it; the root
## (on the globe) and the crossing ringed.
func _draw_dots() -> void:
	var cv: Array = camera_now()
	var c: Vector2 = cv[0]
	var v: float = cv[1]
	var px: float = v / 720.0
	var half: Vector2 = Vector2(v * 16.0 / 9.0, v)
	_dots.draw_rect(Rect2(c - half, half * 2.0), Color.WHITE)
	var gd: Array = _globe_disc(c, Vector2(v * 16.0 / 9.0, v))
	_dots.draw_arc(gd[0], gd[1], 0.0, TAU, 96, Color(0, 0, 0, 0.15), 2.0 * px)
	for d: Array in _dot_paths:
		var pts: PackedVector2Array = d[0]
		var dep: PackedFloat32Array = d[1]
		var last: Vector2 = Vector2.INF
		for i: int in pts.size():
			if last != Vector2.INF and pts[i].distance_to(last) < 14.0 * px and i != pts.size() - 1:
				continue
			last = pts[i]
			var k: float = scale_at(dep[i], v)
			_dots.draw_circle(pts[i], 2.6 * k * px, Color(0.85, 0.1, 0.1) if dep[i] < 0.0 else Color.BLACK)
		_dots.draw_arc(d[2], 6.0 * px, 0.0, TAU, 16, Color(0.85, 0.1, 0.1), 1.5 * px)
		_dots.draw_arc(d[3], 5.0 * px, 0.0, TAU, 16, Color.BLACK, 1.5 * px)


# ---------------- tendrils (PC6–PC9) ----------------

func _make_tendrils() -> void:
	_tends.clear()
	if tendrils == null:
		_make_crossings()
		return
	var made: Array[Dictionary] = CoreTendrils.make(seed, tendrils, _loop_size())
	var rows: int = 0
	for t: Dictionary in made:
		CoreTendrils.fill_rings(t, tendrils, _area.view if _area != null else 810.0)
		t.prow = rows
		rows += (t.profiles as Array).size()
		_tends.append(t)
	_make_profiles(rows)
	_big_rng.seed = hash([seed, "big"])
	_big_wait = pulse.next_big(_big_rng) if pulse != null else 0.0
	_make_crossings()


## Every ring's cross-section in one float texture (the shader's layout: 64 samples, 8 a row).
func _make_profiles(rows: int) -> void:
	var h: int = maxi(1, ceili(rows / 8.0))
	var data: PackedFloat32Array = PackedFloat32Array()
	data.resize(512 * h)
	for t: Dictionary in _tends:
		var base: int = t.prow
		var profs: Array = t.profiles
		for i: int in profs.size():
			var g: int = base + i
			var o: int = (g / 8) * 512 + (g % 8) * 64
			var p: PackedFloat32Array = profs[i]
			for j: int in 64:
				data[o + j] = p[j * p.size() / 64]
	var img: Image = Image.create_from_data(512, h, false, Image.FORMAT_RF, data.to_byte_array())
	_prof_tex = ImageTexture.create_from_image(img)
	_ensure_material()
	_mat.set_shader_parameter(&"profiles", _prof_tex)


func _ensure_material() -> void:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
	var def: TendrilDef = tendrils
	if def == null:
		return
	_mat.set_shader_parameter(&"contour_step", def.contour_step)
	_mat.set_shader_parameter(&"dome", def.dome)
	_mat.set_shader_parameter(&"profile_max", CoreTendrils.PROFILE_MAX)
	_mat.set_shader_parameter(&"body_behind", def.body_behind)
	_mat.set_shader_parameter(&"body_front", def.body_front)
	_mat.set_shader_parameter(&"line_behind", def.line_behind)
	_mat.set_shader_parameter(&"line_front", def.line_front)
	_mat.set_shader_parameter(&"outline_behind", def.outline_behind)
	_mat.set_shader_parameter(&"outline_front", def.outline_front)
	_mat.set_shader_parameter(&"front_darken", def.front_darken)
	_mat.set_shader_parameter(&"tear_style", def.tear_style)
	_mat.set_shader_parameter(&"tear_band", def.tear_band)
	_mat.set_shader_parameter(&"tear_size", def.tear_size)
	_mat.set_shader_parameter(&"tear_dot", def.tear_dot)
	_mat.set_shader_parameter(&"fog_a", def.tear_fog_a)
	_mat.set_shader_parameter(&"fog_b", def.tear_fog_b)
	_mat.set_shader_parameter(&"hot", pulse.hot if pulse != null else Color.WHITE)
	_mat.set_shader_parameter(&"bw", debug_view == 2)


## The depth fade for the tendrils: { far (colour), far_amount, front (colour), front_amount }.
## The area's haze colour and strength, reached at the tendrils' fade depth instead of -1000 (they
## run much deeper than layers do); in front, the area's foreground fade as for layers.
func _fade() -> Dictionary:
	var air: AtmosphereDef = _area.air() if _area != null else AtmosphereDef.new()
	var far: Dictionary = air.look(-1.0e9)
	var front: Dictionary = air.look(AtmosphereDef.FRONT_FULL)
	return { "far": far.color, "far_amount": far.amount, "front": front.color, "front_amount": front.amount }


## The globe now: [centre, radius] in the world (none: the camera's middle, a third of the view).
func _globe_disc(c: Vector2, view_size: Vector2) -> Array:
	var g: Node = get_node_or_null(globe)
	if g is CoreGlobe:
		return (g as CoreGlobe).world_disc(c, view_size)
	return [c, view_size.y / 3.0]


func _drawer(b: int) -> Node2D:
	if _drawers.has(b):
		return _drawers[b]
	var d: Node2D = Node2D.new()
	d.name = "Band%d" % b
	d.z_as_relative = false
	d.z_index = z_for((b + 0.5) * tendrils.band)
	d.material = _mat
	d.draw.connect(_draw_band.bind(b))
	add_child(d, false, INTERNAL_MODE_BACK)
	_drawers[b] = d
	return d


func _draw_band(b: int) -> void:
	var g: Array = _geo.get(b, [])
	if g.is_empty() or (g[2] as PackedInt32Array).is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array((_drawers[b] as Node2D).get_canvas_item(), g[2], g[0], g[3], g[1])


## Where every tendril is this frame: the root strung from the globe (A) to its crossing (C), the
## front walked on from C in the world and projected; radii scaled by depth; rings closer on screen
## than they need to be skipped; then the rings go into the data texture and the tendril into
## chunks (quads), sorted into depth bands.
func _place_tendrils(c: Vector2, v: float, size: Vector2, looping: bool) -> void:
	_geo.clear()
	_dot_paths.clear()
	drawn_rings = 0
	drawn_chunks = 0
	if tendrils == null or _tends.is_empty():
		for b: int in _drawers:
			(_drawers[b] as Node2D).queue_redraw()
		return
	var def: TendrilDef = tendrils
	var vp: Vector2 = Vector2(1920, 1080)
	if not Engine.is_editor_hint() and is_inside_tree():
		vp = get_viewport().get_visible_rect().size
	var px: float = v / vp.y  # world px per screen px
	var half: Vector2 = Vector2(v * vp.x / vp.y, v) * 0.5
	var view: Rect2 = Rect2(c - half, half * 2.0).grow(px * 8.0)
	var fade: Dictionary = _fade()
	var fdepth: float = def.fade_depth if def.fade_depth < 0.0 else def.root_depth
	var fd: float = minf(fdepth, -1.0)
	var far_c: Color = fade.far
	var far_a: float = fade.far_amount
	var front_c: Color = fade.front
	var front_a: float = fade.front_amount
	var cam_d: float = v / DepthLayer.VIEW_PER_Z
	var zpar: float = (EDITOR_PARALLAX if Engine.is_editor_hint() else Tune.parallax) / DepthLayer.DEPTH_PER_Z
	var gd: Array = _globe_disc(c, half * 2.0)
	var g_at: Vector2 = gd[0]
	var g_r: float = gd[1]
	var span: float = def.heading_span * px
	var hspan: float = def.depth_span / -minf(def.root_depth, -1.0)
	var root_d: float = minf(def.root_depth, -1.0)
	var data: PackedFloat32Array = PackedFloat32Array()
	var n_rings: int = 0
	var chunks: Dictionary = {}  # band → Array of [depth, quad, uv]
	var pl: PulseDef = pulse
	var since_big: float = _t - _big_t
	for ti: int in _tends.size():
		var t: Dictionary = _tends[ti]
		var at: Vector2 = t.at
		var off: Vector2 = (Area.nearest_copy(at, c, size) - at) if looping else Vector2.ZERO
		var seen: float = CoreTendrils.loop_alpha(at + off - c, size, def.loop_fade) if looping else 1.0
		if seen <= 0.0:
			continue
		var us: PackedFloat32Array = t.u
		var depth: PackedFloat32Array = t.depth
		var base_r: PackedFloat32Array = t.base_r
		var n: int = us.size()
		var cross: int = t.cross
		var behind: bool = t.behind
		# The ends: A on the globe, C the crossing (or, for one that stays behind, its end projected).
		var a_pt: Vector2 = g_at + (t.root_off as Vector2) * g_r * def.root_area
		var cw: Vector2 = at + off
		var c_pt: Vector2 = cw
		if behind:
			c_pt = c + (cw - c) * (cam_d / maxf(cam_d - float(t.end) * zpar, 1.0))
		var local: PackedVector2Array = t.local
		var xf: Transform2D = CoreTendrils.strung(local[local.size() - 1], a_pt, c_pt)
		# The heading at the crossing: the local shape's end direction, turned with it.
		var ln: int = local.size()
		var h0: float = xf.get_rotation() + (local[ln - 1] - local[maxi(0, ln - 9)]).angle()
		t.cross_rot = h0
		# Quick reject: the root lies near the line A–C, the front within its length of C.
		var rough: Rect2 = Rect2(a_pt, Vector2.ZERO).expand(c_pt).grow(a_pt.distance_to(c_pt) * 0.3 + float(t.r) * 3.0)
		if n > cross + 1:
			rough = rough.merge(Rect2(c_pt, Vector2.ZERO).grow(float(t.front_len) * 1.6 + float(t.r) * 4.0))
		if not view.intersects(rough) and debug_view != 3:
			continue
		var rl: PackedVector2Array = t.ring_local
		var ss: PackedFloat32Array = t.s
		var pts: PackedVector2Array = PackedVector2Array()
		pts.resize(n)
		# The pulse (PC9): waves roll out along s, swelling the tube (capped near the plane) and
		# heating its colour; the root sways and the big pulse kicks it aside, both ends held.
		var heat: PackedFloat32Array = PackedFloat32Array()
		heat.resize(n)
		var swl: PackedFloat32Array = PackedFloat32Array()
		swl.resize(n)
		swl.fill(1.0)
		var sway_v: Vector2 = Vector2.ZERO
		var side: Vector2 = (c_pt - a_pt).normalized().orthogonal() * float(t.kick_sign)
		var ph: Vector4 = t.sway_ph
		var kicking: bool = false
		if pl != null:
			sway_v = pl.sway_at(1.0, _t, Vector2(ph.x, ph.y))
			# (CoreTendrils.wave and swell_cap inlined: this runs for every ring every frame)
			var wt: float = _t * pl.pulse_speed
			var inv_sp: float = TAU / pl.pulse_spacing
			var big_at: float = since_big * pl.big_speed
			var inv_bw: float = 1.0 / pl.big_width
			var big_on: bool = since_big >= 0.0 and big_at - ss[n - 1] < pl.big_width * 4.0
			var cap0: float = 1.0 + pl.max_crossing_swell
			var cap_k: float = pl.swell * (1.0 + pl.big_strength) / 400.0
			for i: int in n:
				var b: float = pow(0.5 + 0.5 * cos((ss[i] - wt) * inv_sp), pl.sharpness)
				if big_on:
					var d: float = (ss[i] - big_at) * inv_bw
					b += exp(-d * d) * pl.big_strength
				heat[i] = minf(b * pl.color, 1.0)
				swl[i] = minf(1.0 + pl.swell * b, cap0 + absf(depth[i]) * cap_k)
			kicking = since_big >= 0.0 and since_big < 0.6 + pl.big_ease + ss[n - 1] / maxf(pl.big_speed, 1.0)
			if not behind:
				t.cross_swell = swl[cross]
			var kick_f: float = pl.big_shift * pl.kick(since_big - def.nominal_reach / maxf(pl.big_speed, 1.0))
			t.front_off = pl.sway_at(1.0, _t, Vector2(ph.z, ph.w)) * 0.6 + Vector2.from_angle(h0).orthogonal() * float(t.kick_sign) * kick_f * 0.5
		for i: int in cross + 1:
			pts[i] = xf * rl[i]
			if pl != null:
				var w: float = sin(PI * us[i])  # (CoreTendrils.sway_weight)
				var push: Vector2 = sway_v
				if kicking:
					push += side * pl.big_shift * pl.kick(since_big - ss[i] / maxf(pl.big_speed, 1.0))
				pts[i] += push * (w * cam_d / maxf(cam_d - depth[i] * zpar, 1.0))
		if n > cross + 1:
			_place_front(t, pts, cw, c, cam_d, zpar, h0)
		# Radii (× the depth scale), then which rings to keep: skip ones closer on screen than needed.
		var rad: PackedFloat32Array = PackedFloat32Array()
		rad.resize(n)
		for i: int in n:
			rad[i] = base_r[i] * swl[i] * (cam_d / maxf(cam_d - depth[i] * zpar, 1.0))
		var keep: PackedInt32Array = PackedInt32Array([0])
		var last: Vector2 = pts[0]
		for i: int in range(1, n):
			var need: float = maxf(def.min_spacing * px, def.ring_spacing * rad[i] * 0.8)
			if i == cross or i == n - 1 or pts[i].distance_squared_to(last) >= need * need:
				keep.append(i)
				last = pts[i]
		var m: int = keep.size()
		var kp: PackedVector2Array = PackedVector2Array()
		var krm: PackedFloat32Array = PackedFloat32Array()  # radius × the shape's widest
		var kd: PackedFloat32Array = PackedFloat32Array()
		kp.resize(m)
		krm.resize(m)
		kd.resize(m)
		var pmax: PackedFloat32Array = t.pmax
		var box: Rect2 = Rect2(pts[0], Vector2.ZERO)
		var jc: int = 0
		for j: int in m:
			var i: int = keep[j]
			kp[j] = pts[i]
			krm[j] = rad[i] * pmax[i]
			kd[j] = depth[i]
			box = box.merge(Rect2(pts[i] - Vector2(krm[j], krm[j]), Vector2(krm[j], krm[j]) * 2.0))
			if i == cross:
				jc = j
		var hd: PackedFloat32Array = CoreTendrils.headings(kp, span)
		hd[jc] = h0  # (the drawn crossing matches the solid)
		if debug_view == 3:
			var dd: PackedFloat32Array = PackedFloat32Array()
			for i: int in n:
				dd.append(depth[i])
			_dot_paths.append([pts.duplicate(), dd, a_pt, c_pt])
		if not view.intersects(box):
			continue
		# The rings' data (the shader's layout).
		var tint0: Color = def.color_at(float(t.hue) + _t * def.drift / 60.0)
		var prow: int = t.prow
		var tear: PackedFloat32Array = t.tear
		var base: int = n_rings
		data.resize((n_rings + m) * 16)
		for j: int in m:
			var i: int = keep[j]
			var d: float = depth[i]
			var o: int = (n_rings + j) * 16
			var fz: float = 0.0
			var tint: Color
			var ra: float = seen
			if d < 0.0:
				fz = clampf(d / fd, 0.0, 1.0)
				tint = tint0.lerp(far_c, far_a * fz)
				ra *= 1.0 - smoothstep(def.root_fade, 1.0, d / root_d)  # (CoreTendrils.root_alpha)
			else:
				tint = tint0.lerp(front_c, front_a * clampf(d / AtmosphereDef.FRONT_FULL, 0.0, 1.0))
			data[o] = kp[j].x
			data[o + 1] = kp[j].y
			data[o + 2] = rad[i]
			data[o + 3] = (d - def.root_depth) * hspan
			data[o + 4] = hd[j]
			data[o + 5] = prow + i
			data[o + 6] = smoothstep(def.plane_from, def.plane_to, d)  # (CoreTendrils.plane_factor)
			data[o + 7] = ra
			data[o + 8] = tint.r
			data[o + 9] = tint.g
			data[o + 10] = tint.b
			data[o + 11] = tear[i]
			data[o + 12] = fz
			data[o + 13] = heat[i]
			data[o + 14] = 1.0
			data[o + 15] = 0.0
		n_rings += m
		drawn_rings += m
		# Chunks of CHUNK segments (none straddling the plane: the two sides draw in different bands).
		var cum: PackedFloat32Array = PackedFloat32Array([0.0])
		var rmax: float = 0.0
		for j: int in range(1, m):
			cum.append(cum[j - 1] + kp[j].distance_to(kp[j - 1]))
		for j: int in m:
			rmax = maxf(rmax, krm[j])
		var s0: int = 0
		while s0 < m - 1:
			var s1: int = mini(s0 + CHUNK, m - 1) - 1  # last segment in the chunk
			if s0 < jc and s1 >= jc:
				s1 = jc - 1
			_add_chunk(chunks, base, s0, s1, kp, krm, kd, cum, rmax, px, def.band)
			s0 = s1 + 1
	_upload_rings(data, n_rings)
	# Bands: sorted back to front within each.
	for b: int in chunks:
		var list: Array = chunks[b]
		list.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		var gp: PackedVector2Array = PackedVector2Array()
		var gu: PackedVector2Array = PackedVector2Array()
		var gi: PackedInt32Array = PackedInt32Array()
		var gc: PackedColorArray = PackedColorArray()
		for e: Array in list:
			var q: PackedVector2Array = e[1]
			var k0: int = gp.size()
			gp.append_array(q)
			for k: int in 4:
				gu.append(e[2])
				gc.append(Color.WHITE)
			gi.append_array([k0, k0 + 1, k0 + 2, k0, k0 + 2, k0 + 3])
		_geo[b] = [gp, gu, gi, gc]
		drawn_chunks += list.size()
		_drawer(b)
	for b: int in _drawers:
		(_drawers[b] as Node2D).queue_redraw()


## The front: from the crossing `cw` (world, at the plane) on along the root's last heading `h0`, with a
## little wander, in the world; each ring projected at its depth into `pts`.
func _place_front(t: Dictionary, pts: PackedVector2Array, cw: Vector2, c: Vector2, cam_d: float, zpar: float, h0: float) -> void:
	var cross: int = t.cross
	var def: TendrilDef = tendrils
	var turns: PackedFloat32Array = t.front_turns
	var walk: PackedVector2Array = PackedVector2Array([cw])
	for j: int in range(1, turns.size()):
		walk.append(walk[j - 1] + Vector2.from_angle(h0 + turns[j]) * def.front_step)
	var us: PackedFloat32Array = t.u
	var depth: PackedFloat32Array = t.depth
	var fl: float = maxf(float(t.front_len), 1.0)
	var off_w: Vector2 = t.get("front_off", Vector2.ZERO)
	for i: int in range(cross + 1, us.size()):
		var x: float = us[i] / def.front_step
		var j: int = mini(floori(x), walk.size() - 2)
		var p: Vector2 = walk[j].lerp(walk[j + 1], x - j)
		p += off_w * (us[i] / fl)
		pts[i] = c + (p - c) * (cam_d / maxf(cam_d - depth[i] * zpar, 1.0))


## One chunk: an oriented quad round segments s0..s1 (their rings' shapes), and every segment of the
## tendril that can reach into it (the shader looks through those for the highest dome).
func _add_chunk(chunks: Dictionary, base: int, s0: int, s1: int, kp: PackedVector2Array, krm: PackedFloat32Array,
		kd: PackedFloat32Array, cum: PackedFloat32Array, rmax: float, px: float, band: float) -> void:
	var dir: Vector2 = kp[s1 + 1] - kp[s0]
	dir = dir.normalized() if dir.length_squared() > 1e-6 else Vector2.RIGHT
	var nrm: Vector2 = dir.orthogonal()
	var a0: float = INF
	var a1: float = -INF
	var b0: float = INF
	var b1: float = -INF
	var dsum: float = 0.0
	var cmax: float = 0.0
	for j: int in range(s0, s1 + 2):
		var q: Vector2 = kp[j] - kp[s0]
		var a: float = q.dot(dir)
		var b: float = q.dot(nrm)
		a0 = minf(a0, a - krm[j])
		a1 = maxf(a1, a + krm[j])
		b0 = minf(b0, b - krm[j])
		b1 = maxf(b1, b + krm[j])
		dsum += kd[j]
		cmax = maxf(cmax, krm[j])
	var g: float = px * 1.5
	a0 -= g
	a1 += g
	b0 -= g
	b1 += g
	var o: Vector2 = kp[s0]
	var quad: PackedVector2Array = PackedVector2Array([o + dir * a0 + nrm * b0, o + dir * a1 + nrm * b0,
		o + dir * a1 + nrm * b1, o + dir * a0 + nrm * b1])
	var mid: Vector2 = o + dir * (a0 + a1) * 0.5 + nrm * (b0 + b1) * 0.5
	var reach: float = Vector2(a1 - a0, b1 - b0).length() * 0.5
	# (by arc length: the tubes don't fold back on themselves, so what's far along is far away)
	var limit: float = reach + minf(rmax, cmax * 1.5) * 1.5
	var m: int = kp.size()
	var lo: int = clampi(cum.bsearch(cum[s0] - limit) - 1, maxi(0, s0 - MAX_WINDOW), s0)
	var hi: int = clampi(cum.bsearch(cum[s1 + 1] + limit), s1, mini(m - 2, s1 + MAX_WINDOW))
	var uv: Vector2 = Vector2((base + s0) * 256.0 + (s0 - lo) + 0.5, (base + s1) * 256.0 + (hi - s1) + 0.5)
	var dm: float = dsum / float(s1 - s0 + 2)
	var b_i: int = floori(dm / band)
	if not chunks.has(b_i):
		chunks[b_i] = []
	(chunks[b_i] as Array).append([dm, quad, uv])


## The rings' data into the texture (rows of RINGS_PER_ROW; the height grows in steps of 4 rows).
func _upload_rings(data: PackedFloat32Array, n: int) -> void:
	var rows: int = maxi(4, ceili(float(n) / RINGS_PER_ROW / 4.0) * 4)
	data.resize(RINGS_PER_ROW * 4 * rows * 4)
	var img: Image = Image.create_from_data(RINGS_PER_ROW * 4, rows, false, Image.FORMAT_RGBAF, data.to_byte_array())
	if _ring_tex == null or rows != _ring_rows:
		_ring_tex = ImageTexture.create_from_image(img)
		_ring_rows = rows
		_ensure_material()
		_mat.set_shader_parameter(&"rings", _ring_tex)
	else:
		_ring_tex.update(img)
	var vp_h: float = 1080.0
	if not Engine.is_editor_hint() and is_inside_tree():
		vp_h = get_viewport().get_visible_rect().size.y
	_mat.set_shader_parameter(&"px", float(camera_now()[1]) / vp_h)
	_mat.set_shader_parameter(&"haze", _fade().far)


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
