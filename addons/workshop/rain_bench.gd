@tool
extends "res://addons/workshop/workspace.gd"
## The Rain bench (plans/rain.md RN1, RN2): the open weather's rain in its three depth bands
## (fx/rain.gdshader through Rain.Band, as in the game) over a backdrop, at an intensity, in a wind
## with the storm's boost on top (Area.wind_with_weather). The curves and the sheet settings are
## in the inspector beside this (WeatherDef); the readout shows what RainLook gives. Each band can
## be turned off; "Gust passing" sends one strong gust through. "Wind from area" copies an area's
## wind settings in. The bench has no atmosphere: the far bands get a stand-in haze of the sky.
## RN3: **Timeline** plays the weather's phases instead of the Rain slider: scrub it, or play it at
## 10×; the curve shows the rain (blue), the storm's wind (white) and big drops (gold), with a marker.

const ART: String = "res://img/backdrops/art8.png"
const BACKDROPS: PackedStringArray = ["Light sky", "Dark sky", "Rail's art"]
const SKIES: Array[Color] = [Color("#d9dbe0"), Color("#15131c")]
const BAND_NAMES: PackedStringArray = ["Far", "Mid", "Near"]
## Stand-in haze per band (the game takes the area's).
const HAZE: Array[float] = [0.45, 0.12, 0.0]
## The view height the bands parallax for (the game's normal camera).
const VIEW: float = 540.0
const GUST_WIDTH: float = 220.0
const GUST_EXTRA: float = 1.5

var _def: WeatherDef
var _box: Control
var _sky: ColorRect
var _art: TextureRect
var _back: OptionButton
var _readout: Label
var _rain_label: Label
var _sliders: Dictionary = {}  ## key → HSlider
var _bands: Array = []  ## Rain.Band
var _rects: Array[ColorRect] = []
var _toggles: Array[CheckBox] = []
var _gust_scale: float = 500.0
var _gust_speed: float = 240.0
var _gust_x: float = 0.0  ## the passing gust's x (box px from the box's left), while _gust_on
var _gust_on: bool = false
var _timeline: CheckBox
var _play: CheckBox
var _t_slider: HSlider
var _t_label: Label
var _curve: Control


func _ready() -> void:
	super()
	_def = load(path) as WeatherDef if ResourceLoader.exists(path) else null
	if _def == null or view == null:
		return
	_gust_scale = float(_opt("rain_gust_scale", 500.0))
	_gust_speed = float(_opt("rain_gust_speed", 240.0))
	_build()


func _opt(key: String, default: Variant) -> Variant:
	return (view.get(&"bench") as Dictionary).get(key, default)


func _put(key: String, value: Variant) -> void:
	(view.get(&"bench") as Dictionary)[key] = value
	view.call(&"save_bench")


func fill_toolbar(bar: HBoxContainer) -> void:
	_back = OptionButton.new()
	for b: String in BACKDROPS:
		_back.add_item(b)
	_back.tooltip_text = "What the rain falls over"
	_back.selected = clampi(int(_opt("rain_backdrop", 0)), 0, BACKDROPS.size() - 1)
	_back.item_selected.connect(func(i: int) -> void: _put("rain_backdrop", i))
	bar.add_child(_back)
	var areas: MenuButton = MenuButton.new()
	areas.text = "Wind from area"
	areas.tooltip_text = "Copy an area's wind (direction, strength, gusts) into the bench"
	areas.flat = false
	var pop: PopupMenu = areas.get_popup()
	for p: String in area_paths():
		pop.add_item(p.get_file().get_basename())
		pop.set_item_metadata(pop.item_count - 1, p)
	pop.index_pressed.connect(func(i: int) -> void: _wind_from(str(pop.get_item_metadata(i))))
	bar.add_child(areas)
	_button(bar, "Gust passing", "", _gust, "One strong gust moving through (downwind)")
	super(bar)


# ---------------- layout ----------------

func _build() -> void:
	var row: HBoxContainer = _row()
	_slider(row, "Rain", "rain_intensity", 0.0, 1.0, 0.01, 0.4, "0 dry, ~0.15 drizzle, ~0.4 moderate, ~0.7 heavy, 1 the worst")
	_rain_label = _label("")
	_rain_label.custom_minimum_size = Vector2(48, 0)
	row.add_child(_rain_label)
	for i: int in BAND_NAMES.size():
		var t: CheckBox = CheckBox.new()
		t.text = BAND_NAMES[i]
		t.button_pressed = bool(_opt("rain_band_%d" % i, true))
		t.toggled.connect(func(on: bool) -> void: _put("rain_band_%d" % i, on))
		row.add_child(t)
		_toggles.append(t)
	var tl: HBoxContainer = _row()
	_timeline = CheckBox.new()
	_timeline.text = "Timeline"
	_timeline.tooltip_text = "Play the weather's phases instead of the Rain slider"
	_timeline.button_pressed = bool(_opt("rain_timeline", false))
	_timeline.toggled.connect(func(on: bool) -> void: _put("rain_timeline", on))
	tl.add_child(_timeline)
	_play = CheckBox.new()
	_play.text = "Play ×10"
	tl.add_child(_play)
	_t_slider = HSlider.new()
	_t_slider.min_value = 0.0
	_t_slider.max_value = maxf(1.0, WeatherDef.length(_def))
	_t_slider.step = 0.1
	_t_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.add_child(_t_slider)
	_t_label = _label("")
	_t_label.custom_minimum_size = Vector2(200, 0)
	tl.add_child(_t_label)
	_curve = Control.new()
	_curve.custom_minimum_size = Vector2(0, 56)
	_curve.draw.connect(_draw_curve)
	add_child(_curve)
	var wind: HBoxContainer = _row()
	_slider(wind, "Wind", "rain_wind", 0.0, 1000.0, 1.0, 45.0, "The area's own wind (px/s); the storm's boost goes on top")
	_slider(wind, "Direction", "rain_direction", -180.0, 180.0, 1.0, 0.0, "Degrees: 0 right, 180 left, 90 down")
	_slider(wind, "Gusts", "rain_gust", 0.0, 1.0, 0.01, 0.8, "How much gusts add or take away (0: steady)")

	_box = Control.new()
	_box.custom_minimum_size = Vector2(0, 360)
	_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.clip_contents = true
	add_child(_box)
	_sky = ColorRect.new()
	_sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_sky)
	_art = TextureRect.new()
	_art.texture = load(ART) as Texture2D if ResourceLoader.exists(ART) else null
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_art)
	for b: RainBand in RainBand.defaults():
		var band: Rain.Band = Rain.Band.new(b)
		_bands.append(band)
		var r: ColorRect = ColorRect.new()
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.material = band.mat
		_box.add_child(r)
		_rects.append(r)

	_readout = _label("")
	_readout.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_readout)


func _row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	add_child(row)
	return row


func _slider(row: HBoxContainer, text: String, key: String, lo: float, hi: float, step: float, default: float,
		tip: String) -> void:
	row.add_child(_label(text))
	var s: HSlider = HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(_opt(key, default))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.tooltip_text = tip
	s.value_changed.connect(func(v: float) -> void: _put(key, v))
	row.add_child(s)
	_sliders[key] = s


func _label(text: String) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.modulate = DIM
	return l


func _value(key: String) -> float:
	return (_sliders[key] as HSlider).value


func _gust() -> void:
	_gust_on = true
	_gust_x = -GUST_WIDTH * 2.0 if cos(deg_to_rad(_value("rain_direction"))) >= 0.0 else _box.size.x + GUST_WIDTH * 2.0


# ---------------- the rain ----------------

func _process(delta: float) -> void:
	if _def == null or _box == null or not is_visible_in_tree():
		return
	var b: int = _back.selected if _back != null else 0
	_art.visible = b == 2 and _art.texture != null
	_sky.color = SKIES[clampi(b, 0, 1)]
	var rain: float = _value("rain_intensity")
	var level: float = rain
	var bias: float = 0.0
	var length: float = WeatherDef.length(_def)
	_t_slider.max_value = maxf(1.0, length)
	if _timeline.button_pressed and length > 0.0:
		if _play.button_pressed:
			_t_slider.value = fmod(_t_slider.value + delta * 10.0, length)
		var t_w: float = _t_slider.value
		rain = WeatherDef.rain_at(_def, t_w)
		level = WeatherDef.wind_level_at(_def, t_w)
		bias = WeatherDef.size_bias_at(_def, t_w)
		_t_label.text = "%d:%02d / %d:%02d  %s" % [int(t_w) / 60, int(t_w) % 60, int(length) / 60, int(length) % 60,
			WeatherDef.phase_name(_def, t_w)]
	else:
		_t_label.text = "" if length > 0.0 else "(no phases)"
	_curve.queue_redraw()
	_rain_label.text = "%.2f" % rain
	var area: Rect2 = _box.get_global_rect()
	var own: Dictionary = {}
	if _value("rain_wind") > 0.0:
		own = { "direction": _value("rain_direction"), "strength": _value("rain_wind"), "gust": _value("rain_gust"),
			"scale": _gust_scale, "speed": _gust_speed }
	var wind: Dictionary = Area.wind_with_weather(own, _def, level)
	var t: float = Area.wind_clock()
	if _gust_on:
		var dir: float = 1.0 if cos(deg_to_rad(_value("rain_direction"))) >= 0.0 else -1.0
		_gust_x += dir * maxf(float(wind.get("speed", 240.0)), 200.0) * delta
		_gust_on = _gust_x > -GUST_WIDTH * 3.0 and _gust_x < _box.size.x + GUST_WIDTH * 3.0
	var haze: Color = _sky.color
	for i: int in _bands.size():
		var band: Rain.Band = _bands[i]
		var on: bool = _toggles[i].button_pressed and rain > 0.0
		_rects[i].visible = on
		if not on:
			continue
		var k: float = Rain.band_scale(band.def.depth, VIEW, 1.0)
		band.bump = Vector3(Rain.band_point(Vector2(area.position.x + _gust_x, 0.0), area.get_center(), k).x,
			GUST_WIDTH / k, GUST_EXTRA) if _gust_on else Vector3.ZERO
		band.step(delta, _def, rain, wind, area, k, t, bias)
		band.mat.set_shader_parameter(&"color", haze)
		band.mat.set_shader_parameter(&"amount", HAZE[i])
	var s: Dictionary = RainLook.settings(_def, rain, Area.wind_from(wind, area.get_center(), t).x, bias)
	_readout.text = RainLook.describe(s) + "\nwind across now %.0f px/s (storm +%.0f)   sheets %.2f%s" % [
		Area.wind_from(wind, area.get_center(), t).x, _def.wind_boost * minf(level, 1.0),
		RainLook.sheet_strength(_def, rain), "   gust passing" if _gust_on else ""]


## The weather's curves over its length: rain (blue), the storm's wind (white), big drops (gold).
func _draw_curve() -> void:
	var size: Vector2 = _curve.size
	_curve.draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.25))
	var length: float = WeatherDef.length(_def)
	if length <= 0.0:
		return
	var n: int = maxi(2, int(size.x / 3.0))
	var colors: Array[Color] = [Color("#7fb8ff"), Color(1, 1, 1, 0.6), Color("#ffd447")]
	for which: int in 3:
		var pts: PackedVector2Array = []
		for i: int in n:
			var tt: float = length * i / (n - 1.0)
			var v: float = WeatherDef.rain_at(_def, tt) if which == 0 else WeatherDef.channel(_def, tt, which)
			pts.append(Vector2(size.x * i / (n - 1.0), size.y * (1.0 - clampf(v, 0.0, 1.0)) - 1.0))
		_curve.draw_polyline(pts, colors[which], 1.5 if which == 0 else 1.0)
	var acc: float = 0.0
	for p: WeatherPhase in _def.phases:  # phase boundaries
		acc += p.minutes * 60.0
		var x: float = size.x * acc / length
		_curve.draw_line(Vector2(x, 0), Vector2(x, size.y), Color(1, 1, 1, 0.12), 1.0)
	if _timeline.button_pressed:
		var mx: float = size.x * _t_slider.value / length
		_curve.draw_line(Vector2(mx, 0), Vector2(mx, size.y), Color("#ff5d8f"), 2.0)
	var sf: float = size.y * (1.0 - _def.sheet_from)
	_curve.draw_dashed_line(Vector2(0, sf), Vector2(size.x, sf), Color(1, 1, 1, 0.25), 1.0, 4.0)


# ---------------- wind from an area ----------------

## Areas that can lend their wind (areas/*.tscn, not the template).
static func area_paths() -> PackedStringArray:
	var out: PackedStringArray = []
	if DirAccess.dir_exists_absolute("res://areas"):
		for f: String in DirAccess.get_files_at("res://areas"):
			if f.get_extension() == "tscn" and not f.begins_with("_"):
				out.append("res://areas".path_join(f))
	out.sort()
	return out


## An area scene's root property, read without making the area (`default` when it isn't set).
static func area_value(area: String, prop: StringName, default: Variant) -> Variant:
	var ps: PackedScene = load(area) as PackedScene
	if ps == null:
		return default
	var st: SceneState = ps.get_state()
	for i: int in st.get_node_property_count(0):
		if st.get_node_property_name(0, i) == prop:
			return st.get_node_property_value(0, i)
	return default


func _wind_from(area: String) -> void:
	(_sliders["rain_wind"] as HSlider).value = float(area_value(area, &"wind_strength", 0.0))
	(_sliders["rain_direction"] as HSlider).value = float(area_value(area, &"wind_direction", 0.0))
	(_sliders["rain_gust"] as HSlider).value = float(area_value(area, &"gust_strength", 0.0))
	_gust_scale = float(area_value(area, &"gust_scale", 600.0))
	_gust_speed = float(area_value(area, &"gust_speed", 200.0))
	_put("rain_gust_scale", _gust_scale)
	_put("rain_gust_speed", _gust_speed)
	view.call(&"say", "Wind: %s's" % area.get_file().get_basename())
