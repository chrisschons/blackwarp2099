@tool
class_name CoreField
extends Node2D
## The planet core's generator (plans/planet-core.md): one node in the area that owns the seed and
## builds everything generated from it at load (and in the editor on any change): the landmarks
## (chunks of terrain sucked in from across time and space, PC1) and the tendrils (see-through
## tubes with black outlines and contour rings, reaching out of the far back, PC2). Same seed, same
## core.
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
## Tendrils as made (CoreTendrils.make) plus their rings: u, s, length, r (base radius per ring),
## pts (ring centres, x y depth), anchor.
var _tends: Array[Dictionary] = []
var _drawers: Dictionary = {}  ## depth band → its Node2D
var _bands: Dictionary = {}  ## depth band → what it draws this frame
var _t: float = 0.0  ## seconds playing (the colours' drift)
## Where the tendrils cross the play layer (CoreTendrils.crossings_of), and their shapes.
var _crossings: Array[Dictionary] = []
var _body: StaticBody2D  ## the crossings' collision (in game)
var _debug: Node2D  ## draws the crossings' outlines (always in the editor; F10 in debug builds)
## Debug builds: this key shows the crossings' collision outlines.
const DEBUG_KEY: Key = KEY_F10
var _big_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _big_wait: float = 0.0  ## seconds to the next big pulse
var _big_t: float = -1.0e9  ## when the last big pulse started (_t)
var _cross_frame: int = 0
## How long the last frame's placing took (µs; for keeping an eye on the cost).
var place_usec: int = 0
var move_usec: int = 0  ## and the tendrils' motion (sway, pulse, crossings)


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
	_bands.clear()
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
		var t0: int = Time.get_ticks_usec()
		_move_tendrils(delta)
		move_usec = Time.get_ticks_usec() - t0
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
	_place_tendrils(c, v, size, looping)
	if _debug != null and _debug.visible:
		_debug.queue_redraw()


# ---------------- crossings: solid where tendrils pass the play layer (PC3) ----------------

## Works out the crossings from the tendrils as they are now and hands their shapes to the area's
## solids (moving shapes: Solids.set_live) and a physics body. Shapes near an edge go in again
## shifted round the loop, so the player and shots hit them from either side of the seam.
func _make_crossings() -> void:
	_crossings.clear()
	if tendrils == null:
		_apply_crossings()
		return
	for t: Dictionary in _tends:
		for c: Dictionary in CoreTendrils.crossings_of(t, tendrils, _crossing_swell(t)):
			c.poly = CoreTendrils.crossing_polygon(c, tendrils.crossing_points)
			_crossings.append(c)
	_apply_crossings()


## The crossings' shapes with their copies round the loop (any copy that reaches into the area,
## with room for the player).
func crossing_shapes() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var size: Vector2 = _loop_size()
	var looping: bool = _area != null and _area.loop
	var room: Rect2 = Rect2(Vector2.ZERO, size).grow(80.0)
	for c: Dictionary in _crossings:
		var poly: PackedVector2Array = c.poly
		if not looping:
			out.append(poly)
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
					var moved: PackedVector2Array = poly.duplicate()
					for k: int in moved.size():
						moved[k] += shift
					out.append(moved)
	return out


func _apply_crossings() -> void:
	if _debug != null:
		_debug.queue_redraw()
	if Engine.is_editor_hint() or _area == null:
		return
	var shapes: Array[PackedVector2Array] = crossing_shapes()
	_area.solids.set_live(shapes)
	if _body == null:
		_body = StaticBody2D.new()
		_body.name = "CrossingBody"
		add_child(_body, false, INTERNAL_MODE_BACK)
	var have: Array[Node] = _body.get_children()
	for k: int in maxi(have.size(), shapes.size()):
		if k >= shapes.size():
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
		(cs.shape as ConvexPolygonShape2D).points = shapes[k]  # (an ellipse is convex: no decomposing)


func _make_debug() -> void:
	_debug = Node2D.new()
	_debug.name = "CrossingDebug"
	_debug.z_as_relative = false
	_debug.z_index = RenderingServer.CANVAS_ITEM_Z_MAX - 2
	_debug.visible = Engine.is_editor_hint()
	_debug.draw.connect(func() -> void:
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
			_debug.draw_polyline(pts, Color(0.3, 1.0, 0.5, 0.95), w))
	add_child(_debug, false, INTERNAL_MODE_BACK)


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not OS.is_debug_build():
		return
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == DEBUG_KEY and _debug != null:
		_debug.visible = not _debug.visible


# ---------------- tendrils (PC2) ----------------

func _make_tendrils() -> void:
	_tends.clear()
	if tendrils == null:
		return
	var made: Array[Dictionary] = CoreTendrils.make(seed, tendrils, _loop_size())
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([seed, "sway"])
	for t: Dictionary in made:
		t.anchor = CoreTendrils.anchor_of(t.ctrl) if t.parent < 0 else made[t.parent].anchor
		_bound(t)
		_prepare_motion(t, made, rng)
		_tends.append(t)
	_big_rng.seed = hash([seed, "big"])
	_big_wait = pulse.next_big(_big_rng) if pulse != null else 0.0
	_make_crossings()


## A tendril's bounds for the off-screen test: its rings' world rect grown by the biggest radius,
## and its depth range.
static func _bound(t: Dictionary) -> void:
	var pts: PackedVector3Array = t.pts
	var rect: Rect2 = Rect2(Vector2(pts[0].x, pts[0].y), Vector2.ZERO)
	var dmin: float = pts[0].z
	var dmax: float = pts[0].z
	var rmax: float = 0.0
	for i: int in pts.size():
		rect = rect.expand(Vector2(pts[i].x, pts[i].y))
		dmin = minf(dmin, pts[i].z)
		dmax = maxf(dmax, pts[i].z)
		rmax = maxf(rmax, (t.r as PackedFloat32Array)[i])
	t.rect = rect.grow(rmax * 1.5)  # (room for a pulse's swell)
	t.depths = Vector2(dmin, dmax)


## Whether a tendril (moved by `off`) can show in `view`: its rect projected at its nearest and
## farthest scale (every ring lies between the two, the projection being a blend of them).
static func _may_show(t: Dictionary, off: Vector2, c: Vector2, v: float, view: Rect2, max_scale: float) -> bool:
	var rect: Rect2 = t.rect
	rect.position += off
	var k0: float = minf(scale_at(t.depths.x, v), max_scale)
	var k1: float = minf(scale_at(t.depths.y, v), max_scale)
	var a: Rect2 = Rect2(project(rect.position, c, k0), rect.size * k0)
	var b: Rect2 = Rect2(project(rect.position, c, k1), rect.size * k1)
	return view.intersects(a.merge(b))


static func _ring_points(ctrl: PackedVector3Array, us: PackedFloat32Array) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	out.resize(us.size())
	for i: int in us.size():
		out[i] = CoreTendrils.curve_at(ctrl, us[i])
	return out


## The depth fade for the tendrils: { far (colour), far_amount, front (colour), front_amount }.
## The area's haze colour and strength, reached at the tendrils' fade depth instead of -1000 (they
## run much deeper than layers do); in front, the area's foreground fade as for layers.
func _fade() -> Dictionary:
	var air: AtmosphereDef = _area.air() if _area != null else AtmosphereDef.new()
	var far: Dictionary = air.look(-1.0e9)
	var front: Dictionary = air.look(AtmosphereDef.FRONT_FULL)
	return { "far": far.color, "far_amount": far.amount, "front": front.color, "front_amount": front.amount }


## How much of the fade colour at `depth` (and which colour).
static func fade_at(depth: float, fade: Dictionary, fade_depth: float) -> Array:
	if depth < 0.0:
		return [fade.far, float(fade.far_amount) * clampf(depth / minf(fade_depth, -1.0), 0.0, 1.0)]
	return [fade.front, float(fade.front_amount) * clampf(depth / AtmosphereDef.FRONT_FULL, 0.0, 1.0)]


func _band_drawer(b: int) -> Node2D:
	if _drawers.has(b):
		return _drawers[b]
	var d: Node2D = Node2D.new()
	d.name = "Band%d" % b
	d.z_as_relative = false
	d.z_index = z_for((b + 0.5) * tendrils.band)
	d.draw.connect(_draw_band.bind(b))
	add_child(d, false, INTERNAL_MODE_BACK)
	_drawers[b] = d
	return d


func _place_tendrils(c: Vector2, v: float, size: Vector2, looping: bool) -> void:
	for b: int in _bands:
		(_bands[b] as Dictionary).clear()
	if tendrils == null or _tends.is_empty():
		for b: int in _drawers:
			(_drawers[b] as Node2D).queue_redraw()
		return
	var def: TendrilDef = tendrils
	var vp_h: float = 1080.0 if Engine.is_editor_hint() or not is_inside_tree() else get_viewport().get_visible_rect().size.y
	var px: float = v / vp_h  # world px per screen px
	var half: Vector2 = Vector2(v * 16.0 / 9.0, v) * 0.5
	if not Engine.is_editor_hint() and is_inside_tree():
		var vs: Vector2 = get_viewport().get_visible_rect().size
		half = Vector2(v * vs.x / vs.y, v) * 0.5
	var view: Rect2 = Rect2(c - half, half * 2.0).grow(px * 40.0)
	var fade: Dictionary = _fade()
	var fdepth: float = def.fade_depth if def.fade_depth < 0.0 else def.root_depth
	var fd: float = minf(fdepth, -1.0)
	var far_c: Color = fade.far
	var far_a: float = fade.far_amount
	var front_c: Color = fade.front
	var front_a: float = fade.front_amount
	var cam_d: float = v / DepthLayer.VIEW_PER_Z
	var zpar: float = (EDITOR_PARALLAX if Engine.is_editor_hint() else Tune.parallax) / DepthLayer.DEPTH_PER_Z
	# Tubes coming past the camera dissolve before their open front end (or the max_scale cut).
	var near_to: float = minf(def.max_scale, scale_at(def.front_depth, v) * 0.97)
	var near_from: float = lerpf(1.0, near_to, 0.35)
	var hot: Color = pulse.hot if pulse != null else Color.WHITE
	var fd_root: float = minf(def.root_depth, -1.0)
	var gd: Array = _globe_disc(c, half * 2.0)
	var g_at: Vector2 = gd[0]
	var g_r: float = gd[1]
	# Project every ring, then cut the tube into segments by depth band.
	var segs: Dictionary = {}  # band → Array of [depth, tendril, ring]
	var proj: Array = []  # per tendril: [screen points, screen radii, valid, normals, colours]
	for ti: int in _tends.size():
		var t: Dictionary = _tends[ti]
		var pts: PackedVector3Array = t.pts
		var n: int = pts.size()
		var off: Vector2 = (Area.nearest_copy(t.anchor, c, size) - (t.anchor as Vector2)) if looping else Vector2.ZERO
		var seen: float = CoreTendrils.loop_alpha((t.anchor as Vector2) + off - c, size, def.loop_fade) if looping else 1.0
		if seen <= 0.0:
			proj.append(null)
			continue
		var root_at: Vector2 = g_at + (t.root_off as Vector2) * g_r * def.root_area
		var sp: PackedVector2Array = PackedVector2Array()
		var sr: PackedFloat32Array = PackedFloat32Array()
		var ok: PackedByteArray = PackedByteArray()
		var col: PackedColorArray = PackedColorArray()
		var lcol: PackedColorArray = PackedColorArray()
		sp.resize(n)
		sr.resize(n)
		ok.resize(n)
		col.resize(n)
		lcol.resize(n)
		var base: Color = def.color_at(float(t.hue) + _t * def.drift / 60.0)
		var radii: PackedFloat32Array = t.r
		var swells: PackedFloat32Array = t.swell
		var heats: PackedFloat32Array = t.heat
		for i: int in n:
			var p: Vector3 = pts[i]
			var k: float = cam_d / maxf(cam_d - p.z * zpar, 1.0)  # (scale_at, inlined)
			ok[i] = 1 if k > 0.0 and k <= def.max_scale else 0
			sp[i] = c + (Vector2(p.x, p.y) + off - c) * k
			if p.z < 0.0:  # (the deep part drawn toward the globe)
				sp[i] = sp[i].lerp(root_at, CoreTendrils.pull_at(p.z, def.root_depth, def.pull, def.pull_power))
			sr[i] = radii[i] * swells[i] * k
			var fc: Color = far_c
			var fa: float = far_a * clampf(p.z / fd, 0.0, 1.0)
			if p.z > 0.0:
				fc = front_c
				fa = front_a * clampf(p.z / AtmosphereDef.FRONT_FULL, 0.0, 1.0)
			var tint: Color = base.lerp(hot, heats[i]).lerp(fc, fa)
			tint.a = (1.0 - smoothstep(near_from, near_to, k)) * seen  # (near_alpha, inlined)
			if p.z < 0.0:  # (the root end melts into the globe)
				tint.a *= 1.0 - smoothstep(def.root_fade, 1.0, p.z / fd_root)
			col[i] = tint
			lcol[i] = line_color(tint, clampf(p.z / fd, 0.0, 1.0))
		var nrm: PackedVector2Array = PackedVector2Array()
		nrm.resize(n)
		for i: int in n:
			var a: Vector2 = sp[maxi(0, i - 1)]
			var b2: Vector2 = sp[mini(n - 1, i + 1)]
			var dd: Vector2 = b2 - a
			nrm[i] = dd.normalized().orthogonal() if dd.length_squared() > 0.0001 else Vector2.UP
		proj.append([sp, sr, ok, nrm, col, lcol])
		for i: int in n - 1:
			if ok[i] == 0 or ok[i + 1] == 0:
				continue
			var box: Rect2 = Rect2(sp[i], Vector2.ZERO).expand(sp[i + 1]).grow(maxf(sr[i], sr[i + 1]))
			if not view.intersects(box):
				continue
			var dm: float = (pts[i].z + pts[i + 1].z) * 0.5
			var band: int = floori(dm / def.band)
			if not segs.has(band):
				segs[band] = []
			(segs[band] as Array).append([dm, ti, i])
	for band: int in segs:
		var list: Array = segs[band]
		list.sort_custom(func(a: Array, b2: Array) -> bool: return a[0] < b2[0])
		_bands[band] = _band_geometry(list, proj, px, def)
		_band_drawer(band)
	for b: int in _drawers:
		(_drawers[b] as Node2D).queue_redraw()


## The globe now: [centre, radius] in the world (none: the camera's middle, a third of the view).
func _globe_disc(c: Vector2, view_size: Vector2) -> Array:
	var g: Node = get_node_or_null(globe)
	if g is CoreGlobe:
		return (g as CoreGlobe).world_disc(c, view_size)
	return [c, view_size.y / 3.0]


## What a band draws: the bodies (triangles), the outlines, the rings' near and far halves, in the
## order of `list` (back to front).
func _band_geometry(list: Array, proj: Array, px: float, def: TendrilDef) -> Dictionary:
	var pts: PackedVector2Array = PackedVector2Array()
	var cols: PackedColorArray = PackedColorArray()
	var idx: PackedInt32Array = PackedInt32Array()
	var lines: PackedVector2Array = PackedVector2Array()
	var line_cols: PackedColorArray = PackedColorArray()
	var near: PackedVector2Array = PackedVector2Array()
	var near_cols: PackedColorArray = PackedColorArray()
	var far: PackedVector2Array = PackedVector2Array()
	var far_cols: PackedColorArray = PackedColorArray()
	var ring_w: float = def.ring_width * px
	var dw: float = CoreTendrils.depth_world()
	var min_r: float = px * 2.5
	var close: float = px * px * 36.0
	for e: Array in list:
		var ti: int = e[1]
		var i: int = e[2]
		var t: Dictionary = _tends[ti]
		var pr: Array = proj[ti]
		var sp: PackedVector2Array = pr[0]
		var sr: PackedFloat32Array = pr[1]
		var nrm: PackedVector2Array = pr[3]
		var col: PackedColorArray = pr[4]
		var lcol: PackedColorArray = pr[5]
		var a: Vector2 = sp[i]
		var b: Vector2 = sp[i + 1]
		var ca: Color = col[i]
		ca.a *= def.body_alpha
		var cb: Color = col[i + 1]
		cb.a *= def.body_alpha
		var a1: Vector2 = a + nrm[i] * sr[i]
		var a2: Vector2 = a - nrm[i] * sr[i]
		var b1: Vector2 = b + nrm[i + 1] * sr[i + 1]
		var b2: Vector2 = b - nrm[i + 1] * sr[i + 1]
		var base: int = pts.size()
		pts.append(a1)
		pts.append(b1)
		pts.append(b2)
		pts.append(a2)
		cols.append(ca)
		cols.append(cb)
		cols.append(cb)
		cols.append(ca)
		idx.append(base)
		idx.append(base + 1)
		idx.append(base + 2)
		idx.append(base)
		idx.append(base + 2)
		idx.append(base + 3)
		lines.append(a1)
		lines.append(b1)
		lines.append(a2)
		lines.append(b2)
		line_cols.append(lcol[i])
		line_cols.append(lcol[i])
		if sr[i] > min_r and (i == 0 or i % 2 == 0 or sp[i].distance_squared_to(sp[i - 1]) > close):
			_add_ring(t.pts, sp, sr, lcol, i, dw, ring_w, def.back_rings, near, near_cols, far, far_cols, def.circles)
		var last: int = sp.size() - 1
		if i + 1 == last:
			_add_ring(t.pts, sp, sr, lcol, last, dw, ring_w, def.back_rings, near, near_cols, far, far_cols, def.circles)
			if t.knob:
				_add_cap(pts, cols, idx, lines, line_cols, b, sr[last],
					(b - a).normalized() if a.distance_squared_to(b) > 0.0001 else Vector2.RIGHT, cb, lcol[last])
	return { "pts": pts, "cols": cols, "idx": idx, "lines": lines, "line_cols": line_cols, "near": near,
		"near_cols": near_cols, "far": far, "far_cols": far_cols, "outline": def.outline * px, "ring": ring_w }


## A tube coming past the camera fades out as it grows on screen (from `from` to `to`, the scale of
## its front end), so it dissolves instead of ending in a hard cut.
static func near_alpha(k: float, from: float, to: float) -> float:
	return 1.0 - smoothstep(from, to, k)


## The outline's colour: black, fading toward the body's (faded) colour as the tube fades into the
## haze (so far ones end up almost outline-free; `far` is the share of the fade there), at the
## body's alpha.
static func line_color(body: Color, far: float) -> Color:
	var c: Color = Color.BLACK.lerp(body, far * 0.85)
	c.a = body.a
	return c


## Ring i as seen: its near half into `near`, its far half (faint) into `far`, as line segments.
static func _add_ring(pts3: PackedVector3Array, sp: PackedVector2Array, sr: PackedFloat32Array, lcol: PackedColorArray,
		i: int, dw: float, ring_w: float, back: float, near: PackedVector2Array, near_cols: PackedColorArray,
		far: PackedVector2Array, far_cols: PackedColorArray, circles: bool = true) -> void:
	var n: int = sp.size()
	var p0: Vector3 = pts3[maxi(0, i - 1)]
	var p1: Vector3 = pts3[mini(n - 1, i + 1)]
	var tan3: Vector3 = Vector3(p1.x - p0.x, p1.y - p0.y, (p1.z - p0.z) * dw)
	var dd: Vector2 = sp[mini(n - 1, i + 1)] - sp[maxi(0, i - 1)]
	var dir: Vector2 = dd.normalized() if dd.length_squared() > 0.0001 else Vector2.RIGHT
	var axes: Vector2 = Vector2(sr[i], sr[i]) if circles else CoreTendrils.ring_axes(tan3, sr[i])
	var side: float = CoreTendrils.near_side(tan3)
	var steps: int = clampi(int(axes.x / maxf(1.0, ring_w) * 0.25), 4, 12)
	var c: Vector2 = sp[i]
	var across: Vector2 = dir.orthogonal() * axes.x
	var along: Vector2 = dir * axes.y
	var a0: float = 0.0 if side > 0.0 else PI
	var lc: Color = lcol[i]
	var prev: Vector2 = c + across * cos(a0) + along * sin(a0)
	for k: int in range(1, steps + 1):
		var a: float = a0 + PI * float(k) / steps
		var q: Vector2 = c + across * cos(a) + along * sin(a)
		near.append(prev)
		near.append(q)
		near_cols.append(lc)
		prev = q
	if circles:  # (a plain circle: both halves alike)
		back = 1.0
	if back > 0.0 and axes.x > ring_w * 6.0:
		var fc: Color = lc
		fc.a *= back
		for k: int in range(1, steps + 1):
			var a: float = a0 + PI + PI * float(k) / steps
			var q: Vector2 = c + across * cos(a) + along * sin(a)
			far.append(prev)
			far.append(q)
			far_cols.append(fc)
			prev = q


## A knob's rounded end: a disc in the body colour and an outline round its outer half.
static func _add_cap(pts: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array, lines: PackedVector2Array,
		line_cols: PackedColorArray, c: Vector2, r: float, dir: Vector2, body: Color, line: Color) -> void:
	var arc: PackedVector2Array = CoreTendrils.ellipse_arc(c, Vector2(r, r), dir, 0.0, TAU, 18)
	var base: int = pts.size()
	pts.append(c)
	cols.append(body)
	var m: int = arc.size() - 1
	for k: int in m:
		pts.append(arc[k])
		cols.append(body)
	for k: int in m:
		idx.append(base)
		idx.append(base + 1 + k)
		idx.append(base + 1 + (k + 1) % m)
	for k: int in 9:  # the outer half (arc points 0..9 run from one side round the end)
		lines.append(arc[k])
		lines.append(arc[k + 1])
		line_cols.append(line)



func _draw_band(b: int) -> void:
	var g: Dictionary = _bands.get(b, {})
	if g.is_empty():
		return
	var d: Node2D = _drawers[b]
	if not g.idx.is_empty():
		RenderingServer.canvas_item_add_triangle_array(d.get_canvas_item(), g.idx, g.pts, g.cols)
	if not g.far.is_empty():
		d.draw_multiline_colors(g.far, g.far_cols, g.ring)
	if not g.lines.is_empty():
		d.draw_multiline_colors(g.lines, g.line_cols, g.outline)
	if not g.near.is_empty():
		d.draw_multiline_colors(g.near, g.near_cols, g.ring)


# ---------------- slow motion and the pulse (PC4) ----------------

## What a tendril needs to move: its resting control points, each one's sway phases and how far out
## it is, its kick direction (outward, along its reach), where it starts along the pulse (a lump
## carries on from its tendril's end) and still swell / heat.
func _prepare_motion(t: Dictionary, made: Array[Dictionary], rng: RandomNumberGenerator) -> void:
	var ctrl: PackedVector3Array = t.ctrl
	t.ctrl0 = ctrl.duplicate()
	var real: int = ctrl.size() - 2
	var ph: PackedVector2Array = PackedVector2Array()
	var w: PackedFloat32Array = PackedFloat32Array()
	for j: int in real:
		ph.append(Vector2(rng.randf() * TAU, rng.randf() * TAU))
		w.append(float(j) / float(maxi(1, real - 1)))
	t.sway_ph = ph
	t.sway_w = w
	var a: Vector3 = ctrl[1]
	var b: Vector3 = ctrl[ctrl.size() - 2]
	var d: Vector2 = Vector2(b.x - a.x, b.y - a.y)
	t.kick_dir = d.normalized().rotated(rng.randf_range(-0.6, 0.6)) if d.length_squared() > 1.0 else Vector2.RIGHT
	t.s_off = float(made[t.parent].length) if t.parent >= 0 else 0.0
	t.root_off = Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) if t.parent < 0 else made[t.parent].root_off
	var us: PackedFloat32Array = t.u
	var seg: PackedInt32Array = PackedInt32Array()
	var tt: PackedFloat32Array = PackedFloat32Array()
	var segs: int = ctrl.size() - 3
	for u: float in us:
		var i: int = clampi(int(floorf(u)), 0, segs - 1)
		seg.append(i)
		tt.append(clampf(u - i, 0.0, 1.0))
	t.seg = seg
	t.tt = tt
	var n: int = (t.pts as PackedVector3Array).size()
	var ones: PackedFloat32Array = PackedFloat32Array()
	var zeros: PackedFloat32Array = PackedFloat32Array()
	ones.resize(n)
	ones.fill(1.0)
	zeros.resize(n)
	t.swell = ones
	t.heat = zeros
	t.rect = (t.rect as Rect2).grow(pulse.sway + pulse.big_shift if pulse != null else 0.0)


## Each frame while playing: the control points sway (and kick on a big pulse), the rings follow
## the moved curve, the waves set each ring's swell and heat, and the crossings follow.
func _move_tendrils(delta: float) -> void:
	if pulse == null or _tends.is_empty():
		return
	_big_wait -= delta
	if _big_wait <= 0.0:
		_big_wait = pulse.next_big(_big_rng)
		_big_t = _t
		big_pulse.emit()
	var since: float = _t - _big_t
	var cv: Array = camera_now()
	var c: Vector2 = cv[0]
	var v: float = cv[1]
	var size: Vector2 = _loop_size()
	var looping: bool = _area != null and _area.loop
	var view: Rect2 = Rect2(c - Vector2(v, v), Vector2(v, v) * 2.0)  # (generous: about a screen round it)
	_cross_frame += 1
	# The waves, worked out once a frame: bump(s) = (0.5 + 0.5 cos(TAU (s - t speed) / spacing))^sharpness.
	var wave_k: float = TAU / pulse.pulse_spacing
	var wave_shift: float = _t * pulse.pulse_speed
	var big_on: bool = since * pulse.big_speed < 30000.0 + pulse.big_width * 4.0
	var big_front: float = since * pulse.big_speed
	var big_inv: float = 1.0 / pulse.big_width
	var tip_off: Dictionary = {}  # tendril → its far end's offset (its lumps ride on it)
	for ti: int in _tends.size():
		var t: Dictionary = _tends[ti]
		var main: int = ti if t.parent < 0 else int(t.parent)
		# Off screen: every fourth frame (staggered) is enough; the lumps go with their tendril.
		if (_cross_frame + main) % 4 != 0:
			var off_now: Vector2 = (Area.nearest_copy(t.anchor, c, size) - (t.anchor as Vector2)) if looping else Vector2.ZERO
			if CoreTendrils.loop_alpha((t.anchor as Vector2) + off_now - c, size, tendrils.loop_fade) <= 0.0 if looping else not _may_show(t, off_now, c, v, view, tendrils.max_scale):
				if t.parent < 0:
					tip_off[ti] = t.get("tip_off", Vector2.ZERO)
				continue
		var c0: PackedVector3Array = t.ctrl0
		var real: int = c0.size() - 2
		var moved: PackedVector3Array = PackedVector3Array()
		moved.resize(real)
		var ph: PackedVector2Array = t.sway_ph
		var w: PackedFloat32Array = t.sway_w
		var base_off: Vector2 = tip_off.get(int(t.parent), Vector2.ZERO)
		var last_off: Vector2 = Vector2.ZERO
		for j: int in real:
			var off: Vector2 = base_off + pulse.sway_at(w[j] if t.parent < 0 else 0.3 * w[j], _t, ph[j])
			if t.parent < 0 and pulse.big_shift > 0.0:  # the kick reaches each point as the wave does
				var reach_s: float = float(t.length) * w[j]
				off += t.kick_dir * pulse.big_shift * w[j] * pulse.kick(since - reach_s / maxf(1.0, pulse.big_speed))
			var p: Vector3 = c0[j + 1]
			moved[j] = Vector3(p.x + off.x, p.y + off.y, p.z)
			last_off = off
		if t.parent < 0:
			tip_off[ti] = last_off
			t.tip_off = last_off
		var ctrl: PackedVector3Array = CoreTendrils.with_phantoms(moved)
		t.ctrl = ctrl
		var pts: PackedVector3Array = t.pts
		var seg: PackedInt32Array = t.seg
		var tt: PackedFloat32Array = t.tt
		var ss: PackedFloat32Array = t.s
		var sw: PackedFloat32Array = t.swell
		var ht: PackedFloat32Array = t.heat
		var s_off: float = t.s_off
		for i: int in ss.size():
			var k: int = seg[i]
			pts[i] = ctrl[k + 1].cubic_interpolate(ctrl[k + 2], ctrl[k], ctrl[k + 3], tt[i])
			var s: float = ss[i] + s_off
			var b: float = pow(0.5 + 0.5 * cos((s - wave_shift) * wave_k), pulse.sharpness)
			if big_on:
				var d: float = (s - big_front) * big_inv
				if d > -4.0 and d < 4.0:
					b += exp(-d * d) * pulse.big_strength
			sw[i] = pulse.radius_scale(b)
			ht[i] = clampf(pulse.color * b, 0.0, 1.0)
		t.pts = pts
		t.swell = sw
		t.heat = ht
	if _cross_frame % 2 == 0:  # (every other frame is plenty for something this slow)
		_make_crossings()


## A tendril's swell where it may cross the play layer: capped (max_crossing_swell), so a pulse
## can't trap the player.
func _crossing_swell(t: Dictionary) -> PackedFloat32Array:
	var sw: PackedFloat32Array = t.get("swell", PackedFloat32Array())
	if sw.is_empty() or pulse == null:
		return sw
	var out: PackedFloat32Array = sw.duplicate()
	for i: int in out.size():
		out[i] = minf(out[i], 1.0 + pulse.max_crossing_swell)
	return out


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
