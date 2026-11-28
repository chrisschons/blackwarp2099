@tool
class_name CloudLook
extends Resource
## One time-of-day state's colours for a cloud (CloudDef day / sunset / night; plans/cloud-art.md).
## The shader blends the three by the look's cloud_sunset and cloud_night, then the look's light,
## cloud_tint, cloud_under and haze go over it.

## White in the drawing.
@export var body: Color = Color("#f2f1ee"):
	set(v):
		body = v
		emit_changed()
## The tone (grey in the drawing) and the underside (the look's cloud_under multiplies it there).
@export var under: Color = Color("#c9ccd8"):
	set(v):
		under = v
		emit_changed()
## The lines.
@export var ink: Color = Color("#0b0a12"):
	set(v):
		ink = v
		emit_changed()
