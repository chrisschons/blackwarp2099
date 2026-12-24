@tool
class_name Rain
extends Node2D
## Rain (plans/rain.md RN1, RN2): three depth bands of streaks (far, mid, near; `bands`), each drawn
## by fx/rain.gdshader on a quad covering the view, parallaxing like a depth layer at its depth and
## taking that depth's light and haze. It shows the area's rain (Area.rain_now: the world's weather
## × the area's exposure, or its override) with the weather's look (RainLook). Put one in each
## outdoor area; each band draws just in front of the deepest layer behind it. While it rains the
## area's wind gets the storm's boost (Area.wind), and the rain reads that same wind across the view
## (wind_row), so its gusts and sheets are the smoke's gusts. Only draws while playing.
##
## Staying in the world: each band's `shear` moves with the camera (follow_shear) so a drop keeps
## its place as you fly around, and `fall` is added up and wraps without a jump. The rain stops at
## a water surface (surface_under).
##
## RN4, near the camera (the play layer's solids in view): splashes on edges facing up (and a mist
## in heavy rain), drips under overhangs that follow how wet things are (so they go on after the
## rain), tiny pokes and rings on the water, and three sound loops crossfaded by the rain (louder in
## a sheet, muffled when the area is only partly exposed). Splashes and drips share one cap.
##
## Dust: in heavier rain, big soft clouds (content/effects/rain-dust.tres, img/dust-bit.png) blow
## with the wind behind the rain, parallaxing at `dust_depth` and taking that depth's light and haze.

const SHADER: Shader = preload("res://fx/rain.gdshader")
const BLUR_SHADER: Shader = preload("res://fx/rain_blur.gdshader")
## Below this many px the blur isn't drawn.
const BLUR_MIN: float = 0.1
## `fall` wraps after this many cell heights: the shader's row hash repeats every 64 rows and the
## column speeds are twentieths, so every column lands on the same pattern.
const ROW_PERIOD: float = 64.0 * 20.0
## The quad reaches this far past the view (world px).
const MARGIN: float = 64.0
## Wind (and water surface) samples across the view, per band.
const ROW: int = 64
## The row's water channel where there's no water under a column (px below the view's centre).
const NO_WATER: float = 30000.0
const SPLASH: EffectDef = preload("res://content/effects/rain-splash.tres")
const MIST: EffectDef = preload("res://content/effects/rain-mist.tres")
const DRIPS: EffectDef = preload("res://content/effects/drips.tres")
const WATER_SPLASH: EffectDef = preload("res://content/effects/rain-water-splash.tres")
const DUST: EffectDef = preload("res://content/effects/rain-dust.tres")
const DEPTH_SHADER: Shader = preload("res://fx/depth.gdshader")
## Splashes and drips a second, at most (the cap drops splashes first).
const SURFACE_CAP: float = 160.0
## Water pokes a frame, at most.
const POKES_MAX: int = 40
## Small splashes on water: at most this many a second (and this many at once), whatever the rate.
const WATER_SPLASH_RATE: float = 40.0
const WATER_SPLASH_BURST: float = 8.0
const LOOPS: Array[StringName] = [&"rain_light", &"rain_steady", &"rain_heavy"]
## The bus the rain's loops play on (made here: a low-pass, sent to SFX).
const BUS: StringName = &"Rain"

## A look of its own (RainLook's curves). Empty: the weather's.
@export var def: WeatherDef
## The depth bands. Empty: far -800, mid -150, near +200 (RainBand.defaults).
@export var bands: Array[RainBand] = []
## The rain blurs every layer behind the play layer (depth < 0) by the weather's `blur_max`.
@export var blur_back: bool = true
@export_group("Dust")
## Big soft dust clouds blowing behind the rain as it gets heavy (content/effects/rain-dust.tres).
@export var dust: bool = true
## Like a layer's name: it parallaxes and hazes as a layer at this depth (behind the mid band).
@export_range(-1000, 1000, 10) var dust_depth: float = -600.0
## The dust fades in from this `rain` to full at `dust_full` (smooth between).
@export_range(0, 1, 0.01) var dust_from: float = 0.45
@export_range(0, 1, 0.01) var dust_full: float = 0.9
## How big the clouds draw: × the effect's sprite size (10: a 256 px picture about 2600 px across).
@export_range(0.1, 40, 0.1) var dust_scale: float = 10.0
## × the effect's rate at full.
@export_range(0, 10, 0.05) var dust_amount: float = 1.0

## How hard it rains here now (0 dry, ~0.15 drizzle, ~0.4 moderate, ~0.7 heavy, 1 the worst).
var intensity: float = 0.0
## The base settings now (RainLook.settings at the view's centre), for the HUD.
var look: Dictionary = {}
var _bands: Array[Band] = []
var _items: Array[Node2D] = []
var _rect: Rect2
var _area: Area
var _blur: Node2D  ## the blur over the layers behind 0 (null: none)
var _blur_mat: ShaderMaterial
var _splash: AmbientEffect
var _mist: AmbientEffect
var _drips: AmbientEffect
var _dust: AmbientEffect
var _dust_mat: ShaderMaterial
var _poke_acc: float = 0.0
var _water_splash_acc: float = 0.0
var _water_splash_fx: FxBudget = FxBudget.new(WATER_SPLASH_RATE, WATER_SPLASH_BURST)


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
	func step(delta: float, weather: WeatherDef, rain: float, wind: Dictionary, view: Rect2, k: float, t: float,
			bias: float = 0.0, waters: Array[Water] = []) -> void:
		var c: Vector2 = view.get_center()
		var x0: float = Rain.band_point(view.position - Vector2(MARGIN, 0.0), c, k).x
		var x1: float = Rain.band_point(view.end + Vector2(MARGIN, 0.0), c, k).x
		row = Rain.wind_row(wind, x0, x1, c.y, t, ROW)
		if bump.z > 0.0:
			row = Rain.bumped(row, x0, x1, bump)
		look = RainLook.band(RainLook.settings(weather, rain, row[ROW / 2].x, bias), def)
		fall = Rain.wrap_fall(fall + look.fall_speed * delta, def.cell.y)
		if has_center:
			shear = Rain.follow_shear(shear, tan(look.slant), center, c)
		center = c
		has_center = true
		for i: int in ROW:
			var wx: float = c.x + (lerpf(x0, x1, float(i) / (ROW - 1.0)) - c.x) * k  # the column's world x
			img.set_pixel(i, 0, Color(row[i].x, row[i].y, row[i].z, Rain.surface_under(waters, wx, c.y)))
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


func _exit_tree() -> void:
	if _area != null:
		for b: Band in _bands:
			_area.untrack_look(b.mat)
		if _dust_mat != null:
			_area.untrack_look(_dust_mat)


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
		item.z_index = RenderingServer.CANVAS_ITEM_Z_MAX - 1 if b.over_all else z_for(b.depth, layers)
		item.material = band.mat
		item.draw.connect(_draw_band.bind(item))
		add_child(item)
		_items.append(item)
		if _area != null:
			_area.track_look_at(band.mat, b.depth)
	if blur_back:
		_make_blur(layers)
	_splash = _surface(SPLASH, 400)
	_mist = _surface(MIST, 120)
	_drips = _surface(DRIPS, 200)
	if dust:
		_make_dust(layers)
	ensure_bus()


## The dust emitter: first in the tree so at the same z it draws behind the bands, with the depth
## shader for its depth's light and haze. Its copy of the effect gets its box each frame.
func _make_dust(layers: Array) -> void:
	_dust = AmbientEffect.new()
	_dust.name = "Dust"
	_dust.effect = DUST.duplicate(true)
	var L: EffectLayer = _dust.effect.layers[0]
	L.size *= dust_scale
	L.size_plus *= dust_scale
	L.grow *= dust_scale
	_dust.sleep_off_screen = false
	_dust.cap = 80
	_dust.rate_scale = 0.0
	_dust.z_as_relative = false
	_dust.z_index = z_for(dust_depth, layers)
	_dust_mat = ShaderMaterial.new()
	_dust_mat.shader = DEPTH_SHADER
	_dust.material = _dust_mat
	add_child(_dust)
	move_child(_dust, 0)
	if _area != null:
		_area.track_look_at(_dust_mat, dust_depth)


## An emitter on the play layer's solids in view, its rate set each frame.
func _surface(fx: EffectDef, cap: int) -> AmbientEffect:
	var a: AmbientEffect = AmbientEffect.new()
	a.effect = fx
	a.from_solids = true
	a.hit_solids = fx == DRIPS
	a.cap = cap
	a.rate_scale = 0.0
	add_child(a)
	return a


func _process(delta: float) -> void:
	intensity = _area.rain_now() if _area != null else 0.0
	var weather: WeatherDef = def if def != null else (_area.weather_now() if _area != null else RainLook.DEFAULT)
	var r: Rect2 = _area.view_rect() if _area != null else get_viewport().get_visible_rect()
	_surfaces(weather, intensity, _area.wet_now() if _area != null else 0.0)
	_sound(weather, intensity)
	_dust_step(r)
	var raining: bool = intensity > 0.0
	for i: int in _items.size():
		_items[i].visible = raining and _bands[i].def.on and RainBand.fade(_bands[i].def, intensity) > 0.0
	var blur: float = RainLook.blur(weather, intensity) if raining else 0.0
	if _blur != null:
		_blur.visible = blur >= BLUR_MIN
		_blur_mat.set_shader_parameter(&"radius", blur)
	if not raining:
		return
	_on_water(delta, weather, intensity, r)
	var cam: Camera2D = get_viewport().get_camera_2d()
	var v: float = float(cam.get(&"view")) if cam != null and cam.get(&"view") != null else r.size.y
	var wind: Dictionary = _area.wind() if _area != null else {}
	var t: float = Area.wind_clock()
	var bias: float = _area.size_bias_now()
	look = RainLook.settings(weather, intensity, Area.wind_from(wind, r.get_center(), t).x, bias)
	_rect = r.grow(MARGIN)
	if _blur != null and _blur.visible:
		_blur.queue_redraw()
	for i: int in _bands.size():
		var b: Band = _bands[i]
		if _items[i].visible:
			b.step(delta, weather, intensity, wind, r, band_scale(b.def.depth, v, Tune.parallax), t, bias, _area.waters)
			_items[i].queue_redraw()
		else:
			b.has_center = false  # coming back, the shear starts fresh instead of jumping


## The dust's rate by the rain, and its space parallaxing like a layer at `dust_depth` (a point L in
## it shows at centre + (L − centre) × k), its box covering the view in that space.
func _dust_step(view: Rect2) -> void:
	if _dust == null:
		return
	_dust.rate_scale = dust_amount * dust_fade(intensity, dust_from, dust_full)
	var cam: Camera2D = get_viewport().get_camera_2d()
	var v: float = float(cam.get(&"view")) if cam != null and cam.get(&"view") != null else view.size.y
	var k: float = maxf(band_scale(dust_depth, v, Tune.parallax), 0.0001)
	var c: Vector2 = view.get_center()
	_dust.transform = Transform2D(0.0, Vector2(k, k), 0.0, c * (1.0 - k))
	_dust.set_emit_at(c)
	var L: EffectLayer = _dust.effect.layers[0]
	var reach: float = L.size + L.size_plus  # (so a cloud can start just off screen)
	L.from_size = view.size / k + Vector2(reach, reach) * 2.0


## How much dust at this `rain`: 0 up to `from`, 1 from `full` on, smooth between.
static func dust_fade(rain: float, from: float, full: float) -> float:
	if rain <= from:
		return 0.0
	return smoothstep(from, maxf(full, from + 0.0001), rain)


## Splashes (and mist) on edges facing up by the rain, drips under overhangs by how wet it is.
func _surfaces(weather: WeatherDef, rain: float, wet: float) -> void:
	if _splash == null:
		return
	var up: float = _splash.edge_length() / 100.0
	var rates: Vector2 = RainLook.surface_rates(RainLook.splash_rate(weather, rain) * up,
		RainLook.drip_rate(weather, wet) * _drips.edge_length() / 100.0, SURFACE_CAP)
	_splash.rate_scale = rates.x  # (rain-splash's layer rates are per splash)
	_mist.rate_scale = RainLook.mist(weather, rain) * up
	_drips.rate_scale = rates.y / maxf(DRIPS.layers[0].rate, 0.01)


## Tiny pokes on the water in view and regular small splashes (white dots rising), by the rain.
func _on_water(delta: float, weather: WeatherDef, rain: float, view: Rect2) -> void:
	if _area == null:
		return
	_water_splash_fx.refill(delta)
	var strength: float = RainLook.water_poke(weather, rain)
	var power: float = RainLook.water_splash_power(weather, rain, _area.size_bias_now())
	for w: Water in _area.waters:
		var a: float = maxf(view.position.x, (w.global_transform * Vector2(w.left, 0.0)).x)
		var b: float = minf(view.end.x, (w.global_transform * Vector2(w.right, 0.0)).x)
		if b <= a:
			continue
		_poke_acc += RainLook.water_poke_rate(weather, rain) * (b - a) / 100.0 * delta
		var n: int = mini(int(_poke_acc), POKES_MAX)
		_poke_acc -= int(_poke_acc)
		for i: int in n:
			var gx: float = randf_range(a, b)
			w.disturb(w.local_x(gx), 14.0, strength)
		_water_splash_acc += RainLook.water_splash_rate(weather, rain) * (b - a) / 100.0 * delta
		var m: int = int(_water_splash_acc)
		_water_splash_acc -= m
		for i: int in m:
			if _water_splash_fx.take():
				var gx: float = randf_range(a, b)
				water_splash(Vector2(gx, w.surface_global(gx)), power)


## One small rain splash on water at `at`: a few white dots rising off the surface and fading.
static func water_splash(at: Vector2, power: float) -> void:
	var c: Combat = Combat.current
	if c == null:
		return
	c.fx.play(WATER_SPLASH, { "at": at, "dir": Vector2.UP, "power": 0.6 + 2.0 * power,
		"count": 3 + roundi(power * 8.0) })


## The three loops, crossfaded by the rain, a little louder in a sheet near the player, muffled when
## the area is only partly exposed.
func _sound(weather: WeatherDef, rain: float) -> void:
	var g: Vector3 = RainLook.loop_gains(rain)
	if rain > 0.0 and _area != null:
		var p: Player = Combat.current.player if Combat.current != null else null
		var w: Dictionary = _area.wind()
		if p != null and not w.is_empty() and float(w.strength) > 0.0:
			var gust: float = Area.wind_from(w, p.global_position, Area.wind_clock()).length() / float(w.strength)
			g *= 1.0 + 0.4 * RainLook.sheet_strength(weather, rain) * clampf(gust - 1.0, 0.0, 1.0)
		_muffle(RainLook.muffle_hz(_area.rain_exposure))
	for i: int in LOOPS.size():
		var key: String = "rain:%s" % LOOPS[i]
		var on: bool = g[i] > 0.01
		Sfx.hold(key, LOOPS[i], on)
		if on:
			Sfx.hold_gain(key, g[i])


## The Rain bus: a low-pass sent to SFX (so the SFX volume setting covers it).
static func ensure_bus() -> void:
	if AudioServer.get_bus_index(BUS) >= 0:
		return
	AudioServer.add_bus()
	var i: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, BUS)
	AudioServer.set_bus_send(i, &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master")
	var lp: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(i, lp)


static func _muffle(hz: float) -> void:
	var i: int = AudioServer.get_bus_index(BUS)
	if i < 0 or AudioServer.get_bus_effect_count(i) == 0:
		return
	var lp: AudioEffectLowPassFilter = AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter
	if lp != null and not is_equal_approx(lp.cutoff_hz, hz):
		lp.cutoff_hz = hz


## The blur: a fresh screen copy, then a quad reading it, both at the z of the nearest layer behind
## the play layer (later in the tree than the layers, so they draw just after it). No layer behind
## 0: no blur.
func _make_blur(layers: Array) -> void:
	var z: Variant = blur_z(layers)
	if z == null:
		return
	var copy: BackBufferCopy = BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	copy.z_as_relative = false
	copy.z_index = int(z)
	add_child(copy, false, INTERNAL_MODE_FRONT)
	_blur_mat = ShaderMaterial.new()
	_blur_mat.shader = BLUR_SHADER
	_blur = Node2D.new()
	_blur.name = "Blur"
	_blur.z_as_relative = false
	_blur.z_index = int(z)
	_blur.material = _blur_mat
	_blur.visible = false
	_blur.draw.connect(_draw_band.bind(_blur))
	add_child(_blur, false, INTERNAL_MODE_FRONT)


## The z the blur draws at: the nearest layer's with depth < 0 (`layers`: [depth, z]); null: none.
static func blur_z(layers: Array) -> Variant:
	var best: Variant = null
	for l: Array in layers:
		if float(l[0]) < 0.0 and (best == null or float(l[0]) > float(best[0])):
			best = l
	return int(best[1]) if best != null else null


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


## The water's surface under world x, as y below `center_y` (NO_WATER where there's none): the
## rain stops at it.
static func surface_under(waters: Array[Water], wx: float, center_y: float) -> float:
	var best: float = NO_WATER
	for w: Water in waters:
		if is_instance_valid(w) and w.spans(wx):
			best = minf(best, w.surface_global(wx) - center_y)
	return best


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


## The first Rain in the tree, or null (the HUD's readout).
static func first(tree: SceneTree) -> Rain:
	return tree.get_first_node_in_group(&"rain") as Rain
