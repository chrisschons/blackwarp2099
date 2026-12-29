@tool
class_name ComboFind
extends Node2D
## A punch combo to find in the world: come close to read what it does, Use to learn it for good
## (Progress.unlocked_combos: dungeon runs have it too). Gone from its area once learned.

const RANGE: float = 95.0
const CREAM: Color = Color("#ece4d0")
const DIM: Color = Color("#b9b2c9")
const SIZE: float = 24.0

## One of content/combos.
@export var combo: BeastDef:
	set(v):
		combo = v
		queue_redraw()

var _t: float = 0.0
var _near: bool = false
var _gone: bool = false


func _ready() -> void:
	z_index = 5
	set_process(not Engine.is_editor_hint())
	if Engine.is_editor_hint():
		return
	if combo == null or combo.id() in Progress.unlocked_combos:
		_gone = true
		queue_free()
		return
	add_to_group(&"usable")
	add_to_group(Area.GLOW)


func _process(delta: float) -> void:
	_t += delta
	var p: Player = Combat.current.player if Combat.current != null else null
	_near = p != null and p.global_position.distance_to(global_position) < RANGE
	queue_redraw()


func use_range() -> float:
	return 0.0 if _gone else RANGE


func prompt() -> String:
	return "Learn"


func use() -> void:
	if _gone:
		return
	_gone = true
	Progress.unlocked_combos.append(combo.id())
	Progress.save_file()
	Events.combo_found.emit(combo)
	if Combat.current != null:
		Combat.current.fx.sparks(global_position, combo.color, 22, 1.4)
	var t: Tween = create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.35)
	t.tween_callback(queue_free)


func _draw() -> void:
	if combo == null:
		return
	var at: Vector2 = Vector2(0.0, sin(_t * 2.0) * 5.0)
	draw_circle(at, SIZE * (2.0 + 0.15 * sin(_t * 3.0)), Color(combo.color, 0.25))
	draw_circle(at, SIZE * 1.45, Fx.INK)
	draw_arc(at, SIZE * 1.45, 0.0, TAU, 40, combo.color, 3.0, true)
	for i: int in 3:  # three claw marks
		var x: float = (i - 1) * SIZE * 0.6
		var tall: float = SIZE * (0.95 if i == 1 else 0.7)
		var mark: PackedVector2Array = [at + Vector2(x + 8.0, -tall), at + Vector2(x + 6.0, 0.0), at + Vector2(x - 7.0, tall), at + Vector2(x - 5.0, -2.0)]
		draw_colored_polygon(mark, combo.color)
	_line("PUNCH COMBO", 52.0, 11, DIM)
	_line(combo.name, 71.0, 17, CREAM)
	if _near:
		_line(combo.caption, 89.0, 12, CREAM)
		_line("Keep tapping %s to reach it" % InputNames.short(&"beast"), 105.0, 12, DIM)


func _line(text: String, y: float, size: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	size *= 2  # (twice as big at half scale: the camera shows areas at about 2×, and this stays sharp)
	var x: float = -font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	draw_set_transform(Vector2(0.0, y), 0.0, Vector2(0.5, 0.5))
	draw_string_outline(font, Vector2(x, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 12, Fx.INK)
	draw_string(font, Vector2(x, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	draw_set_transform(Vector2.ZERO)
