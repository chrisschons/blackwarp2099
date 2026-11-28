@tool
class_name Backdrop
extends CanvasLayer
## A room's sky: its background colour, and a big picture behind everything that barely moves
## (port of draw.js drawBackdrop). The picture covers the screen with `scroll` to spare and pans
## across that spare as the camera crosses the room.
## Named by depth like a layer (`-1000 sky`, `-700 sky`); without a number it counts as -1000. The
## area's atmosphere tints the sky colour and the picture alike, as for any layer at that depth.
## The sky pass (plans/sky.md SK3, SK5, SK6; fx/sky.gdshader) draws between the two, untinted: the
## sun and moons (`bodies`, setting behind `horizon`), the stars (the look's `stars`), the horizon
## glow and shooting stars. While a body is up it aims the area's rim light (`bodies_aim_light`) and
## sets the `sky_light` shader global that clouds read for their silver linings.

## The name new areas give it.
const NAME: String = "-1000 sky"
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
## An open sky: the look's stars, horizon glow and shooting stars show (outdoor areas; rooms and
## caves leave it off).
@export var open_sky: bool = false
## The sun and moons (content/sky/), at most 3. They set behind the horizon.
@export var bodies: Array[SkyBodyDef] = []
## Where the sky meets the sea (share of the screen height, from the top; 1: no horizon). Bodies
## set behind it: clipped below it.
@export_range(0, 1, 0.01) var horizon: float = 1.0
## While a body is up, it aims the area's rim light (from the body toward the screen's middle).
@export var bodies_aim_light: bool = true
## The day the editor shows the moons at (their phases and set times).
@export var preview_day: int = 0
@export_subgroup("Stars")
## Stars per screen height on the nearest layer (deeper layers have more, smaller ones).
@export_range(4, 120, 1) var star_density: float = 38.0
## The faintest layer as halftone dots on a grid.
@export var star_halftone: bool = false
## A faint diagonal band of denser stars (0: off).
@export_range(0, 1, 0.01) var star_band: float = 0.0
## How far the stars wheel per hour (screen heights).
@export_range(0, 1, 0.005) var star_wheel: float = 0.12
@export_subgroup("Shooting stars")
## Per minute at full night (× the look's star strength: none by day).
@export_range(0, 30, 0.1) var meteor_rate: float = 3.0
@export_range(0, 1, 0.01) var fireball_chance: float = 0.07
## Their angle below the horizontal: from 15° to 15° + this.
@export_range(0, 60, 1, "suffix:°") var meteor_angle_range: float = 35.0

var _fill: TextureRect  ## the sky: a vertical gradient (one colour when the air sets no sky)
var _grad: Gradient
var _sky: Array[Color] = []  ## [top, middle, horizon] from the area's air; empty: `color`
var _pic: Sprite2D
var _mat: ShaderMaterial
var _sky_rect: ColorRect  ## the sky pass (fx/sky.gdshader)
var _sky_mat: ShaderMaterial
var _air: AtmosphereDef  ## the look the sky shows (stars, glow)
var _meteors: Dictionary = { "events": [], "next": -1.0, "n": 0, "seed": 1 }
var _meteor_clock: float = 0.0

const SKY_SHADER: Shader = preload("res://fx/sky.gdshader")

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
	_build()
	tint(_mat)


## Draws the sky colour and the picture with `m` (null: as drawn).
func tint(m: ShaderMaterial) -> void:
	_mat = m
	_build()
	_fill.material = m
	_pic.material = m


## The sky from top to bottom of the screen (the area's AtmosphereDef.sky); empty: `color`.
func set_sky(colors: Array[Color]) -> void:
	_sky = colors
	_paint()


## The look the sky shows (its gradient, the stars and the horizon glow).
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
	_paint()
	_fill = TextureRect.new()
	_fill.texture = tex
	_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fill.stretch_mode = TextureRect.STRETCH_SCALE
	_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fill, false, INTERNAL_MODE_FRONT)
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
	add_child(_pic, false, INTERNAL_MODE_FRONT)


func _process(delta: float) -> void:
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
	if room != null and not Engine.is_editor_hint():  # the editor: as if the camera were at the centre
		var view: Rect2 = room.view_rect()
		if room.size.x > view.size.x:
			f.x = clampf(view.position.x / (room.size.x - view.size.x), 0.0, 1.0)
		if room.size.y > view.size.y:
			f.y = clampf(view.position.y / (room.size.y - view.size.y), 0.0, 1.0)
	_pic.scale = Vector2(k, k)
	_pic.position = -(size - vp) * f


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
	var st: float = a.stars if a != null and open_sky else 0.0
	var on: bool = not bodies.is_empty() or st > 0.0 or (open_sky and a != null and a.sky_glow.a > 0.0)
	_sky_rect.visible = on
	var tm: Vector2 = sky_time()
	var day: int = int(tm.y)
	if not on:
		RenderingServer.global_shader_parameter_set(&"sky_light", Vector4(0.5, 0.0, 0.0, 0.0))
		return
	var vp: Vector2 = _screen()
	var m: ShaderMaterial = _sky_mat
	m.set_shader_parameter(&"screen", vp)
	m.set_shader_parameter(&"horizon", horizon)
	m.set_shader_parameter(&"stars", st)
	if a != null:
		m.set_shader_parameter(&"star_fade", a.star_fade)
		m.set_shader_parameter(&"glow_color", a.sky_glow if open_sky else Color(0, 0, 0, 0))
		m.set_shader_parameter(&"glow_height", a.sky_glow_height)
	m.set_shader_parameter(&"star_density", star_density)
	m.set_shader_parameter(&"star_halftone", star_halftone)
	m.set_shader_parameter(&"star_band", star_band)
	var cam: Vector2 = Vector2.ZERO
	var room: Area = get_parent() as Area
	if room != null and not Engine.is_editor_hint() and is_inside_tree():
		cam = room.view_rect().get_center() / maxf(vp.y, 1.0) * 0.004
	var hours: float = float(day) * 24.0 + tm.x
	m.set_shader_parameter(&"star_offset", Vector2(hours * star_wheel, 0.0) + cam)
	var u: Dictionary = SkyBody.uniforms(bodies, tm.x, day, horizon, clampf(st * 1.6, 0.0, 1.0))
	for k: String in u:
		m.set_shader_parameter(StringName(k), u[k])
	var b: Dictionary = SkyBody.brightest(bodies, tm.x, day, horizon)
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
