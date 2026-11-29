@tool
extends Node2D
## The ink tendril bench (plans/planet-core.md PC6): four tendrils side by side like the
## prototype's sheet (Claude outputs/core_tendrils_ink/step18_sheet_whitelines.png), each in a
## 1440 × 810 frame at half size. Edit content/core/ink_tendril.tres and they redraw.
## In play: R rerolls all four, W switches white / black outlines, P prints the cost.

@export var def: InkTendrilDef = preload("res://content/core/ink_tendril.tres")
@export var seeds: PackedInt32Array = PackedInt32Array([4, 7, 12, 21]):
	set(v):
		seeds = v
		_apply()
@export var white_lines: bool = true:
	set(v):
		white_lines = v
		_apply()
@export_tool_button("Reroll", "RandomNumberGenerator") var reroll_button: Callable = reroll

const FRAME: Vector2 = Vector2(1440, 810)
const GAP: float = 6.0


func _ready() -> void:
	_apply()


func reroll() -> void:
	var s: PackedInt32Array = PackedInt32Array()
	for _k: int in 4:
		s.append(randi() % 100000)
	seeds = s


func _tendrils() -> Array[InkTendril]:
	var out: Array[InkTendril] = []
	for c: Node in get_children():
		var t: InkTendril = c.get_node_or_null(^"Page/Tendril") as InkTendril
		if t != null:
			out.append(t)
	return out


func _apply() -> void:
	if not is_inside_tree():
		return
	var ts: Array[InkTendril] = _tendrils()
	for i: int in ts.size():
		ts[i].def = def
		ts[i].white_lines = white_lines
		if i < seeds.size():
			ts[i].seed = seeds[i]


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.physical_keycode:
		KEY_R:
			reroll()
		KEY_W:
			white_lines = not white_lines
		KEY_P:
			for t: InkTendril in _tendrils():
				print("seed %d: %d shapes, %d vertices, built in %.1f ms" % [t.seed, t.shape_count, t.vertex_count, t.build_usec / 1000.0])
