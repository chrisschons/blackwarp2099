@tool
class_name Backdrop
extends CanvasLayer
## A room's sky: its background colour, and a big picture behind everything that barely moves
## (port of draw.js drawBackdrop). The picture covers the screen with `scroll` to spare and pans
## across that spare as the camera crosses the room.

@export var color: Color = Color("#05040a"):
	set(v):
		color = v
		if _fill != null:
			_fill.color = v
@export var texture: Texture2D:
	set(v):
		texture = v
		if _pic != null:
			_pic.texture = v
## How much spare picture there is to pan across (0.2: 20%).
@export_range(0, 2, 0.05) var scroll: float = 0.2

var _fill: ColorRect
var _pic: Sprite2D


func _ready() -> void:
	layer = -10
	_fill = ColorRect.new()
	_fill.color = color
	_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fill, false, INTERNAL_MODE_FRONT)
	_pic = Sprite2D.new()
	_pic.centered = false
	_pic.texture = texture
	add_child(_pic, false, INTERNAL_MODE_FRONT)


func _process(_delta: float) -> void:
	if texture == null or Engine.is_editor_hint():
		_pic.visible = texture != null and not Engine.is_editor_hint()
		return
	_pic.visible = true
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var spare: float = 1.0 + scroll
	var ts: Vector2 = texture.get_size()
	var k: float = maxf(vp.x * spare / ts.x, vp.y * spare / ts.y)
	var size: Vector2 = ts * k
	var f: Vector2 = Vector2(0.5, 0.5)
	var room: Area = get_parent() as Area
	if room != null:
		var view: Rect2 = room.view_rect()
		if room.size.x > view.size.x:
			f.x = clampf(view.position.x / (room.size.x - view.size.x), 0.0, 1.0)
		if room.size.y > view.size.y:
			f.y = clampf(view.position.y / (room.size.y - view.size.y), 0.0, 1.0)
	_pic.scale = Vector2(k, k)
	_pic.position = -(size - vp) * f
