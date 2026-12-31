@tool
class_name Backdrop
extends CanvasLayer
## A room's sky: its background colour, and a big picture behind everything that barely moves
## (port of draw.js drawBackdrop). The picture covers the screen with `scroll` to spare and pans
## across that spare as the camera crosses the room.
## Named by depth like a layer (`-1000 sky`, `-700 sky`); without a number it counts as -1000. The
## area's atmosphere tints the sky colour and the picture alike, as for any layer at that depth.
## The sky pass (plans/sky.md SK3, SK5, SK6; fx/sky.gdshader) draws between the two, untinted, over
## the whole screen: the sun and moons (`bodies`), the stars (the look's `stars`; they scroll like a
## layer at `star_depth`), the low glow and shooting stars. With a horizon (`horizon_on`, at `horizon_y` in the area, e.g. the water level;
## or riding a node, `horizon_anchor`, so it stays on water in a parallaxing layer) the bodies set
## onto it and nothing is drawn below it (underwater is the area's own art); without
## one the sky covers the screen and the bodies go down past its bottom edge.
## While a body is up it aims the area's rim light (`bodies_aim_light`) and sets the `sky_light`
## shader global that clouds read for their silver linings.

## The name new areas give it.
const NAME: String = "-1000 sky"
## Where the bodies' paths end (share of the screen height): below the bottom edge, so they leave
## the screen whole.
const BODY_SET: float = 1.25
## The depth when the name has no number.
const DEFAULT_DEPTH: float = -1000.0

@export var color: Color = Color("#05040a"):
	set(v):
		color = v
		_paint()
@export var texture: Texture2D:
	set(v):
		texture = v
		if _pic != null:
			_pic.texture = v
## How much spare picture there is to pan across (0.2: 20%).
@export_range(0, 2, 0.05) var scroll: float = 0.2

@export_group("Sky")
## An open sky: the look's stars, low glow and shooting stars show (outdoor areas; rooms and
## caves leave it off).
@export var open_sky: bool = false:
	set(v):
		open_sky = v
		notify_property_list_changed()
## The sun and moons (content/sky/), at most 3. They go down past the screen's bottom edge (the
## art in front hides them first).
@export var bodies: Array[SkyBodyDef] = []
## A horizon in the area: the bodies set onto it (so its height sets where the sun is at sunset) and
## the backdrop stops there: nothing below it.
@export var horizon_on: bool = false:
	set(v):
		horizon_on = v
		notify_property_list_changed()
		_redraw_area()
## The horizon's height: in the anchor's own space with `horizon_anchor` (0: at the node), else in
## the area (px, the play layer's space).
@export var horizon_y: float = 0.0:
	set(v):
		horizon_y = v
		_redraw_area()
## A node the horizon rides with, e.g. the Water in its depth layer: the sky then ends where that
## node is on screen whatever its layer's parallax, so it never comes apart from the water.
@export var horizon_anchor: NodePath:
	set(v):
		horizon_anchor = v
		_redraw_area()
## How far above the horizon the bodies' paths start (screen heights): how high they ride at the
## top of their way.
@export_range(0.1, 2.0, 0.01) var sky_arc: float = 0.78
## While a body is up, it aims the area's rim light (from the body toward the screen's middle).
@export var bodies_aim_light: bool = true
## The day the editor shows the moons at (their phases and set times).
@export var preview_day: int = 0
@export_subgroup("Cloud bands")
## Slow procedural cloud banks with flat fills and interrupted ink edges.
@export var cloud_bands: bool = false
@export_subgroup("Stars")
## The stars scroll with the camera like a layer at this depth (-1000: with the `-1000` layer).
## Further back is slower: at view 850, -1000 moves at 72% of the play layer's speed, -5000 at 34%,
## -20000 at 12%.
@export_range(-50000, 0, 100, "or_less") var star_depth: float = -1000.0
## Stars per screen height on the nearest layer (deeper layers have more, smaller ones).
@export_range(4, 120, 1) var star_density: float = 38.0
## The faintest layer as halftone dots on a grid.
@export var star_halftone: bool = false
## A faint diagonal band of denser stars (0: off).
@export_range(0, 1, 0.01) var star_band: float = 0.0
@export_subgroup("Shooting stars")
## Per minute at full night (× the look's star strength: none by day).
@export_range(0, 30, 0.1) var meteor_rate: float = 3.0
@export_range(0, 1, 0.01) var fireball_chance: float = 0.07
## Their angle below the horizontal: from 15° to 15° + this.
@export_range(0, 60, 1, "suffix:°") var meteor_angle_range: float = 35.0

var _clip: Control  ## holds the sky colour and the picture, cut off at the horizon
var _top: ColorRect  ## the sky's top colour above the gradient (when the horizon is below the screen)
var _fill: TextureRect  ## the sky: a vertical gradient one screen tall ending at the horizon
var _grad: Gradient
var _sky: Array[Color] = []  ## [top, middle, horizon] from the area's air; empty: `color`
var _pic: Sprite2D
var _mat: ShaderMaterial
var _sky_rect: ColorRect  ## the sky pass (fx/sky.gdshader)
var _sky_mat: ShaderMaterial
var _air: AtmosphereDef  ## the look the sky shows (stars, glow)
var _meteors: Dictionary = { "events": [], "next": -1.0, "n": 0, "seed": 1 }
var _meteor_clock: float = 0.0
var _glint: Dictionary = {}  ## SkyBody.glint this frame (FarSea's reflection)

var _loop_shift: Vector2 = Vector2.ZERO  ## looping area: how far the wraps have moved the camera (the stars ignore it)

const SKY_SHADER: Shader = preload("res://fx/sky.gdshader")

## The horizon's screen height (share, from the top) for its global y `gy` and the world rect the
## camera shows.
static func horizon_uv(gy: float, view: Rect2) -> float:
	return (gy - view.position.y) / maxf(view.size.y, 0.001)


## The node the horizon rides with (null: none, or not found).
func anchor_node() -> Node2D:
	if horizon_anchor.is_empty() or not is_inside_tree():
		return null
	return get_node_or_null(horizon_anchor) as Node2D


## The horizon's height in the area's own space (where the editor draws its line).
func horizon_area_y() -> float:
	var a: Node2D = anchor_node()
	var room: Node2D = get_parent() as Node2D
	if a == null or room == null:
		return horizon_y
	return room.to_local(a.to_global(Vector2(0.0, horizon_y))).y


## The horizon's screen height now (share from the top; NAN without a horizon). With an anchor: where
## the anchor is on screen (its layer's parallax and all). The editor: as the backdrop draws there, a
## screen at the area's origin.
func horizon_now() -> float:
	if not horizon_on:
		return NAN
	var room: Node2D = get_parent() as Node2D
	var a: Node2D = anchor_node()
	if a != null and not Engine.is_editor_hint() and a.is_inside_tree():
		var p: Vector2 = a.get_global_transform_with_canvas() * Vector2(0.0, horizon_y)
		return p.y / maxf(_screen().y, 0.001)
	var gy: float = room.to_global(Vector2(0.0, horizon_area_y())).y if room != null else horizon_y
	if Engine.is_editor_hint() or room == null or not (room is Area) or not room.is_inside_tree():
		var origin: float = room.global_position.y if room != null else 0.0
		return horizon_uv(gy, Rect2(Vector2(0.0, origin), _screen()))
	return horizon_uv(gy, (room as Area).view_rect())


## The brightest body above the horizon for the sea's reflection: { uv, strength, color } or {}.
func glint() -> Dictionary:
	return _glint


## The bodies' path on screen: (top, bottom) as shares of the screen height. With a horizon they end
## on it, starting `sky_arc` above; without, from the top to below the bottom edge.
func body_path() -> Vector2:
	var h: float = horizon_now()
	if is_nan(h):
		return Vector2(0.0, BODY_SET)
	return Vector2(h - sky_arc, h)


func _redraw_area() -> void:
	var a: Node = get_parent()
	if a != null and a.has_method(&"redraw_bounds"):
		a.call(&"redraw_bounds")


## The depth, from the name (DEFAULT_DEPTH without a number).
var depth: float:
	get:
		return depth_from_name(String(name))


## A backdrop's depth for a name: its number, else DEFAULT_DEPTH (`0 sky` is the play layer: 0).
static func depth_from_name(n: String) -> float:
	return DepthLayer.depth_from_name(n) if DepthLayer.has_depth_name(n) else DEFAULT_DEPTH


func _enter_tree() -> void:
	if Engine.is_editor_hint() and not renamed.is_connected(_on_renamed):
		renamed.connect(_on_renamed)


## In the editor: a new name is a new depth, so the area re-tints.
func _on_renamed() -> void:
	var a: Area = Area.current(self)
	if a != null:
		a.queue_air()


func _ready() -> void:
	layer = -10
	process_priority = 1001  # after the area has placed its layers this frame (the horizon's anchor)
	_build()
	tint(_mat)
	var room: Area = get_parent() as Area
	if room != null and not Engine.is_editor_hint():
		room.looped.connect(func(step: Vector2) -> void: _loop_shift += step)


## Draws the sky colour and the picture with `m` (null: as drawn).
func tint(m: ShaderMaterial) -> void:
	_mat = m
	_build()
	_top.material = m
	_fill.material = m
	_pic.material = m


## The sky from top to bottom of the screen (the area's AtmosphereDef.sky); empty: `color`.
func set_sky(colors: Array[Color]) -> void:
	_sky = colors
	_paint()


## The look the sky shows (its gradient, the stars and the low glow).
func set_air(a: AtmosphereDef) -> void:
	_air = a
	set_sky(a.sky(color))


## The look the sky pass reads (null: none set yet).
func air() -> AtmosphereDef:
	return _air


## A shooting star now (debug key, benches).
func spawn_meteor() -> void:
	var n: int = int(_meteors.n) + 1
	_meteors.n = n
	var evs: Array = _meteors.events
	if evs.size() >= ShootingStars.MAX:
		evs.pop_front()
	evs.append(ShootingStars.make(int(_meteors.seed) * 977 + n, _meteor_clock, _aspect(), meteor_angle_range, fireball_chance))


## The three colours the sky shows now: top, middle, horizon.
func sky_colors() -> Array[Color]:
	if _sky.size() == 3:
		return _sky
	var all: Array[Color] = [color, color, color]
	return all


func _paint() -> void:
	if _grad == null:
		return
	var c: Array[Color] = sky_colors()
	_grad.colors = PackedColorArray([c[0], c[1], c[2]])
	_top.color = c[0]


func _build() -> void:
	if _fill != null:
		return
	_grad = Gradient.new()
	_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = _grad
	tex.width = 4
	tex.height = 256
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clip, false, INTERNAL_MODE_FRONT)
	_top = ColorRect.new()
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(_top)
	_fill = TextureRect.new()
	_fill.texture = tex
	_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fill.stretch_mode = TextureRect.STRETCH_SCALE
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.add_child(_fill)
	_paint()
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY_SHADER
	_sky_rect = ColorRect.new()
	_sky_rect.material = _sky_mat
	_sky_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sky_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sky_rect, false, INTERNAL_MODE_FRONT)
	_pic = Sprite2D.new()
	_pic.centered = false
	_pic.texture = texture
	_clip.add_child(_pic)
	_layout()


func _process(delta: float) -> void:
	_layout()
	_sky_pass(delta)
	_pic.visible = texture != null
	if texture == null:
		return
	var vp: Vector2 = _screen()
	var spare: float = 1.0 + scroll
	var ts: Vector2 = texture.get_size()
	var k: float = maxf(vp.x * spare / ts.x, vp.y * spare / ts.y)
	var size: Vector2 = ts * k
	var f: Vector2 = Vector2(0.5, 0.5)
	var room: Area = get_parent() as Area
	if room != null and not Engine.is_editor_hint() and not room.loop:  # the editor (and loops): as if the camera were at the centre
		var view: Rect2 = room.view_rect()
		if room.size.x > view.size.x:
			f.x = clampf(view.position.x / (room.size.x - view.size.x), 0.0, 1.0)
		if room.size.y > view.size.y:
			f.y = clampf(view.position.y / (room.size.y - view.size.y), 0.0, 1.0)
	_pic.scale = Vector2(k, k)
	_pic.position = -(size - vp) * f


## Cuts the sky colour and the picture off at the horizon; the gradient runs one screen tall down to
## it (the top colour above), so the horizon colour always meets the horizon.
func _layout() -> void:
	var vp: Vector2 = _screen()
	var h: float = horizon_now()
	var bottom: float = vp.y if is_nan(h) else h * vp.y
	_clip.position = Vector2.ZERO
	_clip.size = Vector2(vp.x, clampf(bottom, 0.0, vp.y))
	_clip.visible = bottom > 0.0
	_fill.position = Vector2(0.0, bottom - vp.y)
	_fill.size = vp
	_top.position = Vector2.ZERO
	_top.size = Vector2(vp.x, maxf(0.0, bottom - vp.y))


## The screen it covers: the game's viewport; in the editor, the project's base size (where the
## editor draws a CanvasLayer, the same rectangle the sky colour fills there).
func _screen() -> Vector2:
	if Engine.is_editor_hint():
		return Vector2(ProjectSettings.get_setting("display/window/size/viewport_width"),
			ProjectSettings.get_setting("display/window/size/viewport_height"))
	return get_viewport().get_visible_rect().size


func _aspect() -> float:
	var vp: Vector2 = _screen()
	return vp.x / maxf(vp.y, 1.0)


## The hour and day the sky shows: the world clock; the editor: the cycle's preview hour and
## `preview_day`.
func sky_time() -> Vector2:
	if Engine.is_editor_hint():
		var cyc: DayCycleDef = DayCycleDef.main()
		return Vector2(cyc.preview_hour if cyc != null else 12.0, float(preview_day))
	return Vector2(WorldTime.hour(), float(WorldTime.day()))


## Feeds the sky pass: bodies at the hour, stars and glow from the look, shooting stars; and the
## brightest body as the sky_light global (clouds' silver linings).
func _sky_pass(delta: float) -> void:
	var a: AtmosphereDef = _air
	var path: Vector2 = body_path()
	var st: float = a.stars if a != null and open_sky else 0.0
	var on: bool = (open_sky and cloud_bands) or not bodies.is_empty() or st > 0.0 or (open_sky and a != null and a.sky_glow.a > 0.0)
	_sky_rect.visible = on
	var tm: Vector2 = sky_time()
	var day: int = int(tm.y)
	if not on:
		RenderingServer.global_shader_parameter_set(&"sky_light", Vector4(0.5, 0.0, 0.0, 0.0))
		return
	var vp: Vector2 = _screen()
	var m: ShaderMaterial = _sky_mat
	m.set_shader_parameter(&"screen", vp)
	m.set_shader_parameter(&"horizon", path.y if horizon_on else 1.0)
	m.set_shader_parameter(&"stars", st)
	if a != null:
		m.set_shader_parameter(&"star_fade", a.star_fade)
		m.set_shader_parameter(&"glow_color", a.sky_glow if open_sky else Color(0, 0, 0, 0))
		m.set_shader_parameter(&"glow_height", a.sky_glow_height)
	var sc: Vector3 = _star_scroll_now()
	m.set_shader_parameter(&"star_offset", Vector2(sc.x, sc.y))
	m.set_shader_parameter(&"star_zoom", sc.z)
	m.set_shader_parameter(&"star_density", star_density)
	m.set_shader_parameter(&"star_halftone", star_halftone)
	m.set_shader_parameter(&"star_band", star_band)
	m.set_shader_parameter(&"cloud_bands", open_sky and cloud_bands)
	var u: Dictionary = SkyBody.uniforms(bodies, tm.x, day, path.y, clampf(st * 1.6, 0.0, 1.0), path.x)
	for k: String in u:
		m.set_shader_parameter(StringName(k), u[k])
	_glint = SkyBody.glint(bodies, tm.x, day, path.y, path.x)
	var b: Dictionary = SkyBody.brightest(bodies, tm.x, day, path.y, path.x)
	if b.is_empty():
		RenderingServer.global_shader_parameter_set(&"sky_light", Vector4(0.5, 0.0, 0.0, 0.0))
	else:
		var def: SkyBodyDef = b.def
		var uv: Vector2 = b.at.uv
		RenderingServer.global_shader_parameter_set(&"sky_light",
			Vector4(uv.x, uv.y, def.size / 540.0, float(b.strength)))
		RenderingServer.global_shader_parameter_set(&"sky_light_color", def.light_color)
	# Shooting stars (in game; the editor's sky stands still).
	if not Engine.is_editor_hint():
		_meteor_clock += delta
		ShootingStars.step(_meteors, _meteor_clock, meteor_rate * st, _aspect(), meteor_angle_range, fireball_chance)
	var mu: Dictionary = ShootingStars.uniforms(_meteors.events, _meteor_clock, _aspect())
	for k: String in mu:
		m.set_shader_parameter(StringName(k), mu[k])


## How the stars sit for a camera centred on `center`, as a layer at `at_depth` would (its scale
## about the camera, DepthLayer.depth_scale with `parallax`): (offset x, y in screen heights, zoom:
## how much more of the field shows than at the area's own view, `rest`). `shown`: the world height on
## screen; `view`: the camera's view, which the layers scale by.
static func star_scroll(center: Vector2, shown: float, view: float, rest: float, at_depth: float, parallax: float) -> Vector3:
	var z: float = DepthLayer.z_of(at_depth) * parallax
	var tall: float = shown / DepthLayer.depth_scale(z, view / DepthLayer.VIEW_PER_Z)  # the layer's height on screen, px
	var tall_rest: float = maxf(rest / DepthLayer.depth_scale(z, rest / DepthLayer.VIEW_PER_Z), 1.0)
	return Vector3(center.x / tall_rest, center.y / tall_rest, tall / tall_rest)


## star_scroll for the camera now (still in the editor and outside an area).
func _star_scroll_now() -> Vector3:
	var room: Area = get_parent() as Area
	if room == null or Engine.is_editor_hint() or not room.is_inside_tree():
		return Vector3(0.0, 0.0, 1.0)
	var r: Rect2 = room.view_rect()
	var cam: Camera2D = get_viewport().get_camera_2d()
	var v: float = float(cam.get(&"view")) if cam != null and cam.get(&"view") != null else r.size.y
	return star_scroll(r.get_center() - _loop_shift, r.size.y, v, room.view, star_depth, Tune.parallax)


func _validate_property(property: Dictionary) -> void:
	if not open_sky and property.name in [&"Stars", &"Shooting stars"]:
		property.usage = PROPERTY_USAGE_NONE
	elif (not horizon_on and property.name in [&"horizon_y", &"horizon_anchor"]) \
			or (not open_sky and property.name in [&"star_depth", &"star_density", &"star_halftone", &"star_band",
				&"meteor_rate", &"fireball_chance", &"meteor_angle_range"]):
		property.usage &= ~PROPERTY_USAGE_EDITOR
