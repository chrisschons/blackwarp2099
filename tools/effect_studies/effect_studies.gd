extends Node2D

const CANVAS := Vector2(1280, 720)
const CARD := Vector2(378, 239)
const ORIGIN := Vector2(56, 197)
const GAP := Vector2(18, 17)
const INK := Color("#20202a")
const PAPER := Color("#ded7c4")
const NIGHT := Color("#202935")
const TEXT := Color("#ecedf2")
const MUTED := Color("#b6c0d0")
const LEAF := Color("#95c285")
const ROOT := Color("#10191a")
const TARGET_START := Vector2(261, 106)
const TARGET_MIN := Vector2(134, 74)
const TARGET_MAX := Vector2(327, 167)

enum Collection { INK, VINES, OTHER, ENERGY, MATERIALS }

const TAB_NAMES := ["Ink", "Vines", "New effects", "Energy", "Materials"]

var _collection: int = Collection.INK
var _clock: float = 0.0
var _paused: bool = false
var _dragging: bool = false
var _drag_offset := Vector2.ZERO
var _target := TARGET_START
var _vine_tip := TARGET_START
var _speed := HSlider.new()
var _amount := HSlider.new()
var _pause := Button.new()
var _tabs := ButtonGroup.new()
@onready var _font: Font = ThemeDB.fallback_font


func _ready() -> void:
	for index in range(TAB_NAMES.size()):
		var tab := Button.new()
		tab.text = TAB_NAMES[index]
		tab.position = Vector2(56 + index * 112, 100)
		tab.size = Vector2(110, 38)
		tab.toggle_mode = true
		tab.button_group = _tabs
		tab.button_pressed = index == _collection
		tab.pressed.connect(_select_collection.bind(index))
		add_child(tab)
	_add_slider(_speed, "Speed", 640.0, 2.5, 1.0)
	_add_slider(_amount, "Variation", 825.0, 1.0, 0.55)
	_pause.text = "Pause"
	_pause.position = Vector2(1004, 100)
	_pause.size = Vector2(98, 38)
	_pause.pressed.connect(_toggle_pause)
	add_child(_pause)
	var reset := Button.new()
	reset.text = "Reset"
	reset.position = Vector2(1114, 100)
	reset.size = Vector2(98, 38)
	reset.pressed.connect(_reset)
	add_child(reset)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _add_slider(slider: HSlider, title: String, x: float, maximum: float, initial: float) -> void:
	var label := Label.new()
	label.position = Vector2(x, 91)
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", MUTED)
	add_child(label)
	slider.position = Vector2(x, 119)
	slider.custom_minimum_size = Vector2(151, 24)
	slider.max_value = maximum
	slider.step = 0.01
	slider.value = initial
	add_child(slider)
	var update_label := func(value: float) -> void:
		label.text = "%s  %.2f×" % [title, value] if slider == _speed else "%s  %d%%" % [title, roundi(value * 100.0)]
		queue_redraw()
	slider.value_changed.connect(update_label)
	update_label.call(initial)


func _fit() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	var factor: float = minf(viewport_size.x / CANVAS.x, viewport_size.y / CANVAS.y)
	scale = Vector2.ONE * factor
	position = (viewport_size - CANVAS * factor) * 0.5
	queue_redraw()


func _select_collection(collection: int) -> void:
	_collection = collection
	_dragging = false
	queue_redraw()


func _toggle_pause() -> void:
	_paused = not _paused
	_pause.text = "Play" if _paused else "Pause"


func _reset() -> void:
	_clock = 0.0
	_target = TARGET_START
	_vine_tip = TARGET_START
	_speed.value = 1.0
	_amount.value = 0.55
	_dragging = false
	if _paused:
		_toggle_pause()
	queue_redraw()


func _input(event: InputEvent) -> void:
	if _collection != Collection.VINES:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		_dragging = event.pressed and mouse.distance_to(ORIGIN + _target) < 24.0
		_drag_offset = ORIGIN + _target - mouse
	elif event is InputEventMouseMotion and _dragging:
		var mouse: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		_target = (mouse - ORIGIN + _drag_offset).clamp(TARGET_MIN, TARGET_MAX)
		queue_redraw()


func _process(delta: float) -> void:
	if _paused:
		return
	_clock += delta * _speed.value
	_vine_tip = _vine_tip.lerp(_target, 1.0 - exp(-delta * _speed.value * 7.0))
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-position / scale, get_viewport_rect().size / scale), Color("#111820"))
	draw_string(_font, Vector2(56, 66), "Effect studies", HORIZONTAL_ALIGNMENT_LEFT, -1, 42, TEXT)
	match _collection:
		Collection.INK:
			_card(0, "Pressure stroke", PAPER, INK)
			_ink_pressure()
			_card(1, "Dry brush", PAPER, INK)
			_ink_dry()
			_card(2, "Ink beads", PAPER, INK)
			_ink_beads()
		Collection.VINES:
			_card(0, "Reach", NIGHT, TEXT)
			_vine_reach()
			_card(1, "Climber", NIGHT, TEXT)
			_vine_climb()
			_card(2, "Hanging creeper", NIGHT, TEXT)
			_vine_hang()
			draw_set_transform(Vector2.ZERO)
			draw_string(_font, Vector2(56, 475), "Drag the ring in Reach to move the vine’s target.", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, MUTED)
		Collection.OTHER:
			_card(0, "Flame tongue", NIGHT, TEXT)
			_flame()
			_card(1, "Wind streaks", NIGHT, TEXT)
			_wind()
			_card(2, "Frost growth", NIGHT, TEXT)
			_frost()
			_card(3, "Warp seam", NIGHT, TEXT)
			_warp()
			_card(4, "Dripping resin", NIGHT, TEXT)
			_resin()
			_card(5, "Shockwave rings", NIGHT, TEXT)
			_shockwave()
		Collection.ENERGY:
			_card(0, "Plasma braid", NIGHT, TEXT)
			_plasma_braid()
			_card(1, "Orbiting sparks", NIGHT, TEXT)
			_orbiting_sparks()
			_card(2, "Beam charge", NIGHT, TEXT)
			_beam_charge()
			_card(3, "Force-field impact", NIGHT, TEXT)
			_field_impact()
			_card(4, "Gravity well", NIGHT, TEXT)
			_gravity_well()
			_card(5, "Scan sweep", NIGHT, TEXT)
			_scan_sweep()
		Collection.MATERIALS:
			_card(0, "Dust burst", NIGHT, TEXT)
			_dust_burst()
			_card(1, "Bubble stream", NIGHT, TEXT)
			_bubbles()
			_card(2, "Water splash", NIGHT, TEXT)
			_water_splash()
			_card(3, "Glass shear", NIGHT, TEXT)
			_glass_shear()
			_card(4, "Cloth flutter", NIGHT, TEXT)
			_cloth_flutter()
			_card(5, "Sand ribbon", NIGHT, TEXT)
			_sand_ribbon()
	draw_set_transform(Vector2.ZERO)


func _card(index: int, title: String, fill: Color, label: Color) -> void:
	var origin: Vector2 = ORIGIN + Vector2(index % 3, floori(float(index) / 3.0)) * (CARD + GAP)
	draw_set_transform(origin)
	draw_rect(Rect2(Vector2.ZERO, CARD), fill)
	draw_rect(Rect2(Vector2.ZERO, CARD), Color("#6d819a", 0.42), false, 1.0)
	draw_string(_font, Vector2(18, 30), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, label)


func _stroke(points: PackedVector2Array, widths: PackedFloat32Array, tint: Color) -> void:
	# Rounded segments also work on paths that loop or double back.
	for index in range(points.size() - 1):
		var width: float = (widths[index] + widths[index + 1]) * 0.5
		draw_line(points[index], points[index + 1], tint, width, true)
		draw_circle(points[index], widths[index] * 0.5, tint, true, -1.0, true)
	draw_circle(points[-1], widths[-1] * 0.5, tint, true, -1.0, true)


func _ink_pressure() -> void:
	var points := PackedVector2Array()
	var widths := PackedFloat32Array()
	for index in range(65):
		var u: float = float(index) / 64.0
		var wave: float = sin(u * TAU * 2.2 - _clock * 2.6)
		var pressure: float = sin(u * TAU * 3.0) * _amount.value
		points.append(Vector2(32 + 314 * u, 155 - 26 * u + wave * 38 * sin(PI * u)))
		widths.append(1.5 + 21.0 * sin(PI * u) * (1.0 + 0.75 * pressure))
	_stroke(points, widths, INK)


func _ink_dry() -> void:
	for strand in range(13):
		var points := PackedVector2Array()
		var offset: float = strand - 6.0
		for index in range(49):
			var u: float = float(index) / 48.0
			var x: float = 39.0 + 297.0 * u
			var y: float = 177.0 - 80.0 * u + 30.0 * sin(TAU * u - _clock * 1.9) * sin(PI * u)
			var spread: float = 0.5 + sin(PI * u) * (0.9 + _amount.value)
			points.append(Vector2(x, y + offset * spread + sin(u * 57.0 + strand) * 0.9))
		# Outer bristles leave gaps while the inner ones carry the stroke.
		for index in range(points.size() - 1):
			if absf(offset) < 2.0 or sin(index * 0.71 + strand * 1.8) > -0.55 + 0.43 * _amount.value:
				draw_line(points[index], points[index + 1], INK, 2.1 if absf(offset) < 2.0 else 1.1, true)


func _ink_beads() -> void:
	var spine := PackedVector2Array()
	for index in range(49):
		var u: float = float(index) / 48.0
		spine.append(Vector2(35 + u * 309, 143 + sin(u * TAU * 1.55 - _clock * 2.0) * 32))
	draw_polyline(spine, INK, 2.5, true)
	for index in range(1, 48, 2):
		var u: float = fposmod(float(index) / 48.0 + _clock * 0.16, 1.0)
		var sample: float = u * (spine.size() - 1)
		var before: int = mini(floori(sample), spine.size() - 2)
		var center: Vector2 = spine[before].lerp(spine[before + 1], sample - before)
		var pulse: float = 0.5 + 0.5 * sin(u * 19.0 - _clock * 3.0)
		var radius: float = 1.8 + (3.5 + 8.0 * _amount.value) * pulse * sin(PI * u)
		draw_circle(center, radius, INK, true, -1.0, true)
		if pulse > 0.65:
			draw_circle(center + Vector2(4, radius + 6), radius * 0.28, INK, true, -1.0, true)


func _vine_reach() -> void:
	var base := Vector2(48, 192)
	var direction: Vector2 = base.direction_to(_vine_tip)
	var normal := Vector2(direction.y, -direction.x)
	var points := PackedVector2Array()
	for index in range(41):
		var u: float = float(index) / 40.0
		var curl: float = sin(u * 8.5 - _clock * 3.0) * (9.0 + 26.0 * _amount.value)
		points.append(base.lerp(_vine_tip, u) + normal * sin(PI * u) * (36.0 + curl))
	_vine(points, 15.0, 3.0)
	_leaves(points, 6, 0)
	draw_circle(base, 10, ROOT, true, -1.0, true)
	draw_arc(_target, 13, 0.0, TAU, 32, LEAF, 2.0, true)
	draw_circle(_target, 3, LEAF, true, -1.0, true)


func _vine_climb() -> void:
	var pole_x: float = 190.0
	draw_line(Vector2(pole_x, 62), Vector2(pole_x, 218), Color("#71817b"), 12.0, true)
	var points := PackedVector2Array()
	for index in range(49):
		var u: float = float(index) / 48.0
		var curl: float = sin(u * TAU * 2.45 - _clock * 0.75 * _amount.value)
		points.append(Vector2(pole_x + (16 + 23 * _amount.value) * curl, 215 - 148 * u))
	_vine(points, 11.0, 3.2)
	_leaves(points, 6, 1)


func _vine_hang() -> void:
	draw_line(Vector2(63, 64), Vector2(320, 64), ROOT, 11.0, true)
	for strand in range(3):
		var points := PackedVector2Array()
		for index in range(37):
			var u: float = float(index) / 36.0
			var swing: float = sin(_clock * 1.7 + strand * 0.9 + u * 3.2)
			points.append(Vector2(105 + 82 * strand + swing * u * (13 + 28 * _amount.value), 66 + u * (147 - absi(strand - 1) * 29)))
		_vine(points, 10.0, 2.1)
		_leaves(points, 6, strand)


func _vine(points: PackedVector2Array, base_width: float, tip_width: float) -> void:
	var outline := PackedFloat32Array()
	var widths := PackedFloat32Array()
	for index in range(points.size()):
		var u: float = float(index) / float(points.size() - 1)
		var width: float = lerpf(base_width, tip_width, u)
		widths.append(width)
		outline.append(width + 3.0)
	_stroke(points, outline, ROOT)
	_stroke(points, widths, LEAF.darkened(0.27))


func _leaves(points: PackedVector2Array, spacing: int, stagger: int) -> void:
	for index in range(4, points.size() - 2, spacing):
		var side: float = -1.0 if (floori(float(index) / spacing) + stagger) % 2 == 0 else 1.0
		var tangent: Vector2 = points[index - 1].direction_to(points[index + 1])
		var origin: Vector2 = points[index]
		var tip: Vector2 = origin + tangent * 19.0 + tangent.orthogonal() * side * (14.0 + 8.0 * _amount.value)
		var belly: Vector2 = origin.lerp(tip, 0.52)
		draw_colored_polygon(PackedVector2Array([origin, belly + tangent * 7.0, tip, belly - tangent * 7.0]), LEAF)
		draw_line(origin, tip, LEAF.darkened(0.32), 1.1, true)


func _flame() -> void:
	var source := Vector2(187, 209)
	for layer in range(3):
		var points := PackedVector2Array()
		var widths := PackedFloat32Array()
		for index in range(41):
			var u: float = float(index) / 40.0
			var surge: float = sin(u * 11.0 - _clock * 7.0 + layer * 0.8)
			var x: float = surge * u * (19.0 + _amount.value * 39.0)
			var length: float = 142.0 - 22.0 * layer
			points.append(source + Vector2(x, -u * length))
			widths.append(maxf(1.0, (70.0 - 18.0 * layer) * sin(PI * pow(u, 0.64)) + 1.0))
		var tint: Color = [Color("#ee553c"), Color("#ff9b4e"), Color("#ffe29a")][layer]
		_stroke(points, widths, tint)


func _wind() -> void:
	var tint := Color("#c2e8ec")
	for strand in range(5):
		var travel: float = fposmod(_clock * (0.36 + strand * 0.06) + strand * 0.33, 1.0)
		var points := PackedVector2Array()
		var length: float = 74.0 + strand * 8.0
		for index in range(25):
			var u: float = float(index) / 24.0
			var x: float = 28.0 + 212.0 * travel + u * length
			var y: float = 86.0 + 27.0 * strand + sin(u * 3.8 + strand + _clock * 1.6) * (5 + 12 * _amount.value)
			points.append(Vector2(x, y))
		var opacity: float = sin(PI * travel)
		draw_polyline(points, Color(tint, 0.75 * opacity), 1.0 + 2.2 * opacity, true)


func _frost() -> void:
	var base := Vector2(187, 148)
	for ray in range(6):
		var direction := Vector2.from_angle(ray * TAU / 6.0 - PI / 2.0)
		var span: float = 53.0 + 19.0 * _amount.value
		var growth: float = smoothstep(0.0, 0.63, fposmod(_clock * 0.43, 1.0))
		var tint := Color("#a5dcf7")
		draw_line(base, base + direction * span * growth, tint, 3.0, true)
		for joint in range(1, 4):
			var along: float = float(joint) / 4.5
			var reveal: float = smoothstep(along, along + 0.27, growth)
			var branch: Vector2 = base + direction * span * along
			for side in [-1.0, 1.0]:
				var end: Vector2 = branch + direction.rotated(side * 0.95) * reveal * (32 - 4 * joint)
				if reveal > 0.0:
					draw_line(branch, end, tint, 2.0, true)
	draw_circle(base, 4.0, Color("#e9faff"), true, -1.0, true)


func _warp() -> void:
	var edge_a := PackedVector2Array()
	var edge_b := PackedVector2Array()
	for index in range(49):
		var u: float = float(index) / 48.0
		var center: float = 189 + sin(u * 8.5 - _clock * 2.4) * 28.0 * sin(PI * u)
		var swell: float = 0.75 + 0.25 * sin(u * 39.0 - _clock * 6.0)
		var width: float = 1.0 + sin(PI * u) * swell * (12.0 + 26.0 * _amount.value)
		edge_a.append(Vector2(center - width, 65 + u * 143))
		edge_b.append(Vector2(center + width, 65 + u * 143))
	var shape: PackedVector2Array = edge_a.duplicate()
	edge_b.reverse()
	shape.append_array(edge_b)
	draw_colored_polygon(shape, Color("#08090f"))
	shape.append(shape[0])
	draw_polyline(shape, Color("#d084ec"), 2.5, true)


func _resin() -> void:
	var gold := Color("#f4af58")
	draw_line(Vector2(57, 72), Vector2(322, 72), Color("#56372b"), 8.0, true)
	for drop in range(5):
		var u: float = fposmod(_clock * (0.52 + drop * 0.05) + drop * 0.29, 1.0)
		var x: float = 74.0 + drop * 57.0
		var neck: float = minf(u / 0.58, 1.0)
		var length: float = (24.0 + 18.0 * _amount.value) * neck
		if u < 0.58:
			draw_line(Vector2(x, 73), Vector2(x, 73 + length), gold, lerpf(10.0, 2.5, neck), true)
		var fall: float = smoothstep(0.58, 1.0, u)
		var radius: float = (5.0 + 3.0 * _amount.value) * (1.0 - smoothstep(0.88, 1.0, u))
		draw_circle(Vector2(x, 73 + length + fall * 98.0), radius, gold, true, -1.0, true)


func _shockwave() -> void:
	var center := Vector2(189, 143)
	for ring in range(3):
		var u: float = fposmod(_clock * 0.62 + ring / 3.0, 1.0)
		var points := PackedVector2Array()
		for index in range(65):
			var angle: float = index * TAU / 64.0
			var wobble: float = sin(angle * 7.0 - _clock * 4.0) * 6.0 * _amount.value * sin(PI * u)
			var radius: float = 10.0 + u * 143.0 + wobble
			var offset := Vector2(cos(angle), sin(angle) * 0.42)
			points.append(center + offset * radius)
		draw_polyline(points, Color(Color("#94efce"), sin(PI * u) * (1.0 - u)), 3.8 - 2.6 * u, true)
	draw_circle(center, 3.0, Color("#d0f7e4"), true, -1.0, true)


func _plasma_braid() -> void:
	var pink := Color("#f484d5")
	var blue := Color("#85bfff")
	for strand in range(3):
		var path := PackedVector2Array()
		for index in range(65):
			var u: float = float(index) / 64.0
			var wave: float = sin(u * TAU * 2.0 - _clock * 5.0 + strand * TAU / 3.0)
			path.append(Vector2(36 + u * 306, 142 + sin(PI * u) * wave * (18 + 38 * _amount.value)))
		var tint: Color = pink.lerp(blue, strand * 0.5)
		draw_polyline(path, Color(tint, 0.18), 9.0, true)
		draw_polyline(path, tint, 2.5, true)
	for x in [36.0, 342.0]:
		draw_circle(Vector2(x, 142), 6.0, Color("#f3defe"), true, -1.0, true)


func _orbiting_sparks() -> void:
	var center := Vector2(189, 140)
	var tint := Color("#ffbd79")
	draw_circle(center, 13.0, Color(tint, 0.2), true, -1.0, true)
	draw_circle(center, 5.0, tint, true, -1.0, true)
	for orbit in range(4):
		var angle: float = _clock * (1.7 + orbit * 0.27) + orbit * 1.76
		var tilt: float = -0.42 + orbit * 0.28
		var radius: float = 47.0 + orbit * (14.0 + 6.0 * _amount.value)
		for index in range(12):
			var u: float = float(index) / 12.0
			var tip := Vector2(cos(angle - u), sin(angle - u) * 0.44)
			draw_circle(center + tip.rotated(tilt) * radius, 1.0 + 4.0 * (1.0 - u), Color(tint, 1.0 - u), true, -1.0, true)


func _beam_charge() -> void:
	var start := Vector2(69, 141)
	var end := Vector2(315, 141)
	var cycle: float = fposmod(_clock * 0.64, 1.0)
	var charge: float = smoothstep(0.0, 0.66, cycle)
	var fire: float = smoothstep(0.66, 0.71, cycle) * (1.0 - smoothstep(0.74, 0.96, cycle))
	var tint := Color("#9aece7")
	draw_line(start, end, Color(tint, 0.18), 1.0, true)
	for index in range(9):
		var angle: float = index * TAU / 9.0 + charge * 2.7
		var distance: float = lerpf(46.0, 8.0, charge)
		draw_circle(start + Vector2.from_angle(angle) * distance, 2.5, Color(tint, charge), true, -1.0, true)
	draw_circle(start, 5.0 + charge * 6.0, tint, true, -1.0, true)
	draw_line(start, end, Color(tint, fire * 0.28), 18.0 + 18.0 * _amount.value, true)
	draw_line(start, end, Color(Color.WHITE, fire), 2.0 + fire * 5.0, true)


func _field_impact() -> void:
	var center := Vector2(189, 145)
	var tint := Color("#91aaff")
	var cycle: float = fposmod(_clock * 0.7, 1.0)
	for row in range(-2, 3):
		for col in range(-4, 5):
			var pattern := Vector2(col * 23 + posmod(row, 2) * 11, row * 25)
			if pattern.length_squared() > 104.0 * 104.0:
				continue
			var wave: float = exp(-absf(pattern.length() - cycle * 110.0) / (8.0 + _amount.value * 18.0))
			var hex := PackedVector2Array()
			for side in range(7):
				hex.append(center + pattern + Vector2.from_angle(PI / 6.0 + side * TAU / 6.0) * 13.5)
			draw_polyline(hex, Color(tint, 0.16 + wave * 0.75 * (1.0 - cycle)), 1.5, true)


func _gravity_well() -> void:
	var center := Vector2(189, 140)
	var tint := Color("#c8a8fd")
	draw_circle(center, 22.0, Color("#0c101c"), true, -1.0, true)
	draw_arc(center, 23.0, 0.0, TAU, 48, Color(tint, 0.52), 1.4, true)
	for index in range(32):
		var u: float = fposmod(index / 32.0 + _clock * 0.30, 1.0)
		var spin: float = index * 2.399 + (1.0 - u) * (4.0 + 7.0 * _amount.value)
		var offset := Vector2(cos(spin), 0.63 * sin(spin))
		draw_circle(center + offset * lerpf(28.0, 135.0, u), 1.2 + 2.6 * u, Color(tint, sin(PI * u)), true, -1.0, true)


func _scan_sweep() -> void:
	var center := Vector2(189, 140)
	var tint := Color("#7bd9a2")
	var angle: float = _clock * 1.8
	for step in range(1, 4):
		draw_arc(center, step * 25.0, 0.0, TAU, 64, Color(tint, 0.23), 1.0, true)
	for band in range(18):
		var decay: float = band / 18.0
		var a: float = angle - decay * (0.28 + _amount.value * 1.22)
		draw_line(center, center + Vector2.from_angle(a) * 75.0, Color(tint, (1.0 - decay) * 0.28), 4.0, true)
	for index in range(7):
		var bearing: float = index * 2.399
		var age: float = fposmod(angle - bearing, TAU)
		var point: Vector2 = center + Vector2.from_angle(bearing) * (26.0 + posmod(index * 17, 48))
		draw_circle(point, 3.2, Color(tint, 0.13 + 0.87 * exp(-age * 1.8)), true, -1.0, true)


func _dust_burst() -> void:
	var origin := Vector2(189, 199)
	var tint := Color("#cfac81")
	draw_line(Vector2(64, 204), Vector2(314, 204), Color(tint, 0.22), 1.0, true)
	for index in range(20):
		var u: float = fposmod(_clock * 0.61 + index * 0.021, 1.0)
		var side: float = sin(index * 2.63)
		var plume: float = sin(PI * u) * (27.0 + posmod(index * 19, 58) * _amount.value)
		var point: Vector2 = origin + Vector2(side * u * (88 + _amount.value * 47), -plume)
		var radius: float = 2.0 + u * (7.0 + posmod(index * 11, 13))
		draw_circle(point, radius, Color(tint, sin(PI * u) * 0.31), true, -1.0, true)


func _bubbles() -> void:
	var tint := Color("#a4d9ef")
	for index in range(11):
		var u: float = fposmod(_clock * (0.44 + index * 0.019) + index * 0.217, 1.0)
		var swing: float = sin(u * 9.0 - _clock * 1.8 + index * 1.2)
		var point := Vector2(189 + swing * (10 + 32 * _amount.value) * u, 210 - u * 144)
		var radius: float = 4.0 + posmod(index * 7, 12) * u
		var fade: float = 1.0 - smoothstep(0.78, 1.0, u)
		draw_circle(point, radius, Color(tint, 0.13 * fade), true, -1.0, true)
		draw_arc(point, radius, 0.0, TAU, 24, Color(tint, 0.78 * fade), 1.4, true)
		draw_circle(point + Vector2(-0.35, -0.35) * radius, 1.7, Color(Color.WHITE, fade), true, -1.0, true)


func _water_splash() -> void:
	var tint := Color("#73d7f3")
	var bed := PackedVector2Array()
	for index in range(64):
		bed.append(Vector2(36 + index * 4.9, 201 + 2.5 * sin(index * 0.37 - _clock * 5.0)))
	draw_polyline(bed, Color(tint, 0.65), 1.6, true)
	for index in range(17):
		var u: float = fposmod(_clock * 0.75 + index * 0.016, 1.0)
		var velocity: float = sin(index * 1.59) * (105.0 + 50.0 * _amount.value)
		var height: float = (48.0 + posmod(index * 23, 75)) * 4.0 * u * (1.0 - u)
		var point := Vector2(189 + velocity * u, 201 - height)
		var streak := Vector2(velocity, -260.0 * (1.0 - 2.0 * u)).normalized()
		draw_line(point - streak * 7.0, point, Color(tint, sin(PI * u)), 1.5, true)
		draw_circle(point, 2.8, Color(tint, sin(PI * u)), true, -1.0, true)


func _glass_shear() -> void:
	var center := Vector2(189, 142)
	var u: float = fposmod(_clock * 0.53, 1.0)
	var tint := Color("#b6d9ec", 1.0 - smoothstep(0.63, 1.0, u))
	for index in range(12):
		var angle: float = index * TAU / 12.0
		var speed: float = 47.0 + posmod(index * 19, 58) * (0.5 + 0.5 * _amount.value)
		var spread := Vector2(cos(angle), sin(angle) * 0.62)
		var point: Vector2 = center + spread * (12.0 + speed * u)
		var axis: Vector2 = Vector2.from_angle(angle + u * (1.8 + 3.0 * _amount.value))
		var edge: Vector2 = axis.orthogonal()
		var size: float = 6.0 + posmod(index * 13, 14)
		var shard := PackedVector2Array([point + axis * size, point + edge * 5.0, point - axis * 5.0 - edge * 3.0])
		draw_colored_polygon(shard, Color(tint, tint.a * 0.42))
		shard.append(shard[0])
		draw_polyline(shard, tint, 1.25, true)


func _cloth_flutter() -> void:
	var top := PackedVector2Array()
	var hem := PackedVector2Array()
	for index in range(49):
		var u: float = index / 48.0
		var wave: float = sin(u * 10.0 - _clock * 4.8) * u * (10.0 + 32.0 * _amount.value)
		var x: float = 76 + 244 * u
		top.append(Vector2(x, 110 + wave))
		hem.append(Vector2(x, 161 + wave + sin(u * 12.0 - _clock * 4.8) * u * 11.0))
	draw_line(Vector2(76, 89), Vector2(76, 208), Color("#88919d"), 5.0, true)
	var outline: PackedVector2Array = top.duplicate()
	hem.reverse()
	outline.append_array(hem)
	draw_colored_polygon(outline, Color("#d1767d"))
	outline.append(outline[0])
	draw_polyline(outline, Color("#431e30"), 2.5, true)


func _sand_ribbon() -> void:
	var tint := Color("#ebcb90")
	for index in range(96):
		var u: float = fposmod(index / 96.0 + _clock * (0.22 + posmod(index, 7) * 0.015), 1.0)
		var offset: float = sin(index * 2.399) * (8.0 + 23.0 * _amount.value) * sin(PI * u)
		var point := Vector2(29 + 320 * u, 154 + sin(u * TAU * 1.37 - _clock * 2.6) * 34.0 + offset)
		var alpha: float = sin(PI * u) * (0.45 + posmod(index, 5) * 0.12)
		draw_circle(point, 1.0 + posmod(index, 4) * 0.62, Color(tint, alpha), true, -1.0, true)
