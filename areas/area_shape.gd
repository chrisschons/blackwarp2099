@tool
class_name AreaShape
extends Polygon2D
## A flat shape in a room (a JS scene shape): filled with its colour (the depth tint comes from
## its DepthLayer), with a black outline a fixed number of screen pixels wide on the play layer.
## Solid ones block the player and shots: the Area builds their collision at load, at their true
## position (not where depth draws them).

## Blocks the player, enemies and shots.
@export var solid: bool = false
## Draw the black outline (the play layer's look).
@export var outlined: bool = false

## Outline width in world units (the Area keeps it at Area.OUTLINE_PX screen pixels).
var outline_width: float = 3.0:
	set(v):
		if absf(v - outline_width) > outline_width * 0.002:
			outline_width = v
			queue_redraw()


func _draw() -> void:
	if not outlined or polygon.size() < 3:
		return
	var pts: PackedVector2Array = polygon.duplicate()
	pts.append(polygon[0])
	draw_polyline(pts, Color.BLACK, outline_width, true)
	for p: Vector2 in polygon:  # round joins
		draw_circle(p, outline_width * 0.5, Color.BLACK)
