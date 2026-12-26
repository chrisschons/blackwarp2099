class_name DungeonOffer
extends Node2D
## A relic set out in a vault: Use takes it, and the other one goes. What it does is written under it.

signal taken

const RANGE: float = 85.0
const WIDTH: float = 230.0

var relic: RelicDef
var id: StringName
var _t: float = 0.0
var _gone: bool = false


func _enter_tree() -> void:
	add_to_group(&"usable")
	add_to_group(AtmosphereDef.GLOW)


func use_range() -> float:
	return 0.0 if _gone else RANGE


func prompt() -> String:
	return "Take %s" % relic.name


func use() -> void:
	if _gone:
		return
	Run.add_relic(id)
	taken.emit()
	fade()


func fade() -> void:
	_gone = true
	var t: Tween = create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.35)
	t.tween_callback(queue_free)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	if relic == null:
		return
	var up: Vector2 = Vector2(0, sin(_t * 2.0) * 4.0)
	var r: float = 17.0
	draw_circle(up, r * 2.0, Color(relic.color, 0.16 + 0.05 * sin(_t * 3.0)))
	var gem: PackedVector2Array = [up + Vector2(0, -r), up + Vector2(r * 0.8, 0), up + Vector2(0, r), up + Vector2(-r * 0.8, 0)]
	draw_colored_polygon(gem, relic.color)
	gem.append(gem[0])
	draw_polyline(gem, Fx.INK, 2.5, true)
	# Drawn twice as big at half scale: the camera shows the room at about 2×, and this stays sharp.
	draw_set_transform(Vector2(0, 52), 0.0, Vector2(0.5, 0.5))
	var font: Font = ThemeDB.fallback_font
	var w: float = WIDTH * 2.0
	var at: Vector2 = Vector2(-WIDTH, 0)
	draw_string_outline(font, at, relic.name, HORIZONTAL_ALIGNMENT_CENTER, w, 30, 12, Fx.INK)
	draw_string(font, at, relic.name, HORIZONTAL_ALIGNMENT_CENTER, w, 30, Color("#ffd447"))
	draw_multiline_string_outline(font, at + Vector2(0, 34), relic.caption, HORIZONTAL_ALIGNMENT_CENTER, w, 21, 5, 10, Fx.INK)
	draw_multiline_string(font, at + Vector2(0, 34), relic.caption, HORIZONTAL_ALIGNMENT_CENTER, w, 21, 5, Color("#ece4d0"))
	draw_set_transform(Vector2.ZERO)
