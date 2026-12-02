extends Control

const STAGE_SIZE: Vector2i = Vector2i(1120, 540)
const DEMOS: Array[EffectDef] = [
	preload("res://tools/particles/motes.tres"),
	preload("res://tools/particles/ashfall.tres"),
	preload("res://tools/particles/dust_clouds.tres"),
	preload("res://tools/particles/odd_bubbles.tres"),
	preload("res://tools/particles/leaves.tres"),
	preload("res://tools/particles/ink_stream.tres"),
]
const ORIGINS: Array[Vector2] = [
	Vector2(560, 270), Vector2(510, 116), Vector2(500, 280),
	Vector2(560, 430), Vector2(260, 208), Vector2(500, 368),
]
const LESSONS: Array[String] = [
	"A box emitter seeds two layers. Long lifetimes, flow and a little wind keep the dots and glints drifting.",
	"A wide spawn box feeds falling sprites. Gravity pulls down while flow, drag and spin break up the fall.",
	"Wide, low-opacity ink wisps overlap across the stage. Reverse the wind to send the dust back across the frame.",
	"Large sprites rise at different speeds. A lateral wave gives them a slow wobble as their opacity fades.",
	"Spin tumbles the leaf sprites. Wind moves the whole field while flow and waves vary individual paths.",
	"Drips stretch along their velocity. Metaball and outline stages merge overlapping drips into a continuous-looking stream.",
]

var _index: int = 0
var _fx: Fx
var _viewport: SubViewport
var _grid: Node2D
var _emitter: Marker2D
var _preview: TextureRect
var _picker: OptionButton
var _lesson: Label
var _wind: HSlider
var _wind_label: Label
var _pause: CheckButton
var _raw: CheckButton


func _ready() -> void:
	var background: ColorRect = ColorRect.new()
	background.color = Color("#11151f")
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin: MarginContainer = MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 26)
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override(&"separation", 12)
	margin.add_child(layout)
	_label(layout, "Particle lab", 34)
	_build_controls(layout)
	_build_stage(layout)
	_lesson = _label(layout, "", 20)
	_lesson.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(layout, "Click or drag to move the emitter   ·   Space pauses   ·   R restarts   ·   1–6 select", 18)
	_select(0)


func _build_controls(layout: VBoxContainer) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	layout.add_child(row)
	_picker = OptionButton.new()
	_picker.custom_minimum_size.x = 190
	for demo: EffectDef in DEMOS:
		_picker.add_item(demo.name)
	_picker.item_selected.connect(_select)
	row.add_child(_picker)
	var restart: Button = Button.new()
	restart.text = "Restart"
	restart.pressed.connect(_restart_at_origin)
	row.add_child(restart)
	_pause = CheckButton.new()
	_pause.text = "Pause"
	_pause.toggled.connect(_set_paused)
	row.add_child(_pause)
	_raw = CheckButton.new()
	_raw.text = "Show raw drips"
	_raw.toggled.connect(func(_pressed: bool) -> void: _restart())
	row.add_child(_raw)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_wind_label = _label(row, "Wind: 55", 18)
	_wind = HSlider.new()
	_wind.min_value = -150.0
	_wind.max_value = 150.0
	_wind.value = 55.0
	_wind.custom_minimum_size.x = 155
	_wind.tooltip_text = "Horizontal wind strength. Negative values blow left."
	_wind.value_changed.connect(_set_wind)
	row.add_child(_wind)


func _build_stage(layout: VBoxContainer) -> void:
	_viewport = SubViewport.new()
	_viewport.size = STAGE_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_grid = Node2D.new()
	_grid.z_index = -10
	_grid.draw.connect(_draw_stage)
	_viewport.add_child(_grid)
	_emitter = Marker2D.new()
	_viewport.add_child(_emitter)
	_preview = TextureRect.new()
	_preview.texture = _viewport.get_texture()
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview.gui_input.connect(_move_emitter)
	layout.add_child(_preview)


func _draw_stage() -> void:
	_grid.draw_rect(Rect2(Vector2.ZERO, Vector2(STAGE_SIZE)), Color("#161e2b"))
	for x: int in range(0, STAGE_SIZE.x, 40):
		_grid.draw_line(Vector2(x, 0), Vector2(x, STAGE_SIZE.y), Color("#202d3d"))
	for y: int in range(0, STAGE_SIZE.y, 40):
		_grid.draw_line(Vector2(0, y), Vector2(STAGE_SIZE.x, y), Color("#202d3d"))
	_grid.draw_rect(Rect2(0, 470, STAGE_SIZE.x, 70), Color("#131a26"))
	_grid.draw_line(Vector2(0, 470), Vector2(STAGE_SIZE.x, 470), Color("#354658"), 2.0)
	_grid.draw_arc(_emitter.position, 10.0, 0.0, TAU, 20, Color("#6a8595"), 1.0, true)


func _select(index: int) -> void:
	_index = index
	_picker.select(index)
	_raw.visible = index == DEMOS.size() - 1
	_lesson.text = LESSONS[index]
	_restart_at_origin()


func _restart_at_origin() -> void:
	_emitter.position = ORIGINS[_index]
	_grid.queue_redraw()
	_restart()


func _restart() -> void:
	if is_instance_valid(_fx):
		_viewport.remove_child(_fx)
		_fx.queue_free()
	_fx = Fx.new()
	_viewport.add_child(_fx)
	_set_wind(_wind.value)
	_set_paused(_pause.button_pressed)
	var effect: EffectDef = DEMOS[_index]
	if _raw.visible and _raw.button_pressed:
		effect = effect.duplicate()
		effect.layers = [DEMOS[_index].layers[0]]
	_fx.play(effect, {"host": _emitter})


func _set_wind(value: float) -> void:
	_wind_label.text = "Wind: %d" % roundi(value)
	if is_instance_valid(_fx):
		_fx.wind = {
			"direction": 0.0 if value >= 0.0 else 180.0,
			"strength": absf(value),
			"gust": 0.5,
			"scale": 110.0,
			"speed": 65.0,
		}


func _set_paused(value: bool) -> void:
	if is_instance_valid(_fx):
		_fx.set_physics_process(not value)


func _move_emitter(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if not ((button != null and button.button_index == MOUSE_BUTTON_LEFT and button.pressed)
			or (motion != null and (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0)):
		return
	var stage: Vector2 = Vector2(STAGE_SIZE)
	var zoom: float = minf(_preview.size.x / stage.x, _preview.size.y / stage.y)
	if zoom <= 0.0:
		return
	var offset: Vector2 = (_preview.size - stage * zoom) / 2.0
	var mouse: InputEventMouse = event as InputEventMouse
	var point: Vector2 = (mouse.position - offset) / zoom
	if Rect2(Vector2.ZERO, stage).has_point(point):
		_emitter.position = point
		_grid.queue_redraw()


func _shortcut_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode >= KEY_1 and key.physical_keycode <= KEY_6:
		_select(key.physical_keycode - KEY_1)
	elif key.physical_keycode == KEY_R:
		_restart_at_origin()
	elif key.physical_keycode == KEY_SPACE and not _picker.get_popup().visible:
		_pause.button_pressed = not _pause.button_pressed
	else:
		return
	get_viewport().set_input_as_handled()


func _label(parent: Control, title: String, font_size: int) -> Label:
	var label: Label = Label.new()
	label.text = title
	label.add_theme_font_size_override(&"font_size", font_size)
	parent.add_child(label)
	return label
