@tool
extends "res://addons/workshop/workspace.gd"
## The Light bench (plans/light.md L0): a picture from img/ shown large through the light step and
## one point light (fx/light_bench.gdshader). Drag on the picture to move the light; the Time
## slider runs day → dusk → night. Every other setting is in the inspector beside this
## (LightBenchDef). View: lit / as drawn / line mask (what the key treats as line, white) / light
## only (what the point light adds). Picture, view, time and light position are remembered.

const SHADER: String = "res://fx/light_bench.gdshader"
const PNG_DIR: String = "res://img"
const HELP: String = "Drag on the picture to move the light. Lines: true black, opaque in the middle of the stroke. Dark fills need a little colour (saturation over the key's high end) or they key as line; check with Line mask."
const MARK: Color = Color("#ffd447")
const VIEWS: PackedStringArray = ["Lit", "As drawn", "Line mask", "Light only"]

var _def: LightBenchDef
var _mat: ShaderMaterial
var _pic: TextureRect
var _back: ColorRect
var _sky: ColorPickerButton
var _time: HSlider
var _time_label: Label
var _view: OptionButton
var _light_uv: Vector2 = Vector2(0.5, 0.4)
var _box: Control
var _zoom: float = 1.0  ## 1: the picture fits the box
var _pan: Vector2 = Vector2.ZERO  ## the picture's centre off the box's centre, box pixels
var _zoom_label: Label


func _ready() -> void:
	super()
	_def = load(path) as LightBenchDef if ResourceLoader.exists(path) else null
	if _def == null or view == null:
		return
	var uv: Variant = _opt("light_uv", null)
	if uv is Array and (uv as Array).size() == 2:
		_light_uv = Vector2(float(uv[0]), float(uv[1]))
	_build()
	var png: String = str(_opt("light_png", ""))
	if png == "" or not ResourceLoader.exists(png):
		png = first_png(PNG_DIR)
	_set_picture(png)


func _opt(key: String, default: Variant) -> Variant:
	return (view.get(&"bench") as Dictionary).get(key, default)


func _put(key: String, value: Variant) -> void:
	(view.get(&"bench") as Dictionary)[key] = value
	view.call(&"save_bench")


func fill_toolbar(bar: HBoxContainer) -> void:
	_button(bar, "Picture…", "image", _pick_picture, "Pick a PNG to light (img/)")
	_view = OptionButton.new()
	for v: String in VIEWS:
		_view.add_item(v)
	_view.tooltip_text = "Line mask: what the key treats as line (white). Light only: what the point light adds."
	_view.selected = clampi(int(_opt("light_view", 0)), 0, VIEWS.size() - 1)
	_view.item_selected.connect(func(i: int) -> void: _put("light_view", i))
	bar.add_child(_view)
	_button(bar, "Fit", "", _fit, "Fit the picture to the view (wheel zooms, right or middle drag pans)")
	_button(bar, "1:1", "", _actual, "One picture pixel per screen pixel")
	_zoom_label = _label("")
	bar.add_child(_zoom_label)
	super(bar)


# ---------------- layout ----------------

func _build() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	add_child(row)
	row.add_child(_label("Behind"))
	_sky = ColorPickerButton.new()
	_sky.custom_minimum_size = Vector2(48, 0)
	_sky.color = Color.html(str(_opt("light_sky", "#15131c")))
	_sky.tooltip_text = "The colour behind the picture"
	_sky.color_changed.connect(func(c: Color) -> void: _put("light_sky", c.to_html()))
	row.add_child(_sky)
	row.add_child(_label("Time"))
	_time = HSlider.new()
	_time.min_value = 0.0
	_time.max_value = 2.0
	_time.step = 0.01
	_time.value = float(_opt("light_time", 0.0))
	_time.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_time.tooltip_text = "Day (0) → dusk (1) → night (2)"
	_time.value_changed.connect(func(v: float) -> void: _put("light_time", v))
	row.add_child(_time)
	_time_label = _label("")
	_time_label.custom_minimum_size = Vector2(72, 0)
	row.add_child(_time_label)

	var box: Control = Control.new()
	_box = box
	box.custom_minimum_size = Vector2(0, 360)
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.clip_contents = true
	box.mouse_default_cursor_shape = Control.CURSOR_CROSS
	box.gui_input.connect(_on_input)
	add_child(box)
	_back = ColorRect.new()
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_back)
	_pic = TextureRect.new()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_SCALE  # placed by _process at _drawn()
	_pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load(SHADER)
	_pic.material = _mat
	box.add_child(_pic)
	var marks: Control = Control.new()
	marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(func() -> void: _draw_light(marks))
	box.add_child(marks)
	_pic.set_meta(&"marks", marks)

	var help: Label = _label(HELP)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(help)


func _label(text: String) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.modulate = DIM
	return l


## Where the picture is drawn inside its box (keep aspect, centred): Rect2 in box pixels.
static func fit_rect(box: Vector2, tex: Vector2) -> Rect2:
	if tex.x <= 0.0 or tex.y <= 0.0:
		return Rect2(Vector2.ZERO, box)
	var s: float = minf(box.x / tex.x, box.y / tex.y)
	var size: Vector2 = tex * s
	return Rect2((box - size) * 0.5, size)


## The fitted rect scaled by `zoom` about its centre, then moved by `pan`.
static func zoom_rect(fit: Rect2, zoom: float, pan: Vector2) -> Rect2:
	var size: Vector2 = fit.size * zoom
	return Rect2(fit.get_center() + pan - size * 0.5, size)


## The pan that keeps the picture point under `at` still when the zoom goes from `zoom` to `to`.
static func pan_for_zoom(fit: Rect2, zoom: float, pan: Vector2, to: float, at: Vector2) -> Vector2:
	var r: Rect2 = zoom_rect(fit, zoom, pan)
	var uv: Vector2 = (at - r.position) / r.size
	var size: Vector2 = fit.size * to
	return at - uv * size + size * 0.5 - fit.get_center()


func _fit_rect() -> Rect2:
	return fit_rect(_box.size, _pic.texture.get_size() if _pic.texture != null else Vector2.ZERO)


func _drawn() -> Rect2:
	return zoom_rect(_fit_rect(), _zoom, _pan)


func _zoom_to(to: float, at: Vector2) -> void:
	to = clampf(to, 0.25, 32.0)
	_pan = pan_for_zoom(_fit_rect(), _zoom, _pan, to, at)
	_zoom = to


func _fit() -> void:
	_zoom = 1.0
	_pan = Vector2.ZERO


func _actual() -> void:
	var f: Rect2 = _fit_rect()
	if _pic.texture != null and f.size.x > 0.0:
		_zoom_to(_pic.texture.get_size().x / f.size.x, _box.size * 0.5)


## Wheel zooms about the cursor; right or middle drag pans; left press or drag moves the light
## (the release remembers where).
func _on_input(e: InputEvent) -> void:
	var mb: InputEventMouseButton = e as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom_to(_zoom * (1.15 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), mb.position)
		return
	var mm: InputEventMouseMotion = e as InputEventMouseMotion
	if mm != null and (mm.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE)) != 0:
		_pan += mm.relative
		return
	if e is InputEventMagnifyGesture:
		_zoom_to(_zoom * (e as InputEventMagnifyGesture).factor, (e as InputEventMagnifyGesture).position)
		return
	if e is InputEventPanGesture:
		_pan -= (e as InputEventPanGesture).delta * 8.0
		return
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
		_put("light_uv", [_light_uv.x, _light_uv.y])
		return
	var press: bool = mb != null and mb.button_index == MOUSE_BUTTON_LEFT
	var drag: bool = e is InputEventMouseMotion and ((e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	var r: Rect2 = _drawn()
	if (press or drag) and r.size.x > 0.0 and r.size.y > 0.0:
		_light_uv = ((e as InputEventMouse).position - r.position) / r.size


func _draw_light(c: Control) -> void:
	if _def == null or not _def.light_on or _pic.texture == null:
		return
	var r: Rect2 = _drawn()
	var at: Vector2 = r.position + _light_uv * r.size
	var s: float = r.size.x / _pic.texture.get_size().x
	c.draw_arc(at, _def.radius * s, 0.0, TAU, 96, Color(MARK, 0.35), 1.0)
	c.draw_circle(at, 5.0, MARK)
	c.draw_arc(at, 8.0, 0.0, TAU, 24, Color.BLACK, 1.5)


# ---------------- the look ----------------

func _process(_delta: float) -> void:
	# Every frame while shown: catches inspector edits on the sub-resources too.
	if _def == null or _pic == null or not is_visible_in_tree():
		return
	var t: float = _time.value
	_time_label.text = "%s %.2f" % [["day", "dusk", "night"][clampi(roundi(t), 0, 2)], t]
	_back.color = Color.BLACK if _view != null and _view.selected >= 2 else _sky.color
	_def.set_on(_mat, t)
	_mat.set_shader_parameter(&"view", _view.selected if _view != null else 0)
	_mat.set_shader_parameter(&"light_uv", _light_uv)
	var r: Rect2 = _drawn()
	_pic.position = r.position
	_pic.size = r.size
	if _zoom_label != null and _pic.texture != null:
		_zoom_label.text = "%d%%" % roundi(100.0 * r.size.x / _pic.texture.get_size().x)
	(_pic.get_meta(&"marks") as Control).queue_redraw()


# ---------------- picture ----------------

## The first PNG under `dir` (depth first, sorted), or "".
static func first_png(dir: String) -> String:
	if not DirAccess.dir_exists_absolute(dir):
		return ""
	var files: PackedStringArray = DirAccess.get_files_at(dir)
	files.sort()
	for f: String in files:
		if f.get_extension() == "png":
			return dir.path_join(f)
	var dirs: PackedStringArray = DirAccess.get_directories_at(dir)
	dirs.sort()
	for d: String in dirs:
		var p: String = first_png(dir.path_join(d))
		if p != "":
			return p
	return ""


func _set_picture(p: String) -> void:
	_pic.texture = load(p) as Texture2D if p != "" and ResourceLoader.exists(p) else null
	if _pic.texture != null:
		_put("light_png", p)
		view.call(&"say", p.trim_prefix("res://"))


func _pick_picture() -> void:
	var d: EditorFileDialog = EditorFileDialog.new()
	d.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	d.access = EditorFileDialog.ACCESS_RESOURCES
	d.add_filter("*.png", "PNG")
	d.current_dir = str(_opt("light_png", PNG_DIR + "/x")).get_base_dir()
	d.file_selected.connect(func(p: String) -> void:
		_set_picture(p)
		d.queue_free())
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_file_dialog()
