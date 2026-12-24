@tool
extends Node2D
## Draws salt particles on a parent sprite or in a standalone placement mask.

enum Study { SURFACE, INTERIOR, VEIN, RINGS, SPALL, WICKING }

class Cell:
	var at: Vector2
	var period: float
	var phase: float
	var radius: float
	var heading: float
	var bursts: bool


@export var study: Study = Study.INTERIOR
## Optional silhouette for a standalone effect. Only its alpha is sampled.
@export var placement_mask: Texture2D:
	set(value):
		placement_mask = value
		if is_node_ready():
			_configure_effect()

var salt_opacity: float = 0.66
var _chip_scale: float = 1.0
var _burst_travel_scale: float = 1.0
var _spall_fall: float = 45.0
var _effect_rect: Rect2
var _texture: Texture2D
var _art: Rect2
var _study: int
var _time: float = 0.0
var _surface: Array[Cell] = []
var _inside: Array[Cell] = []


func _ready() -> void:
	_configure_effect()


func _configure_effect() -> void:
	var sprite: Sprite2D = get_parent() as Sprite2D
	var mask: Texture2D = placement_mask
	if mask == null and sprite != null:
		mask = sprite.texture
	set_process(mask != null and not Engine.is_editor_hint())
	_effect_rect = Rect2()
	if mask == null:
		_texture = null
		queue_redraw()
		return
	var size: Vector2 = mask.get_size()
	_effect_rect = Rect2(-size * 0.5, size) if placement_mask != null else sprite.get_rect()
	setup(mask, study, study == Study.SURFACE)


func _process(delta: float) -> void:
	advance(delta)


func setup(texture: Texture2D, reaction: int, surface_only: bool = false) -> void:
	_texture = texture
	_study = reaction
	_surface.clear()
	_inside.clear()
	var fitted: Vector2 = texture.get_size() * minf(
		251.0 / texture.get_width(), 161.0 / texture.get_height()
	)
	_art = Rect2(-fitted * 0.5, fitted)
	var image: Image = texture.get_image()
	var random := RandomNumberGenerator.new()
	random.seed = 19331 + _study
	var anchors: Array[Vector2] = []
	for index: int in 3:
		anchors.append(_sample_point(random, image, 24.0))
	for index: int in (36 if _study == Study.SURFACE else 23):
		var cell: Cell = _make_cell(random, _sample_point(random, image, 4.0))
		cell.period = random.randf_range(3.3, 6.2)
		cell.radius = random.randf_range(2.1, 5.0)
		_surface.append(cell)

	if surface_only:
		queue_redraw()
		return

	var inside_count: int = 84 if _study == Study.INTERIOR else 53
	var seam_angle: float = -0.53
	for index: int in inside_count:
		var anchor: Vector2 = anchors[index % anchors.size()]
		var offset: Vector2 = Vector2(random.randfn(0.0, 12.0), random.randfn(0.0, 8.0))
		if _study == Study.VEIN:
			offset.x *= 2.3
			offset.y *= 0.27
			offset = offset.rotated(seam_angle)
		var point: Vector2 = anchor + offset.limit_length(28.0)
		if not _on_salt(image, point, 6.0):
			continue
		var cell: Cell = _make_cell(random, point)
		cell.period = random.randf_range(0.54, 1.35)
		cell.radius = random.randf_range(2.1, 6.2)
		if _study == Study.VEIN:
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
	if _effect_rect.has_area():
		draw_set_transform(_effect_rect.get_center(), 0.0, _effect_rect.size / _art.size)
		_draw_reactions()
		return
	var floor_y: float = _art.end.y - 1.0
	draw_line(Vector2(-180, floor_y), Vector2(180, floor_y), Color("#41343a"), 1.0)

	# The backing gives Active Interior a surface behind its particles.
	draw_texture_rect(_texture, _art, false, Color("#605751"))
	var behind_sprite: bool = _study == Study.INTERIOR
	if not behind_sprite:
		_draw_salt_face()
	_draw_reactions()
	if behind_sprite:
		_draw_salt_face()


func _draw_reactions() -> void:
	for cell: Cell in _inside:
		_draw_interior(cell)
	for cell: Cell in _surface:
		_draw_surface(cell)


func _draw_salt_face() -> void:
	draw_texture_rect(_texture, _art, false, Color(1.0, 1.0, 1.0, salt_opacity))


func _draw_interior(cell: Cell) -> void:
	var age: float = fposmod(_time / cell.period + cell.phase, 1.0)
	var growth: float = smoothstep(0.0, 0.46, age)
	var collapse: float = 1.0 - smoothstep(0.56, 0.95, age)
	var radius: float = cell.radius * growth * collapse
	if radius >= 0.75:
		_draw_chip(cell.at, radius, cell.heading)


func _draw_surface(cell: Cell) -> void:
	var age: float = fposmod(_time / cell.period + cell.phase, 1.0)
	if age < 0.7:
		var growth: float = smoothstep(0.06, 0.67, age)
		var collapse: float = 1.0 if cell.bursts else 1.0 - smoothstep(0.53, 0.7, age)
		var radius: float = cell.radius * growth * collapse
		if radius >= 0.75:
			_draw_chip(cell.at, radius, cell.heading)
		return
	if not cell.bursts:
		return

	var release: float = (age - 0.7) / 0.3
	var alpha: float = pow(1.0 - release, 1.45)
	if _study == Study.RINGS:
		var radius: float = 2.0 + release * 24.0
		draw_arc(cell.at, radius, cell.heading, cell.heading + TAU * 0.86, 22,
			Color(Color.WHITE, alpha * 0.6), 1.25, true)
		draw_arc(cell.at, radius * 0.63, cell.heading + 0.9, cell.heading + 5.0, 16,
			Color(Color.WHITE, alpha * 0.35), 1.0, true)

	var windborne: bool = _study == Study.VEIN
	var throws_chips: bool = windborne or _study == Study.SPALL
	var grains: int = 11 if throws_chips else 7
	for index: int in grains:
		var heading: float = cell.heading + index * TAU / grains
		var direction := Vector2.from_angle(heading)
		var travel: float = release * (12.0 + 4.5 * (index % 4))
		var drift := Vector2(release * 12.0, -release * 7.0)
		if _study == Study.WICKING:
			drift = Vector2(18.0 * release * release, -42.0 * release)
			direction *= Vector2(0.52, 0.35)
		if windborne:
			# The initial burst slows as the wind takes over.
			travel = (1.0 - pow(1.0 - release, 4.0)) * (6.0 + 2.5 * (index % 4))
			drift = _wind_drift(release, heading)
		if _study == Study.SPALL:
			drift.y += _spall_fall * release * release
		var at: Vector2 = cell.at + direction * travel * _burst_travel_scale + drift
		if throws_chips and index % 3 == 0:
			var shrink: float = smoothstep(0.45, 1.0, release) if windborne else release
			var radius: float = 2.8 * (1.0 - shrink)
			if radius >= 0.75:
				_draw_chip(at, radius, heading + release * 5.0)
		else:
			var grain: Vector2 = direction.normalized() * (1.0 + 0.22 * (index % 3)) * _chip_scale
			var edge: Vector2 = grain.orthogonal() * 0.6
			draw_colored_polygon(PackedVector2Array([at - grain, at + edge, at + grain,
				at + grain - edge]), Color(Color.WHITE, alpha))


static func _wind_drift(release: float, heading: float) -> Vector2:
	var carry: float = pow(release, 1.35)
	var flutter: float = (sin(heading + release * TAU) - sin(heading)) * release * 3.0
	return Vector2(carry * 60.0, -release * 29.0 + flutter)


func _draw_chip(at: Vector2, radius: float, heading: float) -> void:
	var axis: Vector2 = Vector2.from_angle(heading) * radius * _chip_scale
	var side: Vector2 = axis.orthogonal()
	var upper_left: Vector2 = at - axis * 0.8 - side * 0.56
	var upper_right: Vector2 = at + axis * 0.46 - side * 0.8
	var right: Vector2 = at + axis + side * 0.05
	var lower_right: Vector2 = at + axis * 0.64 + side * 0.7
	var lower_left: Vector2 = at - axis * 0.47 + side * 0.67
	var left: Vector2 = at - axis + side * 0.18
	draw_colored_polygon(PackedVector2Array([
		upper_left, upper_right, right, lower_right, lower_left, left,
	]), Color.WHITE)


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
