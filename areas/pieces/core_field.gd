@tool
class_name CoreField
extends Node2D
## The planet core's generator (plans/planet-core.md): one node in the area that owns the seed and
## builds everything generated from it at load (and in the editor on any change): the landmarks
## (chunks of terrain sucked in from across time and space, PC1) and the tendrils (the ink string,
## PC7–PC9: InkTendril shapes sprawling out of their spawn points far back, moved by real parallax in
## fx/ink_tendril.gdshader; CoreInk has the maths). Same seed, same core.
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


## The layout's seed. Reroll picks a new one.
@export var seed: int = 1:
	set(v):
		seed = v
		_queue_build()
@export_tool_button("Reroll", "RandomNumberGenerator") var reroll_button: Callable = reroll

enum VeilMode { MIX, ADD, SCREEN }
const VEIL_SHADER: Shader = preload("res://fx/veil.gdshader")

## A big pulse rolled out from the core (PulseDef: big_every); the globe and later sound follow it.
signal big_pulse

## The tendrils' settings (content/core/tendrils.tres). Empty: no tendrils.
@export var tendrils: InkTendrilDef:
	set(v):
		if tendrils != null and tendrils.changed.is_connected(_queue_build):
			tendrils.changed.disconnect(_queue_build)
		tendrils = v
		if tendrils != null and Engine.is_editor_hint():
			tendrils.changed.connect(_queue_build)
		_queue_build()

## How the tendrils are drawn. Shapes: the ink string (hundreds of stacked shapes each, InkTendril).
## Lines: one Line2D per depth section (far start, back half, front half), plain ink whose width
## billows (InkLine, fx/ink_line.gdshader; the def's Lines group). Everything else is the same.
enum Drawing { SHAPES, LINES }
@export var drawing: Drawing = Drawing.SHAPES:
	set(v):
		drawing = v
		_queue_build()

## The debug view it starts in (debug builds; see debug_view): the tendril bench starts in the
## black-and-white look.
@export_range(0, 3) var start_view: int = 0
## The globe the tendrils' roots gather on (CoreGlobe). Missing: the middle of the screen.
@export var globe: NodePath = ^"../CoreGlobe"
## How they move: sway, pulses, the big pulse (content/core/pulse.tres). Empty: still.
@export var pulse: PulseDef
## A flat veil over the whole screen at the player layer: over everything behind it (the globe, the
## tendrils' back halves), under the play layer and the tendrils' fronts. Alpha 0: none.
@export var veil: Color = Color(1.0, 0.82, 0.9, 0.35):
	set(v):
		veil = v
		if _veil != null:
			_veil.queue_redraw()
## Another at the cutoff (where the tendrils' start fade ends and their ink seeps out): over the
## globe and the faded starts, under the rest of the back halves and the seeping ink. Alpha 0: none.
@export var cut_veil: Color = Color(1.0, 0.82, 0.9, 0.35):
	set(v):
		cut_veil = v
		_look_cut_veil()
## How it lays over what's under it (alpha: how much): Mix goes toward the colour (black greys),
## Add adds it, Screen screens it (black turns the colour, white stays white; reads the screen).
@export var cut_veil_mode: VeilMode = VeilMode.SCREEN:
	set(v):
		cut_veil_mode = v
		_look_cut_veil()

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
## Tendrils as made (CoreInk.make) plus mat (their own material: the shader's delta), back and
## front (their drawers either side of the play layer) and, as placed each frame, delta.
var _tends: Array[Dictionary] = []
var _tear_def: TearDef  ## the end tears' def with its halo off (_end_tear_def)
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
var _big_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _big_wait: float = 0.0  ## seconds to the next big pulse
var _big_t: float = -1.0e9  ## when the last big pulse started (_t)
var _frame: int = 0
## How long the last frame's placing took (µs; for keeping an eye on the cost) and how many tendrils
## it showed.
var place_usec: int = 0
var drawn: int = 0
var _veil: Node2D  ## the veil at the player layer (follows the camera)
var _cut_veil: Node2D  ## the veil at the cutoff


func _ready() -> void:
	process_priority = 1000  # after the camera has moved this frame (like the area)
	_make_veil()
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
	if _veil != null:
		_veil.position = c
		_cut_veil.position = c
	_place_tendrils(c, v, size, looping)
	if _debug != null and _debug.visible:
		_debug.queue_redraw()
	if _dots != null and _dots.visible:
		_dots.queue_redraw()


# ---------------- crossings: solid where tendrils pass the play layer (PC3, PC9) ----------------

## Works out the crossings from the tendrils as they are now and hands their shapes to the area's
## solids (moving shapes: Solids.set_live) and a physics body.
func _make_crossings() -> void:
	_crossings.clear()
	for t: Dictionary in _tends:
		if t.has("broken_at"):
			continue
		var poly: PackedVector2Array = PackedVector2Array()
		for q: Vector2 in t.solid as PackedVector2Array:
			poly.append((t.at as Vector2) + q)
		if poly.size() >= 3:
			_crossings.append({ "at": t.at, "poly": poly, "pieces": [poly] })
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

## The veil: one big rect just over the tendrils' back halves (Z_BEHIND) and under the play layer.
## And the cutoff's under the back halves (its z is set with them, _place_tendrils).
func _make_veil() -> void:
	_veil = _veil_node("Veil", func() -> Color: return veil)
	_veil.z_index = Z_BEHIND
	_cut_veil = _veil_node("CutVeil", func() -> Color: return cut_veil)
	_look_cut_veil()


## The cut veil's blend (cut_veil_mode).
func _look_cut_veil() -> void:
	if _cut_veil == null:
		return
	match cut_veil_mode:
		VeilMode.ADD:
			var m: CanvasItemMaterial = CanvasItemMaterial.new()
			m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			_cut_veil.material = m
		VeilMode.SCREEN:
			var sm: ShaderMaterial = ShaderMaterial.new()
			sm.shader = VEIL_SHADER
			sm.set_shader_parameter(&"color", cut_veil)
			_cut_veil.material = sm
		_:
			_cut_veil.material = null
	_cut_veil.queue_redraw()


func _veil_node(label: String, col: Callable) -> Node2D:
	var n: Node2D = Node2D.new()
	n.name = label
	n.z_as_relative = false
	n.draw.connect(func() -> void:
		var c: Color = col.call()
		if c.a > 0.0:
			n.draw_rect(Rect2(-20000, -20000, 40000, 40000), c))
	add_child(n, false, INTERNAL_MODE_BACK)
	return n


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


## PC7's check: every shown tendril's shapes as dots on white (red before the plane, black past it),
## its start (red) and anchor (blue) ringed, the globe outlined.
func _draw_dots() -> void:
	var cv: Array = camera_now()
	var c: Vector2 = cv[0]
	var v: float = cv[1]
	var px: float = v / 720.0
	var vs: Vector2 = Vector2(v * 16.0 / 9.0, v)
	_dots.draw_rect(Rect2(c - vs, vs * 2.0), Color.WHITE)
	var gd: Array = _globe_disc(c, vs)
	_dots.draw_arc(gd[0], gd[1], 0.0, TAU, 96, Color(0, 0, 0, 0.15), 2.0 * px)
	if tendrils == null:
		return
	for t: Dictionary in _tends:
		if not (t.back as Node2D).visible:
			continue
		var pos: PackedVector2Array = t.s.pos
		var us: PackedFloat32Array = t.s.u
		var d: Vector2 = t.get("delta", Vector2.ZERO)
		for i: int in range(0, us.size(), 3):
			var q: Vector2 = CoreInk.screen_at(pos[i], us[i], t.get("origin", c), d, tendrils)
			_dots.draw_circle(q, 2.6 * px, Color(0.85, 0.1, 0.1) if us[i] < tendrils.plane else Color.BLACK)
		var a: Vector2 = CoreInk.screen_at(t.a_rel, tendrils.plane, t.get("origin", c), d, tendrils)
		_dots.draw_arc(t.get("origin", c), 7.0 * px, 0.0, TAU, 16, Color(0.85, 0.1, 0.1), 2.0 * px)
		_dots.draw_arc(a, 9.0 * px, 0.0, TAU, 20, Color(0.1, 0.5, 1.0), 2.0 * px)


# ---------------- tendrils (PC7–PC9: the ink string) ----------------

func _make_tendrils() -> void:
	for t: Dictionary in _tends:
		for k: String in ["root", "back", "front", "tip", "tear", "seep", "blob", "end_ink", "cut_blob", "target"]:
			if is_instance_valid(t.get(k)):
				(t[k] as Node).queue_free()
	_tends.clear()
	if tendrils != null:
		var doors: Array[Vector2] = _doors()
		for t: Dictionary in CoreInk.make(seed, tendrils, _loop_size(), doors):
			var mat: ShaderMaterial = InkTendril.material_for(tendrils)
			InkTendril.set_pulse(mat, pulse)
			mat.set_shader_parameter(&"length_px", t.length)
			mat.set_shader_parameter(&"sway_ph", t.sway_ph)
			mat.set_shader_parameter(&"side", t.side)
			t.mat = mat
			t.mats = [mat]
			var half: int = t.half
			# (the faded start up to the cutoff, then the rest of the back half: the cut veil goes between)
			var cut: int = mini(CoreInk.cut_index(t, tendrils), half)
			if drawing == Drawing.LINES:
				_make_lines(t, cut, half)
			else:
				t.root = _ink_drawer(InkTendril.mesh_of(t.s, tendrils, true, 0, cut), mat, "InkRoot")
				t.back = _ink_drawer(InkTendril.mesh_of(t.s, tendrils, true, cut, half), mat, "InkBack")
				t.front = _ink_drawer(InkTendril.mesh_of(t.s, tendrils, true, half), mat, "InkFront")
			if (t.s as Dictionary).has("blob_spec"):
				var b: Node2D = InkTendril.blob_drawer(tendrils, t.s.blob_spec, true)
				b.z_as_relative = false
				add_child(b, false, INTERNAL_MODE_BACK)
				t.blob = b
			if tendrils.tear_piece:
				t.tear = _end_tear(t)
			if not Engine.is_editor_hint():
				var tg: TendrilTarget = TendrilTarget.new()
				tg.name = "TendrilTarget"
				tg.def = TendrilTarget.def_for(tendrils.hp, float(t.reach) * 0.7, tendrils.waves)
				tg.solid = t.solid
				tg.position = t.at
				tg.broke.connect(_break.bind(t))
				add_child(tg)
				t.target = tg
			if tendrils.cut_blob:
				var rs: PackedFloat32Array = t.s.r
				var spec: Array[Vector4] = InkTendril.blob_spec(t.seed, rs[CoreInk.cut_index(t, tendrils)] * tendrils.cut_blob_size, "cut")
				var cb: Node2D = InkTendril.blob_drawer(tendrils, spec, true, tendrils.cut_blob_color, 0.0)
				cb.name = "CutBlob"
				cb.z_as_relative = false
				add_child(cb, false, INTERNAL_MODE_BACK)
				t.cut_blob = cb
			if tendrils.seep != null:
				t.seep = _seep(t)
			if tendrils.end_ink != null:
				var e: AmbientEffect = AmbientEffect.new()
				e.name = "EndInk"
				e.effect = tendrils.end_ink
				e.cap = tendrils.end_ink_cap
				e.hit_solids = false
				e.z_as_relative = false
				add_child(e, false, INTERNAL_MODE_BACK)
				t.end_ink = e
			_tends.append(t)
	_big_rng.seed = hash([seed, "big"])
	_big_wait = pulse.next_big(_big_rng) if pulse != null else 0.0
	_make_crossings()


## A tendril killed (its TendrilTarget): it breaks, flying out from the screen's middle now and
## fading (the shader, and _place_tendrils for its blobs); its ink stops and its solid goes.
func _break(t: Dictionary) -> void:
	t.broken_at = _t
	t.break_from = camera_now()[0]
	for mat: ShaderMaterial in t.mats:
		mat.set_shader_parameter(&"break_from", t.break_from)
	for k: String in ["seep", "end_ink"]:
		if t.get(k) != null:
			(t[k] as AmbientEffect).rate_scale = 0.0
	if t.get("tear") != null:
		(t.tear as Node2D).visible = false
	_make_crossings()


## How far a broken tendril's bit has flown `bt` seconds after the break, out from `from`.
static func break_offset(p: Vector2, from: Vector2, bt: float, def: InkTendrilDef) -> Vector2:
	var away: Vector2 = p - from
	var dir: Vector2 = away.normalized() if away.length() > 0.001 else Vector2.RIGHT
	var tt: float = minf(bt, def.break_time)
	return dir * def.break_speed * tt * (1.0 - 0.3 * tt / maxf(def.break_time, 0.001))


## A drawer for one half of a tendril: draws its mesh once (the shader moves it).
func _ink_drawer(mesh: ArrayMesh, mat: ShaderMaterial, label: String) -> Node2D:
	var d: Node2D = Node2D.new()
	d.name = label
	d.z_as_relative = false
	d.material = mat
	var box: AABB = mesh.get_aabb()
	d.set_meta(&"box", Rect2(box.position.x, box.position.y, box.size.x, box.size.y))
	d.draw.connect(func() -> void:
		if mesh.get_surface_count() > 0:
			d.draw_mesh(mesh, null))
	add_child(d, false, INTERNAL_MODE_BACK)
	return d


## The line drawing (Drawing.LINES): a Line2D each for the faded start, the back half and the front
## half (each sharing a shape with the next, so they join), and the end (the broken-up stretch and the
## tear) as a small mesh of the shapes with their material, outlines off but the tear's rim.
func _make_lines(t: Dictionary, cut: int, half: int) -> void:
	var m: int = (t.s.u as PackedFloat32Array).size()
	var tip_from: int = maxi(m - (tendrils.tear_before + 1), half + 1) if tendrils.show_tear else m
	var line_to: int = mini(tip_from + 1, m)
	if tendrils.scatter_from < 1.0:
		# (the broken-up end: the scattered shapes, over the line as it thins away)
		tip_from = mini(tip_from, maxi(CoreInk.half_index(t.s.u, tendrils.scatter_from), half + 1))
		line_to = mini(line_to, CoreInk.half_index(t.s.u, tendrils.scatter_from + tendrils.line_end_taper) + 1)
	t.phase = fposmod(float(t.seed) * 0.6180339, 1.0) * TAU
	# (the start runs on a little under the back half: cut square at a bend, the two left a slit)
	t.root = _line_drawer(InkLine.section(t.s, tendrils, 0, mini(cut + 5, half + 1)), t, "LineRoot")
	t.back = _line_drawer(InkLine.section(t.s, tendrils, cut, half + 1), t, "LineBack")
	t.front = _line_drawer(InkLine.section(t.s, tendrils, half, line_to, true), t, "LineFront")
	# (its round start reaches back past the plane: full ink there too)
	((t.front as Line2D).material as ShaderMaterial).set_shader_parameter(&"faded_ink", tendrils.fill)
	if tip_from < m:
		t.tip = _ink_drawer(InkTendril.mesh_of(t.s, _tip_def(), true, tip_from, m), t.mat, "InkTip")


func _line_drawer(sec: Dictionary, t: Dictionary, label: String) -> Line2D:
	var line: Line2D = InkLine.make_line(sec, tendrils, pulse)
	line.name = label
	line.z_as_relative = false
	var lm: ShaderMaterial = line.material
	lm.set_shader_parameter(&"length_px", t.length)
	lm.set_shader_parameter(&"sway_ph", t.sway_ph)
	lm.set_shader_parameter(&"side", t.side)
	lm.set_shader_parameter(&"phase", t.phase)
	(t.mats as Array).append(lm)
	var box: Rect2 = Rect2()
	var pts: PackedVector2Array = sec.points
	if not pts.is_empty():
		box = Rect2(pts[0], Vector2.ZERO)
		for q: Vector2 in pts:
			box = box.expand(q)
	# (room for the widest billow and swell)
	var wide: float = 1.0 + tendrils.line_variation + tendrils.line_lobes
	if pulse != null:
		wide *= 1.0 + pulse.swell * (1.0 + pulse.big_strength)
	line.set_meta(&"box", box.grow(line.width * 0.5 * wide))
	add_child(line, false, INTERNAL_MODE_BACK)
	return line


var _tip_shapes_def: InkTendrilDef
## The tear shapes' def in the line drawing: no outlines (the line has none) but the tear's rim.
func _tip_def() -> InkTendrilDef:
	if _tip_shapes_def == null or _tip_shapes_def.get_meta(&"from") != tendrils:
		_tip_shapes_def = tendrils.duplicate()
		_tip_shapes_def.line_width = 0.0
		_tip_shapes_def.set_meta(&"from", tendrils)
	return _tip_shapes_def


## Down's warp tear on a tendril's end (CoreField moves it with the end each frame).
func _end_tear(t: Dictionary) -> Tear:
	var tr: Tear = Tear.new()
	tr.name = "EndTear"
	tr.def = _end_tear_def()
	tr.size = Vector2.ONE * CoreInk.end_radius(t) * tendrils.tear_size
	tr.open_amount = tendrils.tear_open
	tr.open_time = tendrils.tear_open_time
	tr.parallax = 0.0
	tr.z_as_relative = false
	add_child(tr, false, INTERNAL_MODE_BACK)
	return tr


## The end tears' def: tear_def (or warp.tres), its halo off unless tear_halo (the halo shows the
## screen as it was at the first tear drawn, so it cut away tendrils drawn between them).
func _end_tear_def() -> TearDef:
	var d: TearDef = tendrils.tear_def if tendrils.tear_def != null else Tear.DEFAULT_DEF
	if tendrils.tear_halo or d.halo <= 0.0:
		return d
	if _tear_def == null:
		_tear_def = d.duplicate()
		_tear_def.halo = 0.0
	return _tear_def


## Ink seeping out where a tendril starts showing (the cutoff): an AmbientEffect on that shape, its
## Polygon2D a circle of the shape's radius.
func _seep(t: Dictionary) -> AmbientEffect:
	var e: AmbientEffect = AmbientEffect.new()
	e.name = "InkSeep"
	e.effect = tendrils.seep
	e.cap = tendrils.seep_cap
	e.hit_solids = false
	e.z_as_relative = false
	var poly: Polygon2D = Polygon2D.new()
	var rs: PackedFloat32Array = t.s.r
	var r: float = rs[CoreInk.cut_index(t, tendrils)]
	var circle: PackedVector2Array = PackedVector2Array()
	for k: int in 16:
		circle.append(Vector2.from_angle(TAU * k / 16.0) * r)
	poly.polygon = circle
	poly.visible = false
	e.add_child(poly)
	add_child(e, false, INTERNAL_MODE_BACK)
	return e


## The globe now: [centre, radius] in the world (none: the camera's middle, a third of the view).
func _globe_disc(c: Vector2, view_size: Vector2) -> Array:
	var g: Node = get_node_or_null(globe)
	if g is CoreGlobe:
		return (g as CoreGlobe).world_disc(c, view_size)
	return [c, view_size.y / 3.0]


## Where every tendril shows this frame: its drawers on the globe's middle, the shader told how far
## the camera is from its reference view (delta), faded by how far its anchor is round the loop,
## farther anchors drawn under nearer ones.
func _place_tendrils(c: Vector2, v: float, size: Vector2, looping: bool) -> void:
	drawn = 0
	if tendrils == null or _tends.is_empty():
		return
	var order: Array = []
	var since_big: float = _t - _big_t if _big_t > -1.0e8 else -1.0e9

	var reach: float = 400.0 + (pulse.sway + pulse.big_shift if pulse != null else 0.0)
	for t: Dictionary in _tends:
		var o: Vector2 = CoreInk.origin_at(t.spawn, c, size, looping, tendrils)
		var d: Vector2 = CoreInk.delta(t.spawn, c, o, t.a_rel, size, looping)
		var a: Vector2 = o + (t.a_rel as Vector2) + d
		var seen: float = CoreInk.stretch_alpha(d, tendrils, size if looping else Vector2.ZERO)
		var back: Node2D = t.back
		var front: Node2D = t.front
		# (shown from the second frame it's in range: its first frame drew with the shader's old delta,
		# flashing it unstretched for a frame)
		var show: bool = seen > 0.0 and t.get("was_seen", false)
		t.was_seen = seen > 0.0
		var bt: float = _t - float(t.broken_at) if t.has("broken_at") else -1.0
		if bt > tendrils.break_time:
			show = false  # (broken and faded: gone)
		back.visible = show
		front.visible = show
		(t.root as Node2D).visible = show
		for k: String in ["tip", "tear", "seep", "blob", "end_ink", "cut_blob"]:
			var n: Node2D = t.get(k)
			if n != null:
				n.visible = show
				n.process_mode = Node.PROCESS_MODE_INHERIT if show else Node.PROCESS_MODE_DISABLED
		if seen <= 0.0:
			continue
		t.delta = d
		t.origin = o
		for mat: ShaderMaterial in t.mats:
			mat.set_shader_parameter(&"delta", d)
			mat.set_shader_parameter(&"fade", seen)
			mat.set_shader_parameter(&"time", _t)
			mat.set_shader_parameter(&"big_since", since_big)
			mat.set_shader_parameter(&"break_t", bt)
		var tg: TendrilTarget = t.get("target")
		if tg != null:
			if tg.alive():
				tg.position = a
			if t.get("blob") != null:
				((t.blob as Node2D).material as ShaderMaterial).set_shader_parameter(&"hit_flash",
						tg.flash / 0.07 if tg.alive() else 0.0)
				# (a wave's tell swells it)
				(t.blob as Node2D).scale = Vector2.ONE * (1.0 + 0.35 * tg.tell if tg.alive() else 1.0)
		var drawers: Array[Node2D] = [t.root as Node2D, back, front]
		if t.get("tip") != null:
			drawers.append(t.tip as Node2D)
		for n: Node2D in drawers:
			n.position = o
			# (the shader moves the mesh, so tell the culling where it can reach)
			var box: Rect2 = n.get_meta(&"box")
			var moved: Rect2 = box.merge(Rect2(box.position + d * tendrils.front_parallax, box.size)).grow(reach + (tendrils.break_speed * tendrils.break_time * 1.4 if bt >= 0.0 else 0.0))
			RenderingServer.canvas_item_set_custom_rect(n.get_canvas_item(), true, moved)
		if t.get("tear") != null or t.get("end_ink") != null:
			var end: Vector2 = CoreInk.end_at(t, o, d, tendrils, pulse, _t, since_big)
			for k: String in ["tear", "end_ink"]:
				if t.get(k) != null:
					(t[k] as Node2D).position = end
		if t.get("blob") != null:
			(t.blob as Node2D).position = a
		if t.get("seep") != null or t.get("cut_blob") != null:
			var cut_at: Vector2 = CoreInk.shape_at(t, CoreInk.cut_index(t, tendrils), o, d, tendrils, pulse, _t, since_big)
			for k: String in ["seep", "cut_blob"]:
				if t.get(k) != null:
					(t[k] as Node2D).position = cut_at
		if bt >= 0.0:
			# (its blobs fly out with it and fade)
			var from: Vector2 = t.break_from
			var left: float = 1.0 - smoothstep(0.0, tendrils.break_time, bt)
			for k: String in ["blob", "cut_blob"]:
				if t.get(k) != null:
					var n: Node2D = t[k]
					n.position += break_offset(n.position, from, bt, tendrils)
					n.modulate.a = left
		if not show:
			continue
		order.append([c.distance_squared_to(a), t])
		drawn += 1
	order.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	# (behind the play layer, from the back: the faded starts, the cut veil, the rest of the back halves
	# with their seeping ink, then the veil)
	if _cut_veil != null:
		_cut_veil.z_index = Z_BEHIND - order.size() - 1
	for k: int in order.size():
		var t: Dictionary = order[k][1]
		(t.back as Node2D).z_index = Z_BEHIND - order.size() + k
		(t.root as Node2D).z_index = Z_BEHIND - order.size() * 2 - 1 + k
		# (each tendril's front, then its end's tear over it (its seeping ink with its back half), nearer
		# ones on top)
		if t.get("blob") != null:
			(t.blob as Node2D).z_index = Z_FRONT + k * 3
		(t.front as Node2D).z_index = Z_FRONT + k * 3 + 1
		if t.get("tip") != null:
			(t.tip as Node2D).z_index = Z_FRONT + k * 3 + 1
		for n: String in ["cut_blob", "seep"]:
			if t.get(n) != null:
				(t[n] as Node2D).z_index = (t.back as Node2D).z_index
		for n: String in ["tear", "end_ink"]:
			if t.get(n) != null:
				(t[n] as Node2D).z_index = Z_FRONT + k * 3 + 2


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
