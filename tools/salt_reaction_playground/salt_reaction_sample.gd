extends Node2D

const SALT := Color("#fff1cb")
const CORE := Color("#ffd489")
const CORE_SHADOW := Color("#bc684d")

enum Study { SURFACE, INTERIOR, VEIN, RINGS, SPALL, WICKING }

class Cell:
	var at: Vector2
	var period: float
	var phase: float
	var radius: float
	var heading: float
	var bursts: bool


var salt_opacity: float = 0.66
var _texture: Texture2D
var _art: Rect2
var _study: int
var _time: float = 0.0
var _surface: Array[Cell] = []
var _inside: Array[Cell] = []


func setup(texture: Texture2D, study: int) -> void:
	_texture = texture
	_study = study
	var fitted: Vector2 = texture.get_size() * minf(
		251.0 / texture.get_width(), 161.0 / texture.get_height()
	)
	_art = Rect2(-fitted * 0.5, fitted)
	var image: Image = texture.get_image()
	var random := RandomNumberGenerator.new()
	random.seed = 19331 + study
	var anchors: Array[Vector2] = []
	for index: int in 3:
		anchors.append(_sample_point(random, image, 24.0))
	for index: int in (36 if study == Study.SURFACE else 23):
		var cell: Cell = _make_cell(random, _sample_point(random, image, 4.0))
		cell.period = random.randf_range(3.3, 6.2)
		cell.radius = random.randf_range(1.4, 4.2)
		_surface.append(cell)

	var inside_count: int = 84 if study == Study.INTERIOR else 53
	var seam_angle: float = -0.53
	for index: int in inside_count:
		var anchor: Vector2 = anchors[index % anchors.size()]
		var offset: Vector2 = Vector2(random.randfn(0.0, 12.0), random.randfn(0.0, 8.0))
		if study == Study.VEIN:
			offset.x *= 2.3
			offset.y *= 0.27
			offset = offset.rotated(seam_angle)
		var point: Vector2 = anchor + offset.limit_length(28.0)
		if not _on_salt(image, point, 6.0):
			continue
		var cell: Cell = _make_cell(random, point)
		cell.period = random.randf_range(0.54, 1.35)
		cell.radius = random.randf_range(2.1, 6.2)
		if study == Study.VEIN:
			cell.period = 1.65
			cell.phase = -offset.rotated(-seam_angle).x / 56.0 + index % 3 * 0.33
		_inside.append(cell)
	queue_redraw()


func reset() -> void:
	_time = 0.0
	queue_redraw()


func advance(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if _texture == null:
		return
	var floor_y: float = _art.end.y - 1.0
	draw_line(Vector2(-180, floor_y), Vector2(180, floor_y), Color("#41343a"), 1.0)

	# A dark copy gives the rear cells a backdrop. The translucent art goes over them.
	draw_texture_rect(_texture, _art, false, Color(0.0, 0.0, 0.0, 0.54))
	for cell: Cell in _inside:
		_draw_interior(cell)
	draw_texture_rect(_texture, _art, false, Color(1.0, 1.0, 1.0, salt_opacity))
	for cell: Cell in _surface:
		_draw_surface(cell)


func _draw_interior(cell: Cell) -> void:
	var age: float = fposmod(_time / cell.period + cell.phase, 1.0)
	var pulse: float = smoothstep(0.0, 0.46, age) * (1.0 - smoothstep(0.54, 0.92, age))
	if pulse < 0.02:
		return
	var radius: float = cell.radius * (0.25 + age)
	var strength: float = 0.58 if _study == Study.SURFACE else 1.0
	draw_circle(cell.at, radius * 1.45, Color(CORE_SHADOW, pulse * 0.72 * strength))
	_crystal(cell.at, radius, cell.heading, Color(CORE, pulse * strength))
	draw_circle(cell.at, radius * 0.34, Color(SALT, pulse * strength), true, -1.0, true)


func _draw_surface(cell: Cell) -> void:
	var age: float = fposmod(_time / cell.period + cell.phase, 1.0)
	if age < 0.7:
		var growth: float = smoothstep(0.06, 0.67, age)
		var fade: float = 1.0 if cell.bursts else 1.0 - smoothstep(0.53, 0.7, age)
		if growth * fade > 0.01:
			var radius: float = cell.radius * growth
			draw_circle(cell.at + Vector2(1.0, 1.0), radius, Color("#6d5454", fade * growth))
			_crystal(cell.at, radius, cell.heading, Color(SALT, fade * growth))
		return
	if not cell.bursts:
		return

	var release: float = (age - 0.7) / 0.3
	var alpha: float = pow(1.0 - release, 1.45)
	if _study == Study.RINGS:
		var radius: float = 2.0 + release * 24.0
		draw_arc(cell.at, radius, cell.heading, cell.heading + TAU * 0.86, 22,
			Color(SALT, alpha * 0.8), 1.25, true)
		draw_arc(cell.at, radius * 0.63, cell.heading + 0.9, cell.heading + 5.0, 16,
			Color(CORE, alpha * 0.45), 1.0, true)

	var grains: int = 11 if _study == Study.SPALL else 7
	for index: int in grains:
		var heading: float = cell.heading + index * TAU / grains
		var direction := Vector2.from_angle(heading)
		var travel: float = release * (12.0 + 4.5 * (index % 4))
		var drift := Vector2(release * 12.0, -release * 7.0)
		if _study == Study.WICKING:
			drift = Vector2(18.0 * release * release, -42.0 * release)
			direction *= Vector2(0.52, 0.35)
		if _study == Study.SPALL:
			drift.y += 45.0 * release * release
		var at: Vector2 = cell.at + direction * travel + drift
		if _study == Study.SPALL and index % 3 == 0:
			_crystal(at, 2.8, heading + release * 5.0, Color(SALT, alpha))
		else:
			draw_circle(at, (1.0 + 0.27 * (index % 3)) * (1.0 - release * 0.48),
				Color(SALT, alpha), true, -1.0, true)


func _crystal(at: Vector2, radius: float, heading: float, color: Color) -> void:
	var axis: Vector2 = Vector2.from_angle(heading) * radius
	var side: Vector2 = axis.orthogonal() * 0.58
	draw_colored_polygon(PackedVector2Array([at + axis, at + side, at - axis, at - side]), color)


func _make_cell(random: RandomNumberGenerator, point: Vector2) -> Cell:
	var cell := Cell.new()
	cell.at = point
	cell.phase = random.randf()
	cell.heading = random.randf_range(0.0, TAU)
	cell.bursts = random.randf() < 0.42
	return cell


func _sample_point(random: RandomNumberGenerator, image: Image, margin: float) -> Vector2:
	for attempt: int in 512:
		var point := Vector2(
			random.randf_range(_art.position.x, _art.end.x),
			random.randf_range(_art.position.y, _art.end.y)
		)
		if _on_salt(image, point, margin):
			return point
	return _art.get_center()


func _on_salt(image: Image, point: Vector2, margin: float) -> bool:
	for direction: Vector2 in [
		Vector2.ZERO, Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT,
		Vector2(-0.707, -0.707), Vector2(0.707, -0.707),
		Vector2(-0.707, 0.707), Vector2(0.707, 0.707),
	]:
		var uv: Vector2 = (point + margin * direction - _art.position) / _art.size
		if not Rect2(0.0, 0.0, 1.0, 1.0).has_point(uv):
			return false
		var pixel := Vector2i(uv * Vector2(image.get_size()))
		if image.get_pixelv(pixel).a < 0.8:
			return false
	return true
