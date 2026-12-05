extends Node2D

const AMBER: Array[Color] = [Color("#ef5721"), Color("#ffad38"), Color("#fff2a6")]
const BLUE: Array[Color] = [Color("#345ee9"), Color("#3bd8f7"), Color("#d9fcff")]
const SEGMENTS: int = 32

var dimensions: Vector2
var elapsed: float = 0.0
var wind: float = 0.0
var blue: bool = false


func _draw() -> void:
	var palette: Array[Color] = BLUE if blue else AMBER
	var radius: Vector2 = dimensions * Vector2(0.52, 0.29)
	var center: Vector2 = Vector2(0.0, -dimensions.y * 0.49)
	var angle: float = elapsed * 8.0
	var head_radius: float = dimensions.y * 0.04
	draw_circle(center, maxf(dimensions.y * 0.045, 2.0), Color("#354658"), false, 1.0, true)
	_draw_band(center, radius, angle, 2.65, head_radius, palette[0])
	_draw_band(center, radius, angle, 1.78, head_radius * 0.69, palette[1])
	_draw_band(center, radius, angle, 1.05, head_radius * 0.38, palette[2])
	draw_circle(center + Vector2.from_angle(angle) * radius, head_radius * 0.58, palette[2], true, -1.0, true)


func _draw_band(center: Vector2, radius: Vector2, angle: float, arc: float, width: float, color: Color) -> void:
	var outline: PackedVector2Array = PackedVector2Array()
	outline.resize(SEGMENTS * 2 + 1)
	for i: int in range(SEGMENTS):
		var fraction: float = float(i) / SEGMENTS
		var offset: float = fraction * arc
		var direction: Vector2 = Vector2.from_angle(angle - offset)
		var point: Vector2 = _trail_point(center, radius, direction, offset)
		var normal: Vector2 = Vector2(direction.x / radius.x, direction.y / radius.y).normalized()
		var taper: float = pow(1.0 - fraction, 0.8)
		var edge: Vector2 = normal * width * taper
		outline[i] = point + edge
		outline[SEGMENTS * 2 - i] = point - edge
	outline[SEGMENTS] = _trail_point(center, radius, Vector2.from_angle(angle - arc), arc)
	draw_colored_polygon(outline, color)


func _trail_point(center: Vector2, radius: Vector2, direction: Vector2, offset: float) -> Vector2:
	return center + direction * radius + Vector2(wind * offset * offset * dimensions.x * 0.02, 0.0)
