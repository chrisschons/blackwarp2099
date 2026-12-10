extends Node2D

const CANVAS := Vector2(1280, 864)
const CARD := Vector2(380, 214)
const ORIGIN := Vector2(78, 157)
const STEP := Vector2(396, 230)
const BACKGROUND := Color("#10151c")
const ORGANIC := Color("#1d2a26")
const MECHANICAL := Color("#252733")
const ENERGY := Color("#201e33")
const TEXT := Color("#e8edf5")
const MUTED := Color("#b5bfd1")
const MOSS := Color("#9dc78e")
const IVORY := Color("#ded9ae")
const COPPER := Color("#edab79")
const STEEL := Color("#a3c9df")
const VIOLET := Color("#bb99fb")
const CYAN := Color("#83def4")
const SAMPLES := 72

var _clock: float = 0.0
var _paused: bool = false
var _layers := HSlider.new()
var _bend := HSlider.new()
var _speed := HSlider.new()
var _pause := Button.new()
@onready var _font: Font = ThemeDB.fallback_font


func _ready() -> void:
	_add_slider(_layers, "Layers", 78.0, 1.0, 6.0, 4.0, 1.0)
	_add_slider(_bend, "Bend", 307.0, 0.0, 1.0, 0.56, 0.01)
	_add_slider(_speed, "Speed", 536.0, 0.0, 2.5, 1.0, 0.01)
	_pause.position = Vector2(1005, 98)
	_pause.custom_minimum_size = Vector2(96, 36)
	_pause.text = "Pause"
	_pause.pressed.connect(_toggle_pause)
	add_child(_pause)
	var reset := Button.new()
	reset.position = Vector2(1113, 98)
	reset.custom_minimum_size = Vector2(105, 36)
	reset.text = "Reset"
	reset.pressed.connect(_reset)
	add_child(reset)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _add_slider(slider: HSlider, title: String, x: float, minimum: float, maximum: float,
		initial: float, step: float) -> void:
	var label := Label.new()
	label.position = Vector2(x, 86)
	label.add_theme_color_override("font_color", MUTED)
	label.add_theme_font_size_override("font_size", 18)
	add_child(label)
	slider.position = Vector2(x, 113)
	slider.custom_minimum_size = Vector2(190, 23)
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = initial
	add_child(slider)
	var update_label := func(value: float) -> void:
		var display: String = str(roundi(value * 100.0)) + "%"
		if slider == _layers:
			display = str(roundi(value))
		elif slider == _speed:
			display = "%.2f×" % value
		label.text = "%s  %s" % [title, display]
		queue_redraw()
	slider.value_changed.connect(update_label)
	update_label.call(initial)


func _fit() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	var fit: float = minf(viewport_size.x / CANVAS.x, viewport_size.y / CANVAS.y)
	scale = Vector2.ONE * fit
	position = (viewport_size - CANVAS * fit) * 0.5
	queue_redraw()


func _toggle_pause() -> void:
	_paused = not _paused
	_pause.text = "Play" if _paused else "Pause"


func _reset() -> void:
	_clock = 0.0
	_layers.value = 4.0
	_bend.value = 0.56
	_speed.value = 1.0
	if _paused:
		_toggle_pause()
	queue_redraw()


func _process(delta: float) -> void:
	if not _paused:
		_clock += delta * _speed.value
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-position / scale, get_viewport_rect().size / scale), BACKGROUND)
	draw_string(_font, Vector2(78, 58), "Line studies", HORIZONTAL_ALIGNMENT_LEFT, -1, 42, TEXT)
	var count: int = roundi(_layers.value)
	var bend: float = _bend.value
	_card(0, 0, "Root tangle", ORGANIC)
	_root_tangle(count, bend)
	_card(1, 0, "Orb web", ORGANIC)
	_orb_web(count, bend)
	_card(2, 0, "Cell membranes", ORGANIC)
	_membranes(count, bend)
	_card(0, 1, "Cable harness", MECHANICAL)
	_cable_harness(count, bend)
	_card(1, 1, "Woven mesh", MECHANICAL)
	_loom(count, bend)
	_card(2, 1, "Cam traces", MECHANICAL)
	_cam_traces(count, bend)
	_card(0, 2, "Arc network", ENERGY)
	_arc_network(count, bend)
	_card(1, 2, "Flux loops", ENERGY)
	_flux_loops(count, bend)
	_card(2, 2, "Interference knots", ENERGY)
	_interference_knots(count, bend)
	draw_set_transform(Vector2.ZERO)
	for row in range(3):
		var caption: String = ["Organic", "Mechanical", "Energy"][row]
		draw_set_transform(Vector2(54, ORIGIN.y + row * STEP.y + CARD.y * 0.5), -PI / 2.0)
		draw_string(_font, Vector2(-_font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x * 0.5, 0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, MUTED)
	draw_set_transform(Vector2.ZERO)


func _card(column: int, row: int, title: String, fill: Color) -> void:
	var origin: Vector2 = ORIGIN + Vector2(column, row) * STEP
	draw_set_transform(origin)
	draw_rect(Rect2(Vector2.ZERO, CARD), fill)
	draw_rect(Rect2(Vector2.ZERO, CARD), Color(MUTED, 0.22), false, 1.0)
	draw_string(_font, Vector2(18, 31), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, TEXT)
	draw_set_transform(origin + Vector2(190, 123))


func _cubic(start: Vector2, first: Vector2, second: Vector2, end: Vector2) -> PackedVector2Array:
	var path := PackedVector2Array()
	for index in range(41):
		path.append(start.bezier_interpolate(first, second, end, index / 40.0))
	return path


func _root_tangle(count: int, bend: float) -> void:
	# Offset loops cross at different angles as they drift.
	for strand in range(count):
		var phase: float = strand * TAU / count
		var path := PackedVector2Array()
		for index in range(SAMPLES + 1):
			var u: float = index / float(SAMPLES)
			var a: float = u * TAU
			var drift: float = sin(_clock * 1.8 + phase + a) * 9.0
			var x: float = sin(a + phase) * (109.0 + 28.0 * bend)
			x += sin(a * 2.0 - phase) * (8.0 + 23.0 * bend)
			var y: float = sin(a * 3.0 + phase) * (27.0 + 19.0 * bend) + drift
			path.append(Vector2(x, y))
		var color: Color = MOSS.lerp(IVORY, strand / float(count))
		draw_polyline(path, ORGANIC, 5.0, true)
		draw_polyline(path, color, 1.7 + 0.28 * (count - strand), true)
		for index in [17, 44]:
			var base: Vector2 = path[index]
			var tangent: Vector2 = path[index - 1].direction_to(path[index + 1])
			var tip: Vector2 = base + tangent * 18.0 + tangent.orthogonal() * (14.0 + 12.0 * bend)
			draw_polyline(_cubic(base, base + tangent * 8.0, tip - tangent * 10.0, tip), Color(color, 0.76), 1.3, true)


func _orb_web(count: int, bend: float) -> void:
	var hub := Vector2(-17.0 + sin(_clock * 1.2) * 12.0 * bend, 4.0)
	var anchors := PackedVector2Array()
	for spoke in range(12):
		var angle: float = spoke * TAU / 12.0
		var uneven: float = sin(spoke * 2.7) * 10.0 * bend
		var anchor := Vector2(cos(angle) * (146.0 + uneven), sin(angle) * (71.0 + uneven * 0.42))
		anchors.append(anchor)
		draw_line(hub, anchor, Color(MOSS, 0.57), 1.35, true)
	for layer in range(count):
		var reach: float = (layer + 1.0) / (count + 0.45)
		for spoke in range(anchors.size()):
			var start: Vector2 = hub.lerp(anchors[spoke], reach)
			var end: Vector2 = hub.lerp(anchors[(spoke + 1) % anchors.size()], reach)
			var inset: Vector2 = ((start + end) * 0.5).direction_to(hub) * (3.0 + bend * 13.0) * reach
			draw_polyline(_cubic(start, start.lerp(end, 0.33) + inset, start.lerp(end, 0.67) + inset, end),
				Color(IVORY, 0.90 - reach * 0.26), 1.6, true)


func _membranes(count: int, bend: float) -> void:
	var grid := PackedVector2Array()
	for row in range(4):
		for column in range(6):
			var x: float = -148.0 + column * 59.0
			var y: float = -61.0 + row * 41.0
			var a: float = column * 2.2 + row * 1.5
			grid.append(Vector2(x + cos(a + _clock * 1.2) * 14.0 * bend,
				y + sin(a - _clock * 0.9) * 12.0 * bend))
	for row in range(4):
		for column in range(6):
			var index: int = row * 6 + column
			if column < 5:
				_membrane_edge(grid[index], grid[index + 1], index, bend)
			if row < 3:
				_membrane_edge(grid[index], grid[index + 6], index + 23, bend)
			if row >= 3 or column >= 5:
				continue
			var cell := PackedVector2Array([grid[index], grid[index + 1], grid[index + 7], grid[index + 6]])
			var center: Vector2 = (cell[0] + cell[1] + cell[2] + cell[3]) * 0.25
			for layer in range(1, count):
				var inset: float = 1.0 - float(layer) / count * 0.86
				var contour := PackedVector2Array()
				for side in range(4):
					var vertex: Vector2 = cell[side]
					var before: Vector2 = cell[posmod(side - 1, 4)]
					var after: Vector2 = cell[(side + 1) % 4]
					var start: Vector2 = center.lerp(vertex.lerp(before, 0.47), inset)
					var end: Vector2 = center.lerp(vertex.lerp(after, 0.47), inset)
					var control: Vector2 = center.lerp(vertex, inset)
					for sample in range(8):
						var u: float = sample / 8.0
						contour.append(start.lerp(control, u).lerp(control.lerp(end, u), u))
				contour.append(contour[0])
				draw_polyline(contour, Color(IVORY, 0.62 - layer * 0.055), 0.95, true)


func _membrane_edge(start: Vector2, end: Vector2, index: int, bend: float) -> void:
	var curve: Vector2 = (end - start).orthogonal() * sin(index * 1.4 + _clock) * bend * 0.22
	draw_polyline(_cubic(start, start.lerp(end, 0.32) + curve, start.lerp(end, 0.68) + curve, end),
		MOSS, 1.75, true)


func _cable_harness(count: int, bend: float) -> void:
	for strand in range(count):
		var offset: float = (strand - (count - 1) * 0.5) * 9.0
		var path := PackedVector2Array()
		for index in range(SAMPLES + 1):
			var u: float = index / float(SAMPLES)
			var weave: float = sin(u * TAU * 1.65 + strand * 0.58 + _clock * 1.4)
			var arch: float = sin(u * TAU) * 33.0
			var y: float = arch + offset * (0.65 + 0.55 * cos(u * TAU)) + sin(PI * u) * weave * (8.0 + 18.0 * bend)
			path.append(Vector2(-150.0 + u * 300.0, y))
		var tint: Color = STEEL.lerp(COPPER, strand / float(maxi(count - 1, 1)))
		draw_polyline(path, MECHANICAL, 6.5, true)
		draw_polyline(path, tint, 3.0, true)
		draw_line(path[0] - Vector2(11, 0), path[0], tint, 5.0, true)
		draw_line(path[-1], path[-1] + Vector2(11, 0), tint, 5.0, true)


func _loom(count: int, bend: float) -> void:
	var columns := PackedFloat32Array()
	var rows := PackedFloat32Array()
	for strand in range(count + 2):
		var u: float = float(strand) / (count + 1)
		columns.append(lerpf(-131.0, 131.0, u))
		rows.append(lerpf(-55.0, 55.0, u))
	var crossings := PackedVector2Array()
	for row in range(rows.size()):
		for column in range(columns.size()):
			var ripple: float = sin(column * 1.2 + row * 0.82 - _clock * 1.9) * bend
			crossings.append(Vector2(columns[column] + ripple * 12.0, rows[row] + ripple * 7.0))
	for row in range(rows.size()):
		draw_polyline(crossings.slice(row * columns.size(), (row + 1) * columns.size()), COPPER, 2.9, true)
	for column in range(columns.size()):
		var warp := PackedVector2Array()
		for row in range(rows.size()):
			warp.append(crossings[row * columns.size() + column])
		draw_polyline(warp, MECHANICAL, 7.0, true)
		draw_polyline(warp, STEEL, 2.75, true)
	for row in range(rows.size()):
		for column in range(1, columns.size() - 1):
			if (row + column) % 2 != 0:
				continue
			var index: int = row * columns.size() + column
			var point: Vector2 = crossings[index]
			var start: Vector2 = point.move_toward(crossings[index - 1], 8.5)
			var end: Vector2 = point.move_toward(crossings[index + 1], 8.5)
			var over := PackedVector2Array([start, point, end])
			draw_polyline(over, MECHANICAL, 7.0, true)
			draw_polyline(over, COPPER, 2.9, true)


func _cam_traces(count: int, bend: float) -> void:
	for layer in range(count):
		var path := PackedVector2Array()
		var phase: float = layer * 0.26 + _clock * 0.42
		var scale_factor: float = lerpf(0.58, 1.0, (layer + 1.0) / count)
		for index in range(145):
			var a: float = index * TAU / 144.0
			var x: float = 105.0 * cos(a) + (18.0 + 28.0 * bend) * cos(a * 4.0 + phase)
			var y: float = 46.0 * sin(a) - (10.0 + 18.0 * bend) * sin(a * 4.0 + phase)
			path.append(Vector2(x, y) * scale_factor)
		draw_polyline(path, COPPER.lerp(STEEL, layer / float(count)), 1.5, true)
	draw_line(Vector2(-8, 0), Vector2(8, 0), Color(STEEL, 0.6), 1.0, true)
	draw_line(Vector2(0, -8), Vector2(0, 8), Color(STEEL, 0.6), 1.0, true)


func _arc_network(count: int, bend: float) -> void:
	var vertices := PackedVector2Array([Vector2(-142, 16), Vector2(-80, -53), Vector2(33, -48),
		Vector2(137, -12), Vector2(83, 57), Vector2(-42, 57), Vector2(-17, 1)])
	var links: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 4),
		Vector2i(4, 5), Vector2i(5, 0), Vector2i(0, 6), Vector2i(1, 6), Vector2i(4, 6),
		Vector2i(3, 6), Vector2i(2, 5)]
	for index in range(links.size()):
		var link: Vector2i = links[index]
		var start: Vector2 = vertices[link.x]
		var end: Vector2 = vertices[link.y]
		var normal: Vector2 = (end - start).normalized().orthogonal()
		for strand in range(count):
			var path := PackedVector2Array()
			for sample in range(19):
				var u: float = sample / 18.0
				var phase: float = _clock * 10.0 + index * 2.4 + strand * 2.7
				var zig: float = sin(sample * 2.47 + phase) * sin(PI * u)
				path.append(start.lerp(end, u) + normal * zig * (3.0 + bend * 10.0) * (1.0 + 0.13 * strand))
			var pulse: float = 0.55 + 0.45 * sin(_clock * 5.5 - index * 1.2 - strand)
			draw_polyline(path, Color(CYAN.lerp(VIOLET, strand / float(count)), 0.22 + pulse * 0.7), 1.45, true)
	for point: Vector2 in vertices:
		draw_arc(point, 4.0, 0.0, TAU, 12, CYAN, 1.4, true)


func _flux_loops(count: int, bend: float) -> void:
	var left := Vector2(-105, 0)
	var right := Vector2(105, 0)
	for side in [-1.0, 1.0]:
		for layer in range(count):
			var u: float = (layer + 1.0) / count
			var wave: float = sin(_clock * 1.9 + u * 4.1) * bend * 13.0
			var height: float = (20.0 + 66.0 * u + wave) * side
			var outward: float = 20.0 + 28.0 * u
			var path: PackedVector2Array = _cubic(left, left + Vector2(-outward, height),
				right + Vector2(outward, height), right)
			draw_polyline(path, Color(CYAN.lerp(VIOLET, u), 0.85), 1.65, true)
			var head: float = fposmod(_clock * 0.33 + u * 0.65 + side * 0.19, 1.0)
			var sample: int = clampi(floori(head * (path.size() - 1)), 2, path.size() - 3)
			draw_polyline(path.slice(sample - 2, sample + 3), Color("#edfaff"), 2.8, true)
	draw_arc(left, 7.0, 0.0, TAU, 24, CYAN, 1.7, true)
	draw_arc(right, 7.0, 0.0, TAU, 24, VIOLET, 1.7, true)


func _interference_knots(count: int, bend: float) -> void:
	for strand in range(count):
		var path := PackedVector2Array()
		var shift: float = strand * (0.16 + bend * 0.14)
		for index in range(145):
			var a: float = index * TAU / 144.0
			var x: float = 129.0 * sin(a * 3.0 + _clock * 0.6 + shift)
			var y: float = 62.0 * sin(a * 2.0 + shift * 2.0)
			y += 14.0 * bend * sin(a * 5.0 - _clock * 1.3)
			path.append(Vector2(x, y))
		var tint: Color = VIOLET.lerp(CYAN, strand / float(count))
		draw_polyline(path, Color(tint, 0.1), 5.2, true)
		draw_polyline(path, Color(tint, 0.68), 1.4, true)
