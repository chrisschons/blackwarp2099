@tool
class_name ScreenTall
extends Sprite2D
## A tall background picture that pans up and down like the Backdrop: with the camera at the top
## of the area its top meets the top of the screen, at the bottom of the area its bottom meets the
## bottom of the screen, and in between it slides proportionally (slower than the world when it is
## shorter than the area). Its scale stays as you set it; left/right it moves like anything else
## on its layer. Put it in a DepthLayer (e.g. `-600 towers`).
## In the editor it shows as placed.


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or texture == null:
		return
	var parent: CanvasItem = get_parent() as CanvasItem
	var a: Area = Area.current(self)
	if parent == null or a == null:
		return
	# How far down the area the camera is: 0 at the top, 1 at the bottom.
	var view: Rect2 = a.view_rect()
	var top: float = a.to_local(view.position).y
	var view_h: float = view.size.y / maxf(a.global_scale.y, 0.0001)
	var f: float = 0.5
	if a.size.y > view_h:
		f = clampf(top / (a.size.y - view_h), 0.0, 1.0)
	# The picture's height on screen, and where its top goes on screen for that f.
	var to_screen: Transform2D = parent.get_global_transform_with_canvas()
	var r: Rect2 = get_rect()  # own rect: accounts for centered, offset, region
	var h_screen: float = r.size.y * scale.y * to_screen.get_scale().y
	var vp_h: float = get_viewport().get_visible_rect().size.y
	var screen_top: float = -(h_screen - vp_h) * f
	# Back into the layer's coordinates (keeping x as placed).
	var local_top: float = (to_screen.affine_inverse() * Vector2(0.0, screen_top)).y
	position.y = local_top - r.position.y * scale.y
