@tool
extends Node2D
## A plain grid over `size`: a line every `step`, a stronger one every `major` steps.

@export var size: Vector2 = Vector2(3000, 2000):
	set(v):
		size = v
		queue_redraw()
@export var step: float = 50.0:
	set(v):
		step = maxf(4.0, v)
		queue_redraw()
@export var major: int = 5
@export var background: Color = Color(0.09, 0.09, 0.12)
@export var line: Color = Color(1, 1, 1, 0.05)
@export var major_line: Color = Color(1, 1, 1, 0.12)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), background)
	var i: int = 0
	var x: float = 0.0
	while x <= size.x:
		draw_line(Vector2(x, 0), Vector2(x, size.y), major_line if i % major == 0 else line, 1.0)
		x += step
		i += 1
	i = 0
	var y: float = 0.0
	while y <= size.y:
		draw_line(Vector2(0, y), Vector2(size.x, y), major_line if i % major == 0 else line, 1.0)
		y += step
		i += 1
