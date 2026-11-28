@tool
extends "res://addons/workshop/stage_bench.gd"
## The Fluids bench: the open WaterFeelDef (how water moves: springs, pushes, limits; calm.tres,
## goo.tres, oil.tres) on real Water pieces in the stage (stage.gd: place, resize, duplicate; add
## tears and falls beside them). Double-click the water for waves. The feel's settings are in the
## inspector beside this; water picks up edits as it runs. The water's look (colours, bands,
## halftone) is set on the piece in the area, not in the feel: here it's the piece's defaults.
## Not here (play only): splashes from bodies, the chop from the area's wind, lamp reflections.

var _def: WaterFeelDef


func _setup() -> Dictionary:
	_def = load(path) as WaterFeelDef if ResourceLoader.exists(path) else null
	if _def == null:
		return {}
	return { "kind": "water", "label": "Water (%s)" % path.get_file().get_basename(), "looks": { "water": _def },
		"prefix": "fluid_" }


## Water retunes from its feel every step; setting it again does it now.
func _restyle() -> void:
	for n: Node2D in own_pieces():
		(n as Water).feel = _def


func _fill_extra(bar: HBoxContainer) -> void:
	_button(bar, "Waves", "", _waves, "A push across the middle of each water (or double-click the water)")


func _waves() -> void:
	for n: Node2D in own_pieces():
		var w: Water = n as Water
		w.disturb((w.left + w.right) * 0.5, (w.right - w.left) * 0.25, 6.0)
