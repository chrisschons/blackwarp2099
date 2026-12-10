extends Node2D

const CANVAS := Vector2(1228, 1128)
const PANEL_SIZE := Vector2(364, 455)
const INK_PANEL := Vector2(68, 190)
const SMOKE_PANEL := Vector2(458, 190)
const OUTLINED_SMOKE_PANEL := Vector2(848, 190)
const BILLOWY_SMOKE_PANEL := Vector2(68, 663)
const STEADY_SMOKE_PANEL := Vector2(458, 663)
const LIGHTNING_PANEL := Vector2(848, 663)
const CORKSCREW_PANEL := Vector2(68, 190)
const FAN_PANEL := Vector2(458, 190)
const PULSING_PANEL := Vector2(848, 663)
const OUTLINED_SMOKE_SHADER := preload("res://tools/ink_smoke_lightning/outlined_smoke.gdshader")
const PAPER := Color("#ded8c8")
const INK := Color("#202331")
const DARK := Color("#171f2b")
const TEXT := Color("#eeeef3")
const MUTED := Color("#b0b9ca")
const SMOKE := Color("#bed0dc")
const ARC := Color("#a8dbff")
const ARC_START := Vector2(49, 333)
const ARC_END := Vector2(316, 117)
const STRIKE_INTERVAL := 1.65
const TICKS := 64

var _clock: float = 0.0
var _strike_age: float = STRIKE_INTERVAL
var _paused: bool = false
var _bolt := PackedVector2Array()
var _branches: Array[PackedVector2Array] = []
var _rng := RandomNumberGenerator.new()
var _width := HSlider.new()
var _smoke_materials: Array[ShaderMaterial] = []
var _tuned_materials: Array[ShaderMaterial] = []
var _preset_plumes: Array[ColorRect] = []
var _smoke_controls: Array[Control] = []
var _show_smoke_studies: bool = true
var _rise_speed: float = 1.0
var _tuned_phase: float = 0.0
var _strike_button := Button.new()
var _view_button := Button.new()
var _pause_button := Button.new()
@onready var _font: Font = ThemeDB.fallback_font


func _ready() -> void:
	_width.position = Vector2(68, 148)
	_width.custom_minimum_size = Vector2(188, 24)
	_width.max_value = 1.0
	_width.step = 0.01
	_width.value = 0.45
	_width.value_changed.connect(_set_width_variation)
	add_child(_width)
	_pause_button.text = "Pause"
	_pause_button.position = Vector2(1020, 68)
	_pause_button.custom_minimum_size = Vector2(86, 34)
	_pause_button.pressed.connect(_toggle_pause)
	add_child(_pause_button)
	_strike_button.text = "Strike"
	_strike_button.position = Vector2(1118, 68)
	_strike_button.custom_minimum_size = Vector2(98, 34)
	_strike_button.pressed.connect(_strike)
	add_child(_strike_button)
	_view_button.position = Vector2(713, 68)
	_view_button.custom_minimum_size = Vector2(295, 34)
	_view_button.pressed.connect(_toggle_view)
	add_child(_view_button)
	_add_outlined_smoke(OUTLINED_SMOKE_PANEL)
	var billowy: ShaderMaterial = _add_outlined_smoke(BILLOWY_SMOKE_PANEL)
	billowy.set_shader_parameter("radius_range", Vector2(0.026, 0.175))
	billowy.set_shader_parameter("width_response", 0.30)
	billowy.set_shader_parameter("lobe_strength", 0.105)
	var steady: ShaderMaterial = _add_outlined_smoke(STEADY_SMOKE_PANEL)
	steady.set_shader_parameter("radius_range", Vector2(0.065, 0.079))
	steady.set_shader_parameter("width_response", 0.11)
	steady.set_shader_parameter("sway_scale", 0.58)
	_tuned_materials.assign([billowy, steady])
	_add_study(CORKSCREW_PANEL, {
		"radius_range": Vector2(0.038, 0.052), "curl_frequency": 17.0, "sway_scale": 1.35
	})
	_add_study(FAN_PANEL, {
		"radius_range": Vector2(0.025, 0.24), "spread_height": 0.98, "sway_scale": 0.20,
		"fade_start": 0.82
	})
	_add_study(PULSING_PANEL, {
		"radius_range": Vector2(0.052, 0.091), "lobe_strength": 0.13,
		"pulse_frequency": 1.1, "sway_scale": 0.35
	})
	_add_smoke_slider("Rise speed", 375.0, 0.0, 3.0, 1.0, "×", func(value: float) -> void:
		_rise_speed = value
	)
	_add_smoke_slider("Sway", 655.0, 0.0, 1.65, 1.0, "×", func(value: float) -> void:
		_set_tuned_parameter("sway", value)
	)
	_add_smoke_slider("Fade start", 935.0, 0.0, 0.98, 0.66, "%", func(value: float) -> void:
		_set_tuned_parameter("fade_start", value)
	)
	_update_view()
	_set_width_variation(_width.value)
	get_viewport().size_changed.connect(_fit_canvas)
	_fit_canvas()
	_strike()


func _add_outlined_smoke(origin: Vector2, study_only: bool = false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = OUTLINED_SMOKE_SHADER
	material.set_shader_parameter("phase", 0.0)
	var plume := ColorRect.new()
	plume.position = origin + Vector2(0, 91)
	plume.size = Vector2(PANEL_SIZE.x, 298)
	plume.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plume.material = material
	add_child(plume)
	_smoke_materials.append(material)
	if study_only:
		_preset_plumes.append(plume)
	return material


func _add_study(origin: Vector2, settings: Dictionary) -> void:
	var material: ShaderMaterial = _add_outlined_smoke(origin, true)
	for parameter: String in settings:
		material.set_shader_parameter(parameter, settings[parameter])


func _add_smoke_slider(title: String, x: float, minimum: float, maximum: float,
		initial: float, unit: String, changed: Callable) -> void:
	var label := Label.new()
	label.position = Vector2(x, 115)
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_color", MUTED)
	add_child(label)
	var slider := HSlider.new()
	slider.position = Vector2(x, 148)
	slider.custom_minimum_size = Vector2(247, 24)
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = 0.01
	slider.value = initial
	add_child(slider)
	var update_label := func(value: float) -> void:
		var display: String = "%d%%" % roundi(value * 100.0) if unit == "%" else "%.2f×" % value
		label.text = "%s  %s" % [title, display]
		changed.call(value)
	slider.value_changed.connect(update_label)
	update_label.call(initial)
	_smoke_controls.append_array([label, slider])


func _set_tuned_parameter(parameter: String, value: float) -> void:
	for material: ShaderMaterial in _tuned_materials:
		material.set_shader_parameter(parameter, value)


func _toggle_view() -> void:
	_show_smoke_studies = not _show_smoke_studies
	_update_view()


func _update_view() -> void:
	_view_button.text = "Show ink, smoke, and lightning" if _show_smoke_studies else "Show smoke studies"
	_strike_button.visible = not _show_smoke_studies
	for control: Control in _smoke_controls:
		control.visible = _show_smoke_studies
	for plume: ColorRect in _preset_plumes:
		plume.visible = _show_smoke_studies
	queue_redraw()


func _set_width_variation(value: float) -> void:
	for material: ShaderMaterial in _smoke_materials:
		material.set_shader_parameter("width_variation", value)
	queue_redraw()


func _fit_canvas() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	var fit: float = minf(viewport_size.x / CANVAS.x, viewport_size.y / CANVAS.y)
	scale = Vector2.ONE * fit
	position = (viewport_size - CANVAS * fit) * 0.5
	queue_redraw()


func _toggle_pause() -> void:
	_paused = not _paused
	_pause_button.text = "Play" if _paused else "Pause"


func _process(delta: float) -> void:
	if _paused:
		return
	_clock += delta
	_tuned_phase += delta * 1.9 * _rise_speed
	for material: ShaderMaterial in _smoke_materials:
		var phase: float = _tuned_phase if material in _tuned_materials else _clock * 1.9
		material.set_shader_parameter("phase", phase)
	_strike_age += delta
	if _strike_age >= STRIKE_INTERVAL:
		_strike()
	queue_redraw()


func _strike() -> void:
	_strike_age = 0.0
	_bolt = _jagged_path(ARC_START, ARC_END, 23, 37.0)
	_branches.clear()
	for index in [7, 12, 16]:
		var from: Vector2 = _bolt[index]
		var side: float = -1.0 if index == 12 else 1.0
		var to: Vector2 = from + Vector2(_rng.randf_range(36.0, 72.0), side * _rng.randf_range(36.0, 74.0))
		_branches.append(_jagged_path(from, to, 8, 15.0))
	queue_redraw()


func _jagged_path(from: Vector2, to: Vector2, segments: int, spread: float) -> PackedVector2Array:
	var normal: Vector2 = from.direction_to(to).orthogonal()
	var points := PackedVector2Array([from])
	for index in range(1, segments):
		var u: float = float(index) / segments
		points.append(from.lerp(to, u) + normal * _rng.randf_range(-spread, spread) * sin(PI * u))
	points.append(to)
	return points


func _draw() -> void:
	draw_rect(Rect2(-position / scale, get_viewport_rect().size / scale), Color("#10151d"))
	var title: String = "Smoke studies" if _show_smoke_studies else "Ink, smoke, and lightning"
	draw_string(_font, Vector2(68, 87), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, TEXT)
	draw_string(_font, Vector2(68, 136), "Width variation   %d%%" % roundi(_width.value * 100), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, MUTED)
	_draw_outlined_panel(OUTLINED_SMOKE_PANEL, "Outlined smoke")
	_draw_outlined_panel(BILLOWY_SMOKE_PANEL, "Billowy smoke")
	_draw_outlined_panel(STEADY_SMOKE_PANEL, "Steady-width smoke")
	if _show_smoke_studies:
		draw_string(_font, Vector2(375, 87), "Billowy and steady-width controls", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, MUTED)
		_draw_outlined_panel(CORKSCREW_PANEL, "Corkscrew smoke")
		_draw_outlined_panel(FAN_PANEL, "Fanning smoke")
		_draw_outlined_panel(PULSING_PANEL, "Pulsing smoke")
		return
	_draw_panel(INK_PANEL, PAPER, "Ink", INK)
	_draw_panel(SMOKE_PANEL, DARK, "Smoke", TEXT)
	_draw_panel(LIGHTNING_PANEL, DARK, "Lightning", TEXT)
	draw_set_transform(INK_PANEL)
	_draw_ink()
	draw_set_transform(SMOKE_PANEL)
	_draw_smoke()
	draw_set_transform(LIGHTNING_PANEL)
	_draw_lightning()
	draw_set_transform(Vector2.ZERO)


func _draw_panel(origin: Vector2, fill: Color, title: String, label_color: Color) -> void:
	draw_rect(Rect2(origin, PANEL_SIZE), fill)
	draw_rect(Rect2(origin, PANEL_SIZE), Color("#7c8a9f", 0.35), false, 1.0)
	draw_string(_font, origin + Vector2(24, 42), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, label_color)


func _draw_outlined_panel(origin: Vector2, title: String) -> void:
	_draw_panel(origin, Color("#455563"), title, TEXT)
	draw_rect(Rect2(origin + Vector2(128, 389), Vector2(58, 7)), Color.BLACK)


func _draw_ink() -> void:
	var points := PackedVector2Array()
	var widths := PackedFloat32Array()
	for index in range(TICKS + 1):
		var u: float = float(index) / TICKS
		var wave: float = sin(u * TAU * 2.3 - _clock * 2.1) * 41.0
		wave += sin(u * TAU * 4.1 - _clock * 3.0) * 11.0
		points.append(Vector2(38.0 + 288.0 * u, 300.0 - 134.0 * u + wave * sin(PI * u)))
		var pressure: float = sin(u * TAU * 3.2) * 0.65 + sin(u * TAU * 7.4 + 0.7) * 0.35
		widths.append((1.0 + 8.5 * pow(sin(PI * u), 0.65)) * (1.0 + 0.72 * _width.value * pressure))
	_draw_ribbon(points, widths, INK)


func _draw_smoke() -> void:
	var source := Vector2(182, 389)
	draw_rect(Rect2(source - Vector2(28, 0), Vector2(56, 7)), Color("#566679"))
	for layer in range(3):
		var points := PackedVector2Array()
		var widths := PackedFloat32Array()
		for index in range(TICKS + 1):
			var u: float = float(index) / TICKS
			var rising: float = u * 8.2 - _clock * 1.9
			var curl: float = sin(rising + layer * 1.8) * 26.0 + sin(rising * 1.8 + layer) * 12.0
			var swell: float = sin(rising * 1.65 + layer) * 0.7 + sin(rising * 3.2) * 0.3
			points.append(source + Vector2(u * (38.0 + curl) + u * (layer - 1) * 18.0, -u * 298.0))
			widths.append(lerpf(7.0, 49.0 - layer * 9.0, u) * (1.0 + 0.60 * _width.value * swell))
		_draw_ribbon(points, widths, Color(SMOKE, 0.34 - layer * 0.07), true)


func _draw_lightning() -> void:
	draw_line(ARC_START, ARC_END, Color(ARC, 0.12), 1.0, true)
	var flash: float = exp(-_strike_age * 10.0)
	var afterglow: float = exp(-absf(_strike_age - 0.19) * 46.0) * 0.54
	var energy: float = maxf(flash, afterglow)
	if energy > 0.015:
		for branch: PackedVector2Array in _branches:
			draw_polyline(branch, Color(ARC, 0.16 * energy), 7.0, true)
			draw_polyline(branch, Color(ARC, 0.76 * energy), 1.5, true)
		draw_polyline(_bolt, Color(ARC, 0.13 * energy), 20.0, true)
		draw_polyline(_bolt, Color(ARC, 0.35 * energy), 8.0, true)
		var core := Color(Color("#f3faff"), energy)
		for index in range(_bolt.size() - 1):
			var u: float = float(index) / (_bolt.size() - 1)
			var width: float = 2.7 * (1.0 + _width.value * 0.75 * sin(u * TAU * 4.0 + 0.8))
			draw_line(_bolt[index], _bolt[index + 1], core, width, true)
	for endpoint: Vector2 in [ARC_START, ARC_END]:
		draw_circle(endpoint, 10.0, Color(ARC, 0.18 + energy * 0.23), true, -1.0, true)
		draw_circle(endpoint, 4.0, ARC, true, -1.0, true)


func _draw_ribbon(points: PackedVector2Array, widths: PackedFloat32Array, tint: Color, soft: bool = false) -> void:
	var edges := PackedVector2Array()
	for index in range(points.size()):
		if soft:
			edges.append(Vector2.RIGHT * widths[index])
		else:
			var before: Vector2 = points[maxi(index - 1, 0)]
			var after: Vector2 = points[mini(index + 1, points.size() - 1)]
			var tangent: Vector2 = before.direction_to(after)
			edges.append(Vector2.DOWN * widths[index] / maxf(tangent.x, 0.55))
	if not soft:
		var outline := PackedVector2Array()
		for index in range(points.size()):
			outline.append(points[index] + edges[index])
		for index in range(points.size() - 1, -1, -1):
			outline.append(points[index] - edges[index])
		draw_colored_polygon(outline, tint)
		return
	for index in range(points.size() - 1):
		var fade: float = float(index) / (points.size() - 1)
		var next_fade: float = float(index + 1) / (points.size() - 1)
		var center := Color(tint, tint.a * pow(1.0 - fade, 1.1))
		var next_center := Color(tint, tint.a * pow(1.0 - next_fade, 1.1))
		var edge := Color(tint, 0.0)
		for side in [-1.0, 1.0]:
			draw_polygon(PackedVector2Array([
				points[index], points[index + 1],
				points[index + 1] + edges[index + 1] * side, points[index] + edges[index] * side
			]), PackedColorArray([center, next_center, edge, edge]))
