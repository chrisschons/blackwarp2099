@tool
extends "res://addons/workshop/workspace.gd"
## The Rain bench (plans/rain.md RN1): the open weather's rain (fx/rain.gdshader, through
## RainLook) over a backdrop, at an intensity, in a wind. The curves are in the inspector beside
## this (WeatherDef); the readout shows what RainLook gives at this intensity. "Wind from area"
## copies an area's wind settings in.

const SHADER: String = "res://fx/rain.gdshader"
const ART: String = "res://img/backdrops/art8.png"
const BACKDROPS: PackedStringArray = ["Light sky", "Dark sky", "Rail's art"]
const SKIES: Array[Color] = [Color("#d9dbe0"), Color("#15131c")]
const CELL: Vector2 = Vector2(9, 90)

var _def: WeatherDef
var _mat: ShaderMaterial
var _box: Control
var _sky: ColorRect
var _art: TextureRect
var _rain: ColorRect
var _back: OptionButton
var _readout: Label
var _rain_label: Label
var _sliders: Dictionary = {}  ## key → HSlider
var _fall: float = 0.0
var _gust_scale: float = 500.0
var _gust_speed: float = 240.0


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
	super(bar)


# ---------------- layout ----------------

func _build() -> void:
	var row: HBoxContainer = _row()
	_slider(row, "Rain", "rain_intensity", 0.0, 1.0, 0.01, 0.4, "0 dry, ~0.15 drizzle, ~0.4 moderate, ~0.7 heavy, 1 the worst")
	_rain_label = _label("")
	_rain_label.custom_minimum_size = Vector2(48, 0)
	row.add_child(_rain_label)
	var wind: HBoxContainer = _row()
	_slider(wind, "Wind", "rain_wind", 0.0, 1000.0, 1.0, 45.0, "Wind strength (px/s)")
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
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER)
	_rain = ColorRect.new()
	_rain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rain.material = _mat
	_box.add_child(_rain)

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


# ---------------- the rain ----------------

func _process(delta: float) -> void:
	if _def == null or _rain == null or not is_visible_in_tree():
		return
	var b: int = _back.selected if _back != null else 0
	_art.visible = b == 2 and _art.texture != null
	_sky.color = SKIES[clampi(b, 0, 1)]
	var rain: float = _value("rain_intensity")
	_rain_label.text = "%.2f" % rain
	var center: Vector2 = _rain.get_global_rect().get_center()
	var wind: Vector2 = Area.wind_at(center, Area.wind_clock(), _value("rain_direction"), _value("rain_wind"),
		_value("rain_gust"), _gust_scale, _gust_speed)
	var s: Dictionary = RainLook.settings(_def, rain, wind.x)
	_fall = Rain.wrap_fall(_fall + s.fall_speed * delta, CELL.y)
	RainLook.set_on(_mat, s)
	_mat.set_shader_parameter(&"fall", _fall)
	_mat.set_shader_parameter(&"shear", 0.0)
	_mat.set_shader_parameter(&"center", center)
	_mat.set_shader_parameter(&"parallax", 1.0)
	_mat.set_shader_parameter(&"cell", CELL)
	_rain.visible = rain > 0.0
	_readout.text = RainLook.describe(s) + "\nwind across now %.0f px/s" % wind.x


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
