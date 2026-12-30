@tool
class_name Area
extends Node2D
## A level. Origin is the top-left corner; the player and camera stay inside `size`.
##
## Its pieces: DepthLayers (shapes and decor at a depth, scaled about the camera each frame),
## AreaShapes (solid ones become collision at load), a Backdrop, Entrances and Exits, ZoomZones,
## enemies, and the play kit (game/play.tscn: Combat, the player, shots, effects, camera, HUD).
## A tool script (so the world editor can read rooms in the editor), but it only does anything
## while playing.

## The black outline on play-layer shapes, in screen pixels.
const OUTLINE_PX: float = 3.0

## The room's id (as in content/world.tres and in exits' `to`).
@export var id: StringName
## Its name in pickers (the JS scene's name).
@export var title: String = ""
## The entrance (its id) you arrive at when nothing names one: a new game here, an exit with no
## entrance set, or one naming an entrance that's gone. Empty: the first. Set in the World tab.
@export var default_entrance: StringName
## World size of the room (drawn as its bounds in the editor).
@export var size: Vector2 = Vector2(2400, 1400):
	set(v):
		size = v
		if _bounds != null:
			_bounds.queue_redraw()
## View height in world units (540 = the old normal camera).
@export var view: float = 540.0
## A room: the camera stays fixed on the area's centre at `view` and doesn't follow (zoom zones
## don't apply). Make `size` one screen: view × 16/9 wide, view high (540 → 960 × 540).
@export var lock_camera: bool = false
## Show the HUD in this room (the playground turns it off).
@export var show_hud: bool = true
## The air: its layers fade toward the background colour behind and the foreground colour in
## front. Empty: a subtle default. Changes show on the layers in the editor straight away.
## This is the area's **day**: with `time` live or held, the day cycle (content/day_cycle.tres)
## lays dusk and night over it as the hours pass.
@export var atmosphere: AtmosphereDef:
	set(v):
		if atmosphere != null and atmosphere.changed.is_connected(apply_air):
			atmosphere.changed.disconnect(apply_air)
		atmosphere = v
		if atmosphere != null and Engine.is_editor_hint():
			atmosphere.changed.connect(apply_air)
		apply_air()
## Live: follows the world clock as you play. Held (towns): the time you arrived; the clock pauses
## while you're here. Fixed: `atmosphere` as it is, whatever the time. Depth (the underground): the
## look set at heights (Depth > depth_keys), blended by the player's height, whatever the time. The
## editor shows live and held areas at the cycle's preview hour, depth areas at `depth_preview`.
@export var time: TimeMode = TimeMode.LIVE:
	set(v):
		time = v
		apply_air()
## Music while in this room (`content/music/*.tres`). Empty: the general game music.
@export var music: MusicDef
## What the room allows. Normal: everything. Peaceful: no primaries or specials (every Beast attack is
## fine) and no enemies (placed ones don't appear, waves don't run). Set in the World tab.
@export var category: Category = Category.NORMAL
## Blasts and shots knock debris (rock chips) off the terrain here. Off: none (space, say).
@export var debris: bool = true
## The area loops both ways (plans/planet-core.md PC1): fly off the right and you come back on the
## left, the same for top and bottom, with no seam. The camera doesn't stop at the edges; pieces in
## the `loops` group and shapes on layers off 0 show at their copy nearest the camera.
@export var loop: bool = false:
	set(v):
		loop = v
		if _bounds != null:
			_bounds.queue_redraw()
## The steady pull on things that fall (effects, debris, lobbed shots, hanging chains; never the
## player), in px/s² for something with today's normal gravity (NORMAL_GRAVITY). Default: straight
## down at the normal strength, as before.
@export var gravity: Vector2 = Vector2(0.0, NORMAL_GRAVITY)

@export_group("Wind")
## Which way the wind blows (degrees: 0 right, 90 down, -90 up) and how hard (px/s). Effects take
## it by their layers' `wind`; later grass, cloth and vines read `wind_at`.
@export_range(-180, 180, 1, "suffix:°") var wind_direction: float = 0.0
@export_range(0, 1000, 1, "suffix:px/s") var wind_strength: float = 0.0
## Gusts on top: how much they add or take away (0: steady wind), how big one is in the world, and
## how fast they travel across the area (downwind).
@export_range(0, 1, 0.01) var gust_strength: float = 0.0
@export_range(20, 5000, 10, "suffix:px") var gust_scale: float = 600.0
@export_range(0, 2000, 10, "suffix:px/s") var gust_speed: float = 200.0
@export_group("Weather")
## How much of the world's weather reaches here (WorldWeather): 1 outdoors, 0 for rooms and
## underground, in between for somewhere sheltered.
@export_range(0, 1, 0.01) var rain_exposure: float = 1.0
## World: the world's weather. Fixed: always `override_weather` at `override_rain` (a story beat,
## a place where it always rains). Dry: never rains here.
@export var weather_override: WeatherOverride = WeatherOverride.WORLD
@export var override_weather: WeatherDef
@export_range(0, 1, 0.01) var override_rain: float = 0.6
@export_group("Depth")
## With `time` Depth: the looks at heights (world y in the area), each the area's own atmosphere
## or an overlay on it (content/atmospheres/cave.tres, deep.tres). Between keys they blend.
@export var depth_keys: Array[DepthKey] = []:
	set(v):
		depth_keys = v
		apply_air()
## Whose height picks the look: the player's, or the middle of the camera's view.
@export var depth_follow: DepthFollow = DepthFollow.PLAYER
## How fast the look follows that height (seconds to get most of the way; 0: at once).
@export_range(0, 10, 0.05, "suffix:s") var depth_ease: float = 1.2
## The height the editor shows the look at.
@export var depth_preview: float = 0.0:
	set(v):
		depth_preview = v
		apply_air()
@export_group("")

## The player wrapped round a looping area by `step` (world px, a multiple of `size` per axis):
## the camera, shots, effects and trails shift by the same step in the same frame, so nothing jumps.
signal looped(step: Vector2)

enum Category { NORMAL, PEACEFUL }
## The group of pieces that show at their copy nearest the camera in a looping area.
const LOOPS: StringName = &"loops"
## Nodes in this group get loop_shift(step) when the player wraps (things that keep world-space
## positions of their own: rig chains, afterimages).
const LOOP_SHIFT: StringName = &"loop_shift"
## The gravity everything was tuned at (rig.gd's GRAVITY): a def's gravity g means a pull of
## g × gravity / NORMAL_GRAVITY here.
const NORMAL_GRAVITY: float = 900.0
## The area being played (the last one to start; null in the editor and between areas).
static var _live: Area
enum WeatherOverride { WORLD, FIXED, DRY }
enum TimeMode { LIVE, HELD, FIXED, DEPTH }
enum DepthFollow { PLAYER, CAMERA }
## Depth areas: the look is redrawn when the blend between two keys moves this much.
const DEPTH_STEP: float = 0.01
## The clock moves this many hours before the look is redrawn.
const TIME_STEP: float = 0.01

## Every solid polygon (StaticBody2D collision and solid AreaShapes), in world space.
var solids: Solids = Solids.new()
## Its bodies of water (each Water adds itself while it's in the area). See water_at.
var waters: Array[Water] = []
## Its waterfalls (each adds itself while playing; shots crossing one splash: Waterfall.shot_through).
var falls: Array[Waterfall] = []
var _layers: Array[DepthLayer] = []
var _outlined: Dictionary = {}  ## DepthLayer → Array[AreaShape] with outlines
## The air: a zone's eases in over AIR_EASE seconds while the player is inside it.
const AIR_EASE: float = 0.6
var _air_zone: ZoomZone
var _air_k: float = 0.0
var _air_drawn: Array = [null, -1.0, -1.0, -1.0]  ## the zone, k, rain haze and darkness last put on the layers
## The rain's haze in use (RainLook.haze_add, in steps of HAZE_STEP).
var _haze_drawn: float = 0.0
## The rain's darkness in use (RainLook.darkness, in steps of HAZE_STEP).
var _dark_drawn: float = 0.0
## The rain haze moves this much before the look is redrawn.
const HAZE_STEP: float = 0.01
var _default_air: AtmosphereDef
var _air_queued: bool = false
var _air_mats: Dictionary = {}  ## layer (DepthLayer, Parallax2D or Backdrop) → its ShaderMaterial
## The play layer's light (depth 0: the light step, no haze), on every play root (play_roots()).
var _play_mat: ShaderMaterial
var _play_roots: Dictionary = {}  ## CanvasItem → true
## Nodes in this group skip the light step, with their children (shots, effects, lamps). In a
## depth layer they keep its haze.
const GLOW: StringName = AtmosphereDef.GLOW
var _glow_mats: Dictionary = {}  ## depth layer → [haze-only ShaderMaterial, Array of its glow nodes]
var _masked: Dictionary = {}  ## item with a glow mask (AtmosphereDef.is_masked) → its depth
var _looks: Dictionary = {}  ## materials fed a layer's look (track_look) → their depth
var _time_air: AtmosphereDef  ## the day cycle's look at _time_hour (live and held areas)
var _time_hour: float = -1.0
var _depth_air: AtmosphereDef  ## depth areas: the look at _depth_y (null: make it again)
var _depth_y: float = NAN  ## the height the look follows, eased (NAN: not yet)
var _depth_drawn: Array = [-1, -1, -1.0]  ## the keys and blend _depth_air was made for
var _glow_now: float = 0.0
var _loop_homes: Dictionary = {}  ## looping area: node → its home position (and its centre offset)
## Editor only: draws the room's bounds over everything (not saved: it has no owner).
var _bounds: Node2D

const BOUNDS_COLOR: Color = Color(1.0, 0.35, 0.75, 0.9)
const HORIZON_COLOR: Color = Color(0.35, 0.75, 1.0, 0.9)


func _ready() -> void:
	if Engine.is_editor_hint():
		set_process(false)
		_add_bounds()
		var cyc: DayCycleDef = DayCycleDef.main()
		if cyc != null and not cyc.changed.is_connected(apply_air):
			cyc.changed.connect(apply_air)
		apply_air()
		return
	if time == TimeMode.HELD:
		WorldTime.hold(self)
	_live = self
	process_priority = 1000  # after the camera has moved this frame
	for body: Node in find_children("*", "StaticBody2D"):
		for shape: Node in body.find_children("*", "CollisionPolygon2D"):
			var cp: CollisionPolygon2D = shape
			solids.add(cp.global_transform * cp.polygon)
	_build_collision()
	if loop:
		solids.wrap = size
	solids.bake(size)
	apply_air()
	_ensure_rain()
	get_tree().node_added.connect(_on_node_added)
	for n: Node in find_children("*", "DepthLayer"):
		var l: DepthLayer = n
		_layers.append(l)
		var lines: Array[AreaShape] = []
		for s: Node in l.get_children():
			if s is AreaShape and (s as AreaShape).outlined:
				lines.append(s)
		if not lines.is_empty():
			_outlined[l] = lines
	_place_player()
	Sfx.music(music)
	_process(0.0)


## Editor only: an outline of (0, 0)–size on top of the room's layers, with the size at the corner.
## Redraws the bounds and the horizon line (editor).
func redraw_bounds() -> void:
	if _bounds != null:
		_bounds.queue_redraw()


func _add_bounds() -> void:
	_bounds = Node2D.new()
	_bounds.name = "_Bounds"
	_bounds.z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	_bounds.draw.connect(func() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if loop:  # a loop: dashed edges, nothing stops you there
			var c: PackedVector2Array = [r.position, Vector2(r.end.x, 0.0), r.end, Vector2(0.0, r.end.y)]
			for i: int in 4:
				_bounds.draw_dashed_line(c[i], c[(i + 1) % 4], BOUNDS_COLOR, 12.0, 48.0)
		else:
			_bounds.draw_rect(r, BOUNDS_COLOR, false, -1.0)  # (a hairline: 1 px at any zoom)
			_bounds.draw_rect(r.grow(-6.0), Color(BOUNDS_COLOR, 0.35), false, 12.0)
		_bounds.draw_string(ThemeDB.fallback_font, Vector2(16, 44), "%d × %d%s" % [size.x, size.y,
			"  (loops)" if loop else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, BOUNDS_COLOR)
		# The backdrop's horizon (where the sky stops and the bodies set).
		for b: Node in find_children("*", "Backdrop", false, false):
			var bd: Backdrop = b
			if bd.horizon_on:
				var hy: float = bd.horizon_area_y()
				_bounds.draw_dashed_line(Vector2(0.0, hy), Vector2(size.x, hy), HORIZON_COLOR, -1.0, 24.0)
				_bounds.draw_string(ThemeDB.fallback_font, Vector2(16, hy - 10.0), "horizon",
					HORIZONTAL_ALIGNMENT_LEFT, -1, 28, HORIZON_COLOR))
	add_child(_bounds, false, Node.INTERNAL_MODE_FRONT)


## Solid AreaShapes become one StaticBody2D, at their true place (their layers aren't scaled yet).
func _build_collision() -> void:
	var body: StaticBody2D
	for n: Node in find_children("*", "AreaShape"):
		var s: AreaShape = n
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


## The player starts at the entrance Areas picks (rooms without entrances leave it where it is).
func _place_player() -> void:
	var p: Player = Combat.current.player if Combat.current != null else null
	if p == null or Area.current(p) != self:
		return
	var e: Entrance = Areas.arrive(self, p)
	if e == null:
		return
	p.position = e.global_position
	p.face = e.face
	p.reset_physics_interpolation()
	var cam: Node = get_viewport().get_camera_2d()
	if cam != null and cam.has_method(&"snap"):
		cam.snap()


## The entrance with this id, else the default one (`default_entrance`), else the first; null if
## the room has none.
func entrance(want: StringName) -> Entrance:
	var first: Entrance
	var fallback: Entrance
	for n: Node in find_children("*", "Entrance"):
		var e: Entrance = n
		if first == null:
			first = e
		if e.id == want:
			return e
		if e.id == default_entrance and fallback == null:
			fallback = e
	return fallback if fallback != null else first


## Where the camera heads, when following the player alone would take it to p. (A heart's chamber keeps the
## heart in the picture: HeartArea.)
func camera_guide(p: Vector2) -> Vector2:
	return p


## The world rectangle the camera shows now.
func view_rect() -> Rect2:
	var ct: Transform2D = get_viewport().get_canvas_transform()
	var inv: Transform2D = ct.affine_inverse()
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var a: Vector2 = inv * Vector2.ZERO
	return Rect2(a, inv * vp - a)


func _exit_tree() -> void:
	if not Engine.is_editor_hint():
		WorldTime.release(self)
		if _live == self:
			_live = null


func _process(delta: float) -> void:
	WorldTime.tick(delta)
	WorldWeather.tick(delta)
	_follow_time()
	_follow_depth(delta)
	_ease_air(delta)
	if _layers.is_empty():
		return
	var r: Rect2 = view_rect()
	var center: Vector2 = r.get_center()
	var cam: Camera2D = get_viewport().get_camera_2d()
	var v: float = float(cam.get(&"view")) if cam != null and cam.get(&"view") != null else r.size.y
	var px: float = r.size.y / get_viewport().get_visible_rect().size.y  # world units per screen pixel
	if loop:
		_place_loops(center)
	for l: DepthLayer in _layers:
		var k: float = l.place(center, v)
		if _outlined.has(l):
			for s: AreaShape in _outlined[l]:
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
	var rain: float = rain_now()
	var haze: float = snappedf(RainLook.haze_add(weather_now(), rain), HAZE_STEP)
	var dark: float = snappedf(RainLook.darkness(weather_now(), rain), HAZE_STEP)
	if _air_drawn[0] == _air_zone and is_equal_approx(_air_drawn[1], _air_k) and is_equal_approx(_air_drawn[2], haze) \
			and is_equal_approx(_air_drawn[3], dark):
		return
	_air_drawn = [_air_zone, _air_k, haze, dark]
	_haze_drawn = haze
	_dark_drawn = dark
	show_air(_air_zone.atmosphere if _air_zone != null else air(), _air_k)


## Live and held areas: when the clock has moved on, the look is redrawn at the new hour.
func _follow_time() -> void:
	if time == TimeMode.FIXED or _time_air == null:
		return
	if absf(angle_difference(WorldTime.hour() * TAU / 24.0, _time_hour * TAU / 24.0)) * 24.0 / TAU >= TIME_STEP:
		_time_air = null
		_air_drawn = [null, -1.0, -1.0, -1.0]


## Depth areas: the followed height eases toward the player's (or the view's middle); when the
## blend between keys has moved DEPTH_STEP, the look is made again and redrawn.
func _follow_depth(delta: float) -> void:
	if time != TimeMode.DEPTH or depth_keys.is_empty():
		return
	var target: float = depth_target()
	if is_nan(target):
		return
	_depth_y = DepthKey.ease_toward(_depth_y, target, delta, depth_ease)
	var at: Array = _depth_at(_depth_y)
	if at[0] != _depth_drawn[0] or at[1] != _depth_drawn[1] or not is_equal_approx(at[2], _depth_drawn[2]):
		_depth_air = null
		_air_drawn = [null, -1.0, -1.0, -1.0]


## The height the depth look follows now (world y in the area; NAN: nothing to follow).
func depth_target() -> float:
	var p: Player = Combat.current.player if Combat.current != null else null
	if depth_follow == DepthFollow.PLAYER and p != null and is_instance_valid(p):
		return to_local(p.global_position).y
	if not is_inside_tree() or get_viewport() == null:
		return NAN
	return to_local(view_rect().get_center()).y


## The depth look's height now (the followed one, eased; the editor's preview in the editor).
func depth_now() -> float:
	if Engine.is_editor_hint() or is_nan(_depth_y):
		return depth_preview
	return _depth_y


## [key above, key below, blend in DEPTH_STEP steps] at height `y`.
func _depth_at(y: float) -> Array:
	var ys: Array[float] = []
	for k: DepthKey in depth_keys:
		ys.append(k.y if k != null else INF)
	var b: Array = DepthKey.between(ys, y)
	return [b[0], b[1], snappedf(b[2], DEPTH_STEP)]


func _depth_look() -> AtmosphereDef:
	if depth_keys.is_empty():
		return null
	if _depth_air == null:
		var at: Array = _depth_at(depth_now())
		_depth_drawn = at
		var ys: Array[float] = []
		for k: DepthKey in depth_keys:
			ys.append(k.y if k != null else INF)
		# The snapped blend's height, so the look only changes in DEPTH_STEP steps.
		var y: float = depth_now()
		if at[0] >= 0 and at[0] != at[1]:
			y = lerpf(ys[at[0]], ys[at[1]], at[2])
		_depth_air = DepthKey.look_at(depth_keys, y, _own_air())
	return _depth_air


## How bright glow things are now (the look's glow, with a zone's blend): LampGlow reads it.
func glow_now() -> float:
	return _glow_now


## Every tinted layer shows `w` of the way from this area's air to `to`.
func show_air(to: AtmosphereDef, w: float) -> void:
	HitchLog.note(&"air", "redraw")
	var now: AtmosphereDef = air() if w <= 0.0 else (to if w >= 1.0 else AtmosphereDef.mix(air(), to, w))
	now = RainLook.rained(now, _haze_drawn, _dark_drawn, weather_now())
	now = aimed(now)
	for layer: Node in _air_mats:
		AtmosphereDef.set_look(_air_mats[layer], now.look(depth_of(layer)))
		if layer is Backdrop:
			(layer as Backdrop).set_air(now)
	if _play_mat != null:
		AtmosphereDef.set_look(_play_mat, now.look(0.0))
	for layer: Node in _glow_mats:
		AtmosphereDef.set_look(_glow_mats[layer][0], now.look(depth_of(layer)), true)
	for item: Node in _masked:
		if is_instance_valid(item):
			AtmosphereDef.set_look((item as CanvasItem).material, now.look(_masked[item]))
	for m: ShaderMaterial in _looks:
		AtmosphereDef.set_look(m, now.look(_looks[m]))
	_glow_now = now.glow


## `now` with its rim aimed by the backdrop's sun or moon while one is up (plans/sky.md SK3;
## SkyBody.aim), when the backdrop has bodies and `bodies_aim_light` on.
func aimed(now: AtmosphereDef) -> AtmosphereDef:
	for b: Node in find_children("*", "Backdrop", true, false):
		var bd: Backdrop = b
		if bd.bodies.is_empty() or not bd.bodies_aim_light:
			continue
		var tm: Vector2 = bd.sky_time()
		var vp: Vector2 = get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(16, 9)
		var path: Vector2 = bd.body_path()
		return SkyBody.aim(now, bd.bodies, tm.x, int(tm.y), path.y, vp.x / maxf(vp.y, 1.0), path.x)
	return now


## `item` (with its own depth material, `masked` on) keeps its layer's look and light from now on
## (apply_air finds such items itself; this is for ones made after it ran).
func keep_look(item: CanvasItem) -> void:
	if _masked.has(item) or not AtmosphereDef.is_masked(item):
		return
	_masked[item] = _depth_above(item)
	AtmosphereDef.set_look(item.material, air().look(_masked[item]))


## The atmosphere in use: live and held areas, the day cycle's look at the hour on this area's own
## atmosphere (its day; dusk and night are overlays on it); fixed (or no cycle), the area's own,
## else a subtle default.
func air() -> AtmosphereDef:
	if time == TimeMode.DEPTH:
		var d: AtmosphereDef = _depth_look()
		if d != null:
			return d
	elif time != TimeMode.FIXED:
		var t: AtmosphereDef = _time_look()
		if t != null:
			return t
	return _own_air()


## The area's own atmosphere (its day), else a subtle default.
func _own_air() -> AtmosphereDef:
	if atmosphere != null:
		return atmosphere
	if _default_air == null:
		_default_air = AtmosphereDef.new()
	return _default_air


func _time_look() -> AtmosphereDef:
	if _time_air == null:
		var cyc: DayCycleDef = DayCycleDef.main()
		if cyc == null:
			return null
		_time_hour = cyc.preview_hour if Engine.is_editor_hint() else WorldTime.hour()
		_time_air = cyc.look_at(_time_hour, _own_air())
	return _time_air


## Tints every depth layer (DepthLayers, hand-made Parallax2Ds and the Backdrop) by the
## atmosphere, gives the backdrop its sky, and lights the play layer (depth 0: the light step, no
## haze; see play_roots()). Runs in the editor too, whenever the air or a layer's name changes.
func apply_air() -> void:
	if not is_inside_tree():
		return
	HitchLog.note(&"air", "apply")
	_time_air = null
	_depth_air = null
	for layer: Node in _air_mats:
		if is_instance_valid(layer):
			_tint(layer, null)
	_air_mats.clear()
	for layer: Node in _glow_mats:
		for g: Node in _glow_mats[layer][1]:
			if is_instance_valid(g):
				AtmosphereDef.tint(g, null)
	_glow_mats.clear()
	_masked.clear()
	for root: Variant in _play_roots:  # (some may have been freed since)
		if is_instance_valid(root):
			light_tree(root, null, true)
	_play_roots.clear()
	for layer: Node in find_children("*", "DepthLayer") + find_children("*", "Parallax2D") + find_children("*", "Backdrop"):
		var d: float = depth_of(layer)
		if layer is Backdrop:
			(layer as Backdrop).set_air(air())
		if d == 0.0:
			continue
		var m: ShaderMaterial = AtmosphereDef.material(air().look(d))
		_tint(layer, m)
		_air_mats[layer] = m
		var glows: Array[CanvasItem] = glow_nodes(layer)
		if not glows.is_empty():
			var gm: ShaderMaterial = AtmosphereDef.material(air().look(d))
			AtmosphereDef.set_look(gm, air().look(d), true)
			for g: CanvasItem in glows:
				AtmosphereDef.tint(g, gm)
			_glow_mats[layer] = [gm, glows]
	for n: Node in find_children("*", "CanvasItem", true, false):
		if AtmosphereDef.is_masked(n):
			_masked[n] = _depth_above(n)
			AtmosphereDef.set_look((n as CanvasItem).material, air().look(_masked[n]))
	_glow_now = air().glow
	_play_mat = AtmosphereDef.material(air().look(0.0))
	for root: CanvasItem in play_roots(self):
		light_tree(root, _play_mat, true)
		_play_roots[root] = true
	_air_drawn = [null, -1.0, -1.0, -1.0]


## The play layer's top items under `n`: depth-0 layers, and every other CanvasItem branch that
## holds no depth layer, CanvasLayer (HUD, backdrop, overlays) or glow node; branches that do hold
## one are searched inside instead. Depth layers off 0, CanvasLayers and glow nodes are left out.
static func play_roots(n: Node) -> Array[CanvasItem]:
	var out: Array[CanvasItem] = []
	for c: Node in n.get_children():
		if c is CanvasLayer or c.is_in_group(GLOW):
			continue
		if c is DepthLayer or c is Parallax2D:
			if depth_of(c) == 0.0:
				out.append(c)
			continue
		if c is CanvasItem and not _holds_apart(c):
			out.append(c)
		else:
			out.append_array(play_roots(c))
	return out


## The topmost glow nodes under `n` (not inside another glow node).
static func glow_nodes(n: Node) -> Array[CanvasItem]:
	var out: Array[CanvasItem] = []
	for c: Node in n.get_children():
		if c is CanvasItem and c.is_in_group(GLOW):
			out.append(c)
		else:
			out.append_array(glow_nodes(c))
	return out


## The depth of the nearest layer above `n` (0: none, the play layer).
static func _depth_above(n: Node) -> float:
	var p: Node = n.get_parent()
	while p != null and not p is Area:
		if p is DepthLayer or p is Parallax2D:
			return depth_of(p)
		p = p.get_parent()
	return 0.0


static func _holds_apart(n: Node) -> bool:
	for c: Node in n.get_children():
		if c is DepthLayer or c is Parallax2D or c is CanvasLayer or c.is_in_group(GLOW) or _holds_apart(c):
			return true
	return false


## Draws `item` and its children with `m` (null: as their own again): the root takes the material,
## the rest use their parent's. Items with a material of their own (and their children) and glow
## nodes keep theirs. Through the RenderingServer, so nothing is saved into the scene.
static func light_tree(item: CanvasItem, m: ShaderMaterial, root: bool) -> void:
	if item.is_in_group(GLOW) or item.material != null:
		return
	if root:
		RenderingServer.canvas_item_set_material(item.get_canvas_item(), m.get_rid() if m != null else RID())
	else:
		RenderingServer.canvas_item_set_use_parent_material(item.get_canvas_item(), m != null or item.use_parent_material)
	for c: Node in item.get_children():
		if c is CanvasItem:
			light_tree(c, m, false)


## Things added while playing (enemies, pickups, a player's parts) join the play layer's light when
## they land under a play root (checked after their _ready, so a material they set is respected).
func _on_node_added(n: Node) -> void:
	if _play_mat != null and n is CanvasItem:
		_adopt.call_deferred(n)


func _adopt(n: Node) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree() or _play_roots.has(n):
		return
	HitchLog.note(&"adopt", n.get_class())
	var p: Node = n.get_parent()
	while p != null and p is CanvasItem:
		if p.is_in_group(GLOW) or (p as CanvasItem).material != null:
			return
		if _play_roots.has(p):
			light_tree(n as CanvasItem, _play_mat, false)
			return
		p = p.get_parent()


## apply_air() once at the end of this frame (many changes in a row, like a layer filling up).
func queue_air() -> void:
	if _air_queued:
		return
	_air_queued = true
	(func() -> void:
		_air_queued = false
		apply_air()).call_deferred()


static func _tint(layer: Node, m: ShaderMaterial) -> void:
	if layer is Backdrop:
		(layer as Backdrop).tint(m)
	else:
		AtmosphereDef.tint(layer as CanvasItem, m)


## A layer's depth: the number its name starts with (DepthLayers and hand-made Parallax2Ds alike;
## a Backdrop without a number is -1000).
static func depth_of(layer: Node) -> float:
	if layer is Backdrop:
		return Backdrop.depth_from_name(String(layer.name))
	return DepthLayer.depth_from_name(String(layer.name))


## May primaries and specials fire in a room of this category? (Beast attacks always may.)
static func weapons_allowed(c: Category) -> bool:
	return c != Category.PEACEFUL


## May enemies appear (placed ones, waves) in a room of this category?
static func spawns_allowed(c: Category) -> bool:
	return c != Category.PEACEFUL


## True when `node` is inside a peaceful room (outside any room, like the playground: false).
static func peaceful(node: Node) -> bool:
	var r: Area = current(node)
	return r != null and r.category == Category.PEACEFUL


## The wind at world point p at time t (px/s): the base wind, × (1 ± gusts) from noise over
## position and time, so a gust is a patch of stronger (or calmer) air moving downwind at
## `gust_speed`. Plain and static so anything can read it (effects now; grass and cloth later).
static func wind_at(p: Vector2, t: float, direction: float, strength: float, gust: float, scale: float,
		speed: float) -> Vector2:
	var dir: Vector2 = Vector2.from_angle(deg_to_rad(direction))
	if gust <= 0.0:
		return dir * strength
	var along: float = (p.dot(dir) - t * speed) / maxf(1.0, scale)
	var across: float = p.dot(dir.orthogonal()) / maxf(1.0, scale) * 0.5
	var n: float = Rig._noise(along, across + 17.3) * 2.0 - 1.0  # (-1 to 1)
	return dir * strength * maxf(0.0, 1.0 + gust * n)


## The time gusts move by (seconds; one clock for everything that reads the wind).
static func wind_clock() -> float:
	return Time.get_ticks_msec() / 1000.0


## The weather whose wind the hand-set wind (debug keys 6 / 7) uses when the weather's own is weaker
## (clear weather has none), so the keys always blow.
const HAND_WIND: WeatherDef = preload("res://content/weather/storm.tres")


## Whether an area with these settings shows weather (rain and wind; plans/rain.md): outdoors, not a
## room, not sheltered, not kept dry.
static func shows_weather(room: bool, exposure: float, override: WeatherOverride) -> bool:
	return not room and exposure > 0.0 and override != WeatherOverride.DRY


## An outdoor area with no Rain node gets one while playing, so rain (and the debug keys' rain) always
## shows there.
func _ensure_rain() -> void:
	if not shows_weather(lock_camera, rain_exposure, weather_override):
		return
	if not find_children("*", "Rain", true, false).is_empty():
		return
	var r: Rain = Rain.new()
	r.name = "Rain"
	r.top_level = true
	r.z_index = 150
	add_child(r)


## This area's wind settings, for effects (empty when there's no wind). While it rains here, the
## storm's wind is added (wind_with_weather), so everything reading the wind feels the storm.
func wind() -> Dictionary:
	var w: Dictionary = {}
	if wind_strength > 0.0:
		w = { "direction": wind_direction, "strength": wind_strength, "gust": gust_strength, "scale": gust_scale,
			"speed": gust_speed }
	var level: float = wind_level_now()
	if level > 0.0:
		var wd: WeatherDef = weather_now()
		if WorldWeather.debug_wind >= 0.0 and wd.wind_boost < HAND_WIND.wind_boost:
			wd = HAND_WIND
		return wind_with_weather(w, wd, level)
	return w


## The rain here now (0–1): the world's × rain_exposure, unless the area overrides.
func rain_now() -> float:
	if Engine.is_editor_hint():
		return 0.0
	return area_rain(weather_override, rain_exposure, WorldWeather.rain(), override_rain)


## The storm's wind here now (0–1), the same way.
func wind_level_now() -> float:
	if Engine.is_editor_hint():
		return 0.0
	return area_rain(weather_override, rain_exposure, WorldWeather.wind_level(), override_rain)


## How wet things are here (0–1; drips follow it), the same way as the rain.
func wet_now() -> float:
	if Engine.is_editor_hint():
		return 0.0
	return area_rain(weather_override, rain_exposure, WorldWeather.wet(), override_rain)


## Bigger drops than the rain would give (a storm's first drops).
func size_bias_now() -> float:
	if Engine.is_editor_hint():
		return 0.0
	return WorldWeather.size_bias() if weather_override == WeatherOverride.WORLD else 0.0


## The weather whose look and wind are in use here (never null).
func weather_now() -> WeatherDef:
	var w: WeatherDef = override_weather if weather_override == WeatherOverride.FIXED \
		else (null if Engine.is_editor_hint() else WorldWeather.current())
	return w if w != null else RainLook.DEFAULT


## What an area shows of the world's `world` (rain or wind level): dry overrides give 0, fixed
## ones their own level, the rest the world's; all × exposure.
static func area_rain(override: WeatherOverride, exposure: float, world: float, fixed: float) -> float:
	match override:
		WeatherOverride.DRY:
			return 0.0
		WeatherOverride.FIXED:
			return clampf(fixed * exposure, 0.0, 1.0)
	return clampf(world * exposure, 0.0, 1.0)


## Wind settings (see wind()) with a weather's wind on top at intensity `rain`: `wind_boost × rain`
## more strength and `gust_boost × rain` more gusts. With no wind of its own, the weather's
## direction and gust size are used. Dry (or no weather): the settings as they are.
static func wind_with_weather(settings: Dictionary, weather: WeatherDef, rain: float) -> Dictionary:
	if weather == null or rain <= 0.0:
		return settings
	var r: float = minf(rain, 1.0)
	var out: Dictionary = settings.duplicate() if not settings.is_empty() else { "direction": weather.wind_direction,
		"strength": 0.0, "gust": 0.0, "scale": weather.gust_scale, "speed": weather.gust_speed }
	out.strength = float(out.strength) + weather.wind_boost * r
	out.gust = minf(1.0, float(out.gust) + weather.gust_boost * r)
	if float(out.strength) <= 0.0:
		return {}
	return out


## The wind settings as a dictionary (see wind()) at p, t.
static func wind_from(w: Dictionary, p: Vector2, t: float) -> Vector2:
	if w.is_empty():
		return Vector2.ZERO
	return wind_at(p, t, w.direction, w.strength, w.gust, w.scale, w.speed)


## Keeps `m` (a material with the depth shader's look uniforms, like an AmbientEffect's group
## shader) set to the look of the layer `item` is in, as the time changes. Untrack when it goes.
func track_look(m: ShaderMaterial, item: Node) -> void:
	_looks[m] = _depth_above(item)
	AtmosphereDef.set_look(m, air().look(_looks[m]))


## track_look for a material drawn at `depth` without being in a layer (the rain's bands).
func track_look_at(m: ShaderMaterial, depth: float) -> void:
	_looks[m] = depth
	AtmosphereDef.set_look(m, air().look(depth))


func untrack_look(m: ShaderMaterial) -> void:
	_looks.erase(m)


## The water whose surface spans global x, or null (shots, blasts and particles ask this).
func water_at(gx: float) -> Water:
	for w: Water in waters:
		if w.spans(gx):
			return w
	return null


## The play layer's light material (lit effects draw with it); null before the light is set up.
func play_material() -> ShaderMaterial:
	return _play_mat


# ---------------- looping (plans/planet-core.md PC1) ----------------

## The copy of world point `p` nearest `cam` in an area that loops every `size`: within half a
## `size` of it on each axis.
static func nearest_copy(p: Vector2, cam: Vector2, loop_size: Vector2) -> Vector2:
	var out: Vector2 = p
	if loop_size.x > 0.0:
		out.x -= loop_size.x * roundf((p.x - cam.x) / loop_size.x)
	if loop_size.y > 0.0:
		out.y -= loop_size.y * roundf((p.y - cam.y) / loop_size.y)
	return out


## `p` wrapped into (0, 0)–size.
static func wrap_point(p: Vector2, loop_size: Vector2) -> Vector2:
	return Vector2(fposmod(p.x, loop_size.x) if loop_size.x > 0.0 else p.x,
		fposmod(p.y, loop_size.y) if loop_size.y > 0.0 else p.y)


## The player at `p` in this looping area: its place wrapped into the area. When it wrapped, the
## camera and everything with a world-space position shift by the same step (`looped`).
func wrap_player(p: Vector2) -> Vector2:
	var w: Vector2 = wrap_point(p, size)
	var step: Vector2 = w - p
	if step.length_squared() > 1.0:
		looped.emit(step)
		get_tree().call_group(LOOP_SHIFT, &"loop_shift", step)
	return w


## Each frame in a looping area: pieces in the `loops` group, and the children of layers off 0,
## move to their copy nearest the camera (layers scale about the camera, so this is the same rule
## in their own space).
func _place_loops(center: Vector2) -> void:
	for n: Node in get_tree().get_nodes_in_group(LOOPS):
		if n is Node2D and is_ancestor_of(n):
			_loop_place(n as Node2D, center)
	for l: DepthLayer in _layers:
		if l.depth == 0.0:
			continue
		for c: Node in l.get_children():
			if c is Node2D and not c.is_in_group(LOOPS):
				_loop_place(c as Node2D, center)


func _loop_place(n: Node2D, center: Vector2) -> void:
	if not _loop_homes.has(n):
		var mid: Vector2 = Vector2.ZERO
		if n is Polygon2D and (n as Polygon2D).polygon.size() > 0:
			var b: Rect2 = Rect2((n as Polygon2D).polygon[0], Vector2.ZERO)
			for q: Vector2 in (n as Polygon2D).polygon:
				b = b.expand(q)
			mid = b.get_center()
		_loop_homes[n] = [n.position, mid]
	var home: Array = _loop_homes[n]
	var at: Vector2 = (home[0] as Vector2) + (home[1] as Vector2)
	n.position = (home[0] as Vector2) + nearest_copy(at, center, size) - at


## Moves a looping piece's home (pieces that move themselves call this instead of setting position).
func set_loop_home(n: Node2D, home: Vector2) -> void:
	var mid: Vector2 = (_loop_homes[n][1] as Vector2) if _loop_homes.has(n) else Vector2.ZERO
	_loop_homes[n] = [home, mid]


# ---------------- gravity (plans/planet-core.md PC5) ----------------

## The pull at world point `p` (constant for now; later zones and pulses change it here only).
func gravity_at(_p: Vector2) -> Vector2:
	return gravity


## The pull on something whose own gravity is `g` (tuned at NORMAL_GRAVITY), under `area_gravity`.
## At the default (0, NORMAL_GRAVITY) it's (0, g), exactly as before.
static func pull(g: float, area_gravity: Vector2) -> Vector2:
	return area_gravity * (g / NORMAL_GRAVITY)


## pull() under the area being played at `p` (no area: straight down, as before).
static func pull_at(g: float, p: Vector2) -> Vector2:
	if g == 0.0:
		return Vector2.ZERO
	if _live == null or not is_instance_valid(_live):
		return Vector2(0.0, g)
	return pull(g, _live.gravity_at(p))


## The Area that contains `node`, or null.
static func current(node: Node) -> Area:
	var n: Node = node.get_parent()
	while n != null:
		if n is Area:
			return n
		n = n.get_parent()
	return null
