@tool
class_name Exit
extends Node2D
## Use in a door or near a connected area edge to travel to its entrance.

const EDGE_DEPTH: float = 200.0
const MOTE_SPACING: float = 26.0

@export var to: StringName
@export var at: StringName
@export var door: bool = false:
	set(value):
		door = value
		set_process(not door and not Engine.is_editor_hint())
		if is_node_ready() and not Engine.is_editor_hint():
			material = null if door else _glow
		queue_redraw()
@export var label: String = ""
@export var size: Vector2 = Vector2(80, 140):
	set(value):
		size = value
		queue_redraw()
## Auto uses the closest side to the saved box, for older areas.
@export_enum("auto", "left", "right", "top", "bottom") var side: String = "auto":
	set(value):
		side = value
		queue_redraw()

static var _mote: GradientTexture2D
static var _glow: CanvasItemMaterial
var _time: float = 0.0


func _enter_tree() -> void:
	add_to_group(&"exit")


func _ready() -> void:
	set_process(not door and not Engine.is_editor_hint())
	if Engine.is_editor_hint():
		set_notify_local_transform(true)
		return
	if _mote == null:
		var gradient: Gradient = Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.22, 0.5, 1.0])
		gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.52),
			Color(1, 1, 1, 0.13), Color(1, 1, 1, 0)])
		_mote = GradientTexture2D.new()
		_mote.gradient = gradient
		_mote.fill = GradientTexture2D.FILL_RADIAL
		_mote.fill_from = Vector2(0.5, 0.5)
		_mote.fill_to = Vector2(1.0, 0.5)
		_glow = CanvasItemMaterial.new()
		_glow.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	if not door:
		material = _glow


func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED:
		queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


static func nearest_side(bounds: Vector2, point: Vector2) -> String:
	var distances: Dictionary = {"left": point.x, "right": bounds.x - point.x,
		"top": point.y, "bottom": bounds.y - point.y}
	var nearest: String = "left"
	for edge: String in distances:
		if distances[edge] < distances[nearest]:
			nearest = edge
	return nearest


static func edge_rect(bounds: Vector2, edge: String) -> Rect2:
	var depth: Vector2 = bounds.min(Vector2(EDGE_DEPTH, EDGE_DEPTH))
	match edge:
		"left":
			return Rect2(0.0, 0.0, depth.x, bounds.y)
		"right":
			return Rect2(bounds.x - depth.x, 0.0, depth.x, bounds.y)
		"top":
			return Rect2(0.0, 0.0, bounds.x, depth.y)
	return Rect2(0.0, bounds.y - depth.y, bounds.x, depth.y)


func edge_side(bounds: Vector2, box_origin: Vector2) -> String:
	return nearest_side(bounds, box_origin + size * 0.5) if side == "auto" else side


func rect() -> Rect2:
	var area: Area = Area.current(self)
	if door or area == null:
		return Rect2(global_position, size)
	var bounds: Rect2 = edge_rect(area.size, edge_side(area.size, area.to_local(global_position)))
	bounds.position = area.to_global(bounds.position)
	return bounds


func focus_priority() -> int:
	if door:
		return 3
	var area: Area = Area.current(self)
	if area != null and edge_side(area.size, area.to_local(global_position)) in ["top", "bottom"]:
		return 2
	return 1


func prompt() -> String:
	return label if label != "" else ("Enter" if door else "Go")


func touches(p: Vector2, r: float) -> bool:
	var box: Rect2 = rect()
	return p.distance_squared_to(p.clamp(box.position, box.end)) < r * r


func _draw() -> void:
	var box: Rect2 = rect()
	box.position = to_local(box.position)
	if door:
		draw_rect(box, Fx.INK)
		draw_rect(box, Color("#ece4d0"), false, 2.0)
	elif Engine.is_editor_hint():
		draw_rect(box, Color(0.48, 0.88, 1.0, 0.45), false, 2.0)
	else:
		_draw_motes()
	if Engine.is_editor_hint():
		draw_string(ThemeDB.fallback_font, box.position + Vector2(4, -6),
			"→ %s %s" % [to, at], HORIZONTAL_ALIGNMENT_LEFT, -1, 14)


func _draw_motes() -> void:
	var area: Area = Area.current(self)
	var combat: Combat = Combat.current
	if area == null or combat == null or not is_instance_valid(combat.player) or _mote == null:
		return
	var origin: Vector2 = area.global_position
	var player: Vector2 = combat.player.global_position - origin
	var edge: String = edge_side(area.size, area.to_local(global_position))
	var horizontal: bool = edge in ["top", "bottom"]
	var normal: Vector2 = Vector2.DOWN if horizontal else Vector2.RIGHT
	var tangent: Vector2 = Vector2.RIGHT if horizontal else Vector2.DOWN
	var length: float = area.size.dot(tangent)
	var coordinate: float = area.size.dot(normal) if edge in ["bottom", "right"] else 0.0
	var distance: float = absf(player.dot(normal) - coordinate)
	var brightness: float = 1.0 - smoothstep(0.0, EDGE_DEPTH * 2.0, distance)
	if brightness <= 0.0:
		return
	var inward: Vector2 = -normal if coordinate > 0.0 else normal
	var view: Rect2 = area.view_rect().grow(90.0)
	var first: int = maxi(0, floori((view.position - origin).dot(tangent) / MOTE_SPACING))
	var last: int = ceili(minf(length, (view.end - origin).dot(tangent)) / MOTE_SPACING)
	for i: int in range(first, last):
		var phase: float = fposmod(_time * (0.24 + fposmod(i * 0.112, 0.20)) + i * 0.618, 1.0)
		var along: float = clampf((i + 0.5) * MOTE_SPACING + sin(i * 4.2 + phase * 3.0) * 11.0,
			0.0, length)
		var point: Vector2 = origin + normal * coordinate + tangent * along + inward * phase * 110.0
		var radius: float = (5.0 + fposmod(i * 3.71, 7.0)) * (1.0 + brightness * 0.4)
		var alpha: float = brightness * sin(PI * phase) * (1.0 - phase * 0.65)
		var extent: Vector2 = Vector2.ONE * radius
		draw_texture_rect(_mote, Rect2(to_local(point) - extent, extent * 2.0), false,
			Color(0.53, 0.87, 1.0, alpha))
