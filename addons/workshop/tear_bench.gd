@tool
extends "res://addons/workshop/stage_bench.gd"
## The Tears bench (the Warp's): the open TearDef on real Tear pieces in the stage (stage.gd). Add
## falls and water beside them to see how the halos cut and bend them. Edits in the inspector show
## at once. Not here (play only): the leaking motes and the hum.

var _def: TearDef
var _open_btn: Button


func _setup() -> Dictionary:
	_def = load(path) as TearDef if ResourceLoader.exists(path) else null
	if _def == null:
		return {}
	return { "kind": "tear", "label": "Warp (%s)" % path.get_file().get_basename(), "looks": { "tear": _def },
		"prefix": "tear_" }


## Setting a tear's def runs its look again.
func _restyle() -> void:
	for t: Node2D in own_pieces():
		(t as Tear).def = _def


func _fill_extra(bar: HBoxContainer) -> void:
	_open_btn = _button(bar, "Close", "", _toggle, "Open or close the tears (over the piece's open time, as in play)")
	_button(bar, "Restart", "", func() -> void: stage.call(&"remake", "tear"),
		"New tears, fully open, where they are (their spin and clock from the start)")
	stage.connect(&"changed", _say_open)
	_say_open()


func _toggle() -> void:
	var tears: Array[Node2D] = own_pieces()
	if tears.is_empty():
		return
	var open: bool = not (tears[0] as Tear).is_opening()
	for t: Node2D in tears:
		if (t as Tear).is_opening() != open:
			(t as Tear).toggle()
	_say_open()


func _say_open() -> void:
	if _open_btn == null:
		return
	var tears: Array[Node2D] = own_pieces()
	_open_btn.disabled = tears.is_empty()
	_open_btn.text = "Close" if tears.is_empty() or (tears[0] as Tear).is_opening() else "Open"
