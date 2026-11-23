@tool
extends "res://addons/workshop/workspace.gd"
## The Air bench (milestone A3): try a drawing in an atmosphere. One big copy at the depth slider's
## depth and three small ones (near, mid, far) side by side, all through the real
## AtmosphereDef.look() and the game's depth shader, over a sky colour. Every field is in the
## inspector beside this (sliders and colour pickers); changes show at once. Drag across the big
## copy for before / after (left of the line: the drawing as drawn). "Line mask" shows what is
## keyed as line, white on black. Save as writes a new .tres in content/atmospheres/; "From room"
## copies a room's atmosphere into this one.

const DEPTH_SHADER: String = "res://fx/depth.gdshader"
const MASK_SHADER: String = "res://fx/line_mask.gdshader"
const PNG_DIR: String = "res://img/backdrops"
const AIR_DIR: String = "res://content/atmospheres"
const ROOM_DIRS: PackedStringArray = ["res://rooms/world", "res://rooms/sandbox"]
const SMALL: PackedFloat32Array = [2.0, 8.0, 16.0]
const HELP: String = "Draw lines true black (opaque in the middle of the stroke); keep a little colour in the darkest fills so they aren't keyed as line; one transparent PNG per depth piece in img/backdrops/."
const SPLIT: Color = Color("#ffd447")

var _def: AtmosphereDef
var _tex: Texture2D
var _sky: ColorPickerButton
var _depth: HSlider
var _depth_label: Label
var _mode: OptionButton  ## 0 look, 1 line mask
var _big: Control
var _big_after: TextureRect
var _big_before: TextureRect
var _before_clip: Control
var _split: float = 0.0  ## share of the big copy's width shown as drawn
var _smalls: Array[TextureRect] = []
var _small_z: Array[SpinBox] = []
var _skies: Array[ColorRect] = []
var _mask_mat: ShaderMaterial


func _ready() -> void:
	super()
	_def = load(path) as AtmosphereDef if ResourceLoader.exists(path) else null
	if _def == null or view == null:
		return
	_build()
	var png: String = str(_opt("air_png", ""))
	if png == "" or not ResourceLoader.exists(png):
		png = _first_png()
	_set_picture(png)


func _opt(key: String, default: Variant) -> Variant:
	return (view.get(&"bench") as Dictionary).get(key, default)


func _put(key: String, value: Variant) -> void:
	(view.get(&"bench") as Dictionary)[key] = value
	view.call(&"save_bench")


func fill_toolbar(bar: HBoxContainer) -> void:
	_button(bar, "Picture…", "image", _pick_picture, "Pick a PNG to try (img/backdrops/)")
	_mode = OptionButton.new()
	_mode.add_item("Look")
	_mode.add_item("Line mask")
	_mode.tooltip_text = "Line mask: what the depth tint keys as line (white), from the Line key thresholds"
	_mode.item_selected.connect(func(_i: int) -> void: _refresh())
	bar.add_child(_mode)
	var rooms: MenuButton = MenuButton.new()
	rooms.text = "From room"
	rooms.tooltip_text = "Copy a room's atmosphere into this one (then Save, or Save as)"
	rooms.flat = false
	var pop: PopupMenu = rooms.get_popup()
	for p: String in room_paths():
		pop.add_item(p.get_file().get_basename())
		pop.set_item_metadata(pop.item_count - 1, p)
	pop.index_pressed.connect(func(i: int) -> void: _from_room(str(pop.get_item_metadata(i))))
	bar.add_child(rooms)
	_button(bar, "Save as…", "save", _save_as, "Save these settings as a new atmosphere in content/atmospheres/")
	super(bar)


# ---------------- layout ----------------

func _build() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	add_child(row)
	row.add_child(_label("Sky"))
	_sky = ColorPickerButton.new()
	_sky.custom_minimum_size = Vector2(48, 0)
	_sky.color = Color.html(str(_opt("air_sky", _def.far.to_html())))
	_sky.tooltip_text = "The colour behind the drawing (the room's backdrop)"
	_sky.color_changed.connect(func(c: Color) -> void:
		_put("air_sky", c.to_html())
		_refresh())
	row.add_child(_sky)
	row.add_child(_label("Depth"))
	_depth = HSlider.new()
	_depth.min_value = -AtmosphereDef.DEEP
	_depth.max_value = AtmosphereDef.DEEP
	_depth.step = 0.5
	_depth.value = float(_opt("air_depth", 8.0))
	_depth.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_depth.tooltip_text = "The big copy's depth: + behind the play layer, − in front"
	_depth.value_changed.connect(func(v: float) -> void:
		_put("air_depth", v)
		_refresh())
	row.add_child(_depth)
	_depth_label = _label("")
	_depth_label.custom_minimum_size = Vector2(56, 0)
	row.add_child(_depth_label)

	_big = Control.new()
	_big.custom_minimum_size = Vector2(0, 300)
	_big.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_big.clip_contents = true
	_big.mouse_default_cursor_shape = Control.CURSOR_HSPLIT
	_big.tooltip_text = "Drag across: left of the line is the drawing as drawn"
	_big.gui_input.connect(_on_big_input)
	_big.draw.connect(_draw_split)
	_big.resized.connect(_place_before)
	add_child(_big)
	var sky: ColorRect = _sky_rect()
	_big.add_child(sky)
	_big_after = _picture()
	_big.add_child(_big_after)
	_before_clip = Control.new()
	_before_clip.clip_contents = true
	_before_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big.add_child(_before_clip)
	_before_clip.add_child(_sky_rect())
	_big_before = _picture()
	_before_clip.add_child(_big_before)

	var smalls: HBoxContainer = HBoxContainer.new()
	smalls.add_theme_constant_override(&"separation", 8)
	add_child(smalls)
	for i: int in SMALL.size():
		var col: VBoxContainer = VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		smalls.add_child(col)
		var box: Control = Control.new()
		box.custom_minimum_size = Vector2(0, 140)
		box.clip_contents = true
		col.add_child(box)
		box.add_child(_sky_rect())
		var t: TextureRect = _picture()
		box.add_child(t)
		_smalls.append(t)
		var z: SpinBox = SpinBox.new()
		z.min_value = -AtmosphereDef.DEEP
		z.max_value = AtmosphereDef.DEEP
		z.step = 0.5
		z.prefix = "z"
		z.value = float(_opt("air_z%d" % i, SMALL[i]))
		z.value_changed.connect(func(v: float) -> void:
			_put("air_z%d" % i, v)
			_refresh())
		col.add_child(z)
		_small_z.append(z)

	var help: Label = _label(HELP)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(help)
	_mask_mat = ShaderMaterial.new()
	_mask_mat.shader = load(MASK_SHADER)


func _label(text: String) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.modulate = DIM
	return l


func _sky_rect() -> ColorRect:
	var r: ColorRect = ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skies.append(r)
	return r


func _picture() -> TextureRect:
	var t: TextureRect = TextureRect.new()
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load(DEPTH_SHADER)
	t.material = m
	return t


# The before copy fills the big view (not its clip), so the two line up pixel for pixel.
func _place_before() -> void:
	if _before_clip == null:
		return
	_before_clip.position = Vector2.ZERO
	_before_clip.size = Vector2(_big.size.x * _split, _big.size.y)
	_big_before.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_big_before.position = Vector2.ZERO
	_big_before.size = _big.size
	_big.queue_redraw()


func _on_big_input(e: InputEvent) -> void:
	var press: bool = e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and e.is_pressed()
	var drag: bool = e is InputEventMouseMotion and ((e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	if (press or drag) and _big.size.x > 0.0:
		_split = clampf((e as InputEventMouse).position.x / _big.size.x, 0.0, 1.0)
		_place_before()


func _draw_split() -> void:
	if _split > 0.0 and _split < 1.0:
		var x: float = _big.size.x * _split
		_big.draw_line(Vector2(x, 0), Vector2(x, _big.size.y), SPLIT, 1.0)


# ---------------- the look ----------------

func _process(_delta: float) -> void:
	# Every frame while shown: catches edits the inspector doesn't announce (a curve's points).
	if is_visible_in_tree():
		_refresh()


func _refresh() -> void:
	if _def == null or _big_after == null:
		return
	var mask: bool = _mode != null and _mode.selected == 1
	_depth_label.text = "z %s" % str(_depth.value)
	for r: ColorRect in _skies:
		r.color = Color.BLACK if mask else _sky.color
	_mask_mat.set_shader_parameter(&"line_lum", _def.line_lum)
	_mask_mat.set_shader_parameter(&"line_sat", _def.line_sat)
	_tint(_big_after, _depth.value, mask)
	_big_before.material = _mask_mat if mask else null
	for i: int in _smalls.size():
		_tint(_smalls[i], _small_z[i].value, mask)


func _tint(t: TextureRect, z: float, mask: bool) -> void:
	if mask:
		t.material = _mask_mat
		return
	if not t.material is ShaderMaterial or t.material == _mask_mat:
		var m: ShaderMaterial = ShaderMaterial.new()
		m.shader = load(DEPTH_SHADER)
		t.material = m
	var mat: ShaderMaterial = t.material
	AtmosphereDef.set_look(mat, _def.look(z))
	_def.set_fixed(mat, z)


# ---------------- picture, rooms, saving ----------------

func _first_png() -> String:
	if not DirAccess.dir_exists_absolute(PNG_DIR):
		return ""
	for f: String in DirAccess.get_files_at(PNG_DIR):
		if f.get_extension() == "png":
			return PNG_DIR.path_join(f)
	return ""


func _set_picture(p: String) -> void:
	_tex = load(p) as Texture2D if p != "" and ResourceLoader.exists(p) else null
	for t: TextureRect in [_big_after, _big_before] + _smalls:
		t.texture = _tex
	if _tex != null:
		_put("air_png", p)
	_refresh()


func _pick_picture() -> void:
	var d: EditorFileDialog = EditorFileDialog.new()
	d.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	d.access = EditorFileDialog.ACCESS_RESOURCES
	d.add_filter("*.png", "PNG")
	d.current_dir = PNG_DIR
	d.file_selected.connect(func(p: String) -> void:
		_set_picture(p)
		d.queue_free())
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_file_dialog()


## Rooms that can lend their atmosphere (rooms/world, rooms/sandbox).
static func room_paths() -> PackedStringArray:
	var out: PackedStringArray = []
	for dir: String in ROOM_DIRS:
		if DirAccess.dir_exists_absolute(dir):
			for f: String in DirAccess.get_files_at(dir):
				if f.get_extension() == "tscn":
					out.append(dir.path_join(f))
	return out


## A room scene's own atmosphere (its root's `atmosphere`), read without making the room.
static func room_atmosphere(room: String) -> AtmosphereDef:
	var ps: PackedScene = load(room) as PackedScene
	if ps == null:
		return null
	var st: SceneState = ps.get_state()
	for i: int in st.get_node_property_count(0):
		if st.get_node_property_name(0, i) == &"atmosphere":
			return st.get_node_property_value(0, i) as AtmosphereDef
	return null


## Copies every saved field of `from` onto `to` (curves copied, not shared).
static func copy_air(from: AtmosphereDef, to: AtmosphereDef) -> void:
	for p: Dictionary in from.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and int(p.usage) & PROPERTY_USAGE_STORAGE:
			var v: Variant = from.get(p.name)
			to.set(p.name, (v as Resource).duplicate(true) if v is Resource else v)


func _from_room(room: String) -> void:
	var a: AtmosphereDef = room_atmosphere(room)
	if a == null:
		view.call(&"say", "%s has no atmosphere of its own (it uses the default air)" % room.get_file())
		a = AtmosphereDef.new()
	copy_air(a, _def)
	view.call(&"inspect", _def, path.get_file())
	view.call(&"mark_edited")
	view.call(&"say", "Copied the air of %s" % room.get_file().get_basename())


func _save_as() -> void:
	DirAccess.make_dir_recursive_absolute(AIR_DIR)
	var d: EditorFileDialog = EditorFileDialog.new()
	d.file_mode = EditorFileDialog.FILE_MODE_SAVE_FILE
	d.access = EditorFileDialog.ACCESS_RESOURCES
	d.add_filter("*.tres", "Atmosphere")
	d.current_dir = AIR_DIR
	d.file_selected.connect(func(p: String) -> void:
		var copy: AtmosphereDef = AtmosphereDef.new()
		copy_air(_def, copy)
		var err: Error = ResourceSaver.save(copy, p)
		if err != OK:
			view.call(&"say", "Couldn't save %s (error %d)" % [p, err])
		else:
			EditorInterface.get_resource_filesystem().update_file(p)
			view.call(&"_reload")
			view.call(&"_open", p, true)
		d.queue_free())
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_file_dialog()
