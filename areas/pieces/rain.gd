@tool
class_name Rain
extends Node2D
## Rain (plans/rain.md RN1, RN2): three depth bands of streaks (far, mid, near; `bands`), each drawn
## by fx/rain.gdshader on a quad covering the view, parallaxing like a depth layer at its depth and
## taking that depth's light and haze. The look is a curve of `intensity` (RainLook, from `def`).
## Put one in an area; each band draws just in front of the deepest layer behind it. While it rains
## the area's wind gets the storm's boost (Area.wind), and the rain reads that same wind across the
## view (wind_row), so its gusts and sheets are the smoke's gusts. Only draws while playing.
##
## Staying in the world: each band's `shear` moves with the camera (follow_shear) so a drop keeps
## its place as you fly around, and `fall` is added up and wraps without a jump.

const SHADER: Shader = preload("res://fx/rain.gdshader")
## `fall` wraps after this many cell heights: the shader's row hash repeats every 64 rows and the
## column speeds are twentieths, so every column lands on the same pattern.
const ROW_PERIOD: float = 64.0 * 20.0
## The quad reaches this far past the view (world px).
const MARGIN: float = 64.0
## The debug keys' step (ui/debug_hud.gd).
const NUDGE: float = 0.1
## Wind samples across the view, per band.
const ROW: int = 24

## How hard it rains (0 dry, ~0.15 drizzle, ~0.4 moderate, ~0.7 heavy, 1 the worst). For testing
## until the weather drives it (RN3); the debug keys - and = step it.
@export_range(0, 1, 0.01) var intensity: float = 0.0
## The look's curves. Empty: content/weather/steady-rain.tres.
@export var def: WeatherDef
## The depth bands. Empty: far -800, mid -150, near +200 (RainBand.defaults).
@export var bands: Array[RainBand] = []

## The base settings now (RainLook.settings at the view's centre), for the HUD.
var look: Dictionary = {}
var _bands: Array[Band] = []
var _items: Array[Node2D] = []
var _rect: Rect2
var _area: Area


## One band's moving parts and its material (the bench drives these too).
class Band:
	extends RefCounted
	var def: RainBand
	var mat: ShaderMaterial
	var fall: float = 0.0
	var shear: float = 0.0
	var center: Vector2
	var has_center: bool = false
	var img: Image
	var tex: ImageTexture
	var row: PackedVector3Array
	## The bench's passing gust: (x in the band, width, extra gust factor); z 0: none.
	var bump: Vector3 = Vector3.ZERO
	var look: Dictionary = {}

	func _init(b: RainBand) -> void:
		def = b
		mat = ShaderMaterial.new()
		mat.shader = SHADER
		img = Image.create(ROW, 1, false, Image.FORMAT_RGBAH)
		tex = ImageTexture.create_from_image(img)
		mat.set_shader_parameter(&"wind_row", tex)

	## One frame: `view` the world rect shown, `k` the band's depth scale, `wind` the area's wind
	## settings, `t` the wind clock.
	func step(delta: float, weather: WeatherDef, rain: float, wind: Dictionary, view: Rect2, k: float, t: float) -> void:
		var c: Vector2 = view.get_center()
		var x0: float = Rain.band_point(view.position - Vector2(MARGIN, 0.0), c, k).x
		var x1: float = Rain.band_point(view.end + Vector2(MARGIN, 0.0), c, k).x
		row = Rain.wind_row(wind, x0, x1, c.y, t, ROW)
		if bump.z > 0.0:
			row = Rain.bumped(row, x0, x1, bump)
		look = RainLook.band(RainLook.settings(weather, rain, row[ROW / 2].x), def)
		fall = Rain.wrap_fall(fall + look.fall_speed * delta, def.cell.y)
		if has_center:
			shear = Rain.follow_shear(shear, tan(look.slant), center, c)
		center = c
		has_center = true
		for i: int in ROW:
			img.set_pixel(i, 0, Color(row[i].x, row[i].y, row[i].z, 1.0))
		tex.update(img)
		RainLook.set_on(mat, look)
		mat.set_shader_parameter(&"fall", fall)
		mat.set_shader_parameter(&"shear", shear)
		mat.set_shader_parameter(&"center", c)
		mat.set_shader_parameter(&"parallax", k)
		mat.set_shader_parameter(&"cell", def.cell)
		mat.set_shader_parameter(&"pattern_seed", def.pattern_seed)
		mat.set_shader_parameter(&"row_x", Vector2(x0, x1 - x0))
		var w: WeatherDef = weather if weather != null else RainLook.DEFAULT
		mat.set_shader_parameter(&"sheet", RainLook.sheet_strength(w, rain))
		mat.set_shader_parameter(&"veil", w.veil)
		mat.set_shader_parameter(&"veil_halftone", w.veil_halftone)


func _enter_tree() -> void:
	add_to_group(&"rain")
	_area = Area.current(self)
	if _area != null and not Engine.is_editor_hint():
		_area.weather_rain = self


func _exit_tree() -> void:
	if _area != null:
		if _area.weather_rain == self:
			_area.weather_rain = null
		for b: Band in _bands:
			_area.untrack_look(b.mat)


func _ready() -> void:
	top_level = true
	global_transform = Transform2D.IDENTITY
	if Engine.is_editor_hint():
		set_process(false)
		return
	var layers: Array = []  # [depth, z]
	if _area != null:
		for n: Node in _area.find_children("*", "DepthLayer", true, false):
			var l: DepthLayer = n
			layers.append([l.depth, l.z_index])
	for b: RainBand in (bands if not bands.is_empty() else RainBand.defaults()):
		var band: Band = Band.new(b)
		_bands.append(band)
		var item: Node2D = Node2D.new()
		item.name = "Band %d" % roundi(b.depth)
		item.z_as_relative = false
		item.z_index = z_for(b.depth, layers)
		item.material = band.mat
		item.draw.connect(_draw_band.bind(item))
		add_child(item)
		_items.append(item)
		if _area != null:
			_area.track_look_at(band.mat, b.depth)


func _process(delta: float) -> void:
	visible = intensity > 0.0
	if not visible:
		return
	var r: Rect2 = _area.view_rect() if _area != null else get_viewport().get_visible_rect()
	var cam: Camera2D = get_viewport().get_camera_2d()
	var v: float = float(cam.get(&"view")) if cam != null and cam.get(&"view") != null else r.size.y
	var wind: Dictionary = _area.wind() if _area != null else {}
	var t: float = Area.wind_clock()
	look = RainLook.settings(def, intensity, Area.wind_from(wind, r.get_center(), t).x)
	_rect = r.grow(MARGIN)
	for i: int in _bands.size():
		var b: Band = _bands[i]
		_items[i].visible = b.def.on
		if b.def.on:
			b.step(delta, def, intensity, wind, r, band_scale(b.def.depth, v, Tune.parallax), t)
			_items[i].queue_redraw()


func _draw_band(item: Node2D) -> void:
	if _rect.has_area():
		item.draw_rect(_rect, Color.WHITE)


## The scale of a band at `depth` (a decor layer's: depth × `parallax_mul`) for a view `view` high.
static func band_scale(depth: float, view: float, parallax_mul: float) -> float:
	return DepthLayer.depth_scale(DepthLayer.z_of(depth) * parallax_mul, view / DepthLayer.VIEW_PER_Z)


## The z for a band at `depth`: the z of the deepest layer behind it (it draws just in front, being
## later in the tree). `layers`: [depth, z] pairs. Nothing behind: just under the nearest layer.
static func z_for(depth: float, layers: Array) -> int:
	var best: Variant = null
	var lowest: Variant = null
	for l: Array in layers:
		if float(l[0]) <= depth and (best == null or float(l[0]) > float(best[0])):
			best = l
		if lowest == null or int(l[1]) < int(lowest[1]):
			lowest = l
	if best != null:
		return int(best[1])
	if lowest != null:
		return int(lowest[1]) - 1
	return clampi(roundi(depth / 4.0), -200, 200)


## The wind across a band: `n` samples of Area.wind_from from x0 to x1 at height y, each as
## (wind x, wind y, gust factor), the gust factor being the wind's strength over the steady
## strength (1: no gust; 0 with no wind).
static func wind_row(w: Dictionary, x0: float, x1: float, y: float, t: float, n: int) -> PackedVector3Array:
	var out: PackedVector3Array = []
	out.resize(n)
	var strength: float = float(w.get("strength", 0.0))
	for i: int in n:
		var x: float = lerpf(x0, x1, float(i) / maxf(1.0, n - 1.0))
		var v: Vector2 = Area.wind_from(w, Vector2(x, y), t)
		out[i] = Vector3(v.x, v.y, v.length() / strength if strength > 0.0 else 1.0)
	return out


## A row with one passing gust added at `bump` (x, width, extra gust factor): the bench's button.
static func bumped(row: PackedVector3Array, x0: float, x1: float, bump: Vector3) -> PackedVector3Array:
	var out: PackedVector3Array = row.duplicate()
	for i: int in out.size():
		var x: float = lerpf(x0, x1, float(i) / maxf(1.0, out.size() - 1.0))
		var add: float = bump.z * exp(-pow((x - bump.x) / maxf(bump.y, 1.0), 2.0))
		out[i] = Vector3(out[i].x * (1.0 + add), out[i].y * (1.0 + add), out[i].z + add)
	return out


## The point in a band at depth scale `parallax` that shows at world point `world` (the depth
## layers' maths: a layer at scale k shows its point L at center + (L - center) × k).
static func band_point(world: Vector2, center: Vector2, parallax: float) -> Vector2:
	return center + (world - center) / maxf(parallax, 0.0001)


## The shader's column coordinate for band point p.
static func shear_u(p: Vector2, slant_tan: float, center: Vector2, shear: float) -> float:
	return p.x - slant_tan * (p.y - center.y) - shear


## The shear after the view's centre moves from `from` to `to`, so shear_u at a world point stays
## the same (the rain stays put in the world).
static func follow_shear(shear: float, slant_tan: float, from: Vector2, to: Vector2) -> float:
	return shear + slant_tan * (to.y - from.y)


## `fall` kept small (float precision) without the pattern jumping.
static func wrap_fall(fall: float, cell_h: float) -> float:
	var period: float = ROW_PERIOD * cell_h
	return fmod(fall, period) if fall >= period else fall


## Every Rain in the tree a step harder or softer (the debug keys); the new intensity.
static func nudge(tree: SceneTree, by: float) -> float:
	var out: float = -1.0
	for n: Node in tree.get_nodes_in_group(&"rain"):
		var r: Rain = n as Rain
		if r != null:
			r.intensity = clampf(snappedf(r.intensity + by, 0.01), 0.0, 1.0)
			out = r.intensity
	return out


## The first Rain in the tree, or null (the HUD's readout).
static func first(tree: SceneTree) -> Rain:
	return tree.get_first_node_in_group(&"rain") as Rain
