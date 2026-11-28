@tool
extends "res://addons/workshop/workspace.gd"
## A bench built on the Workshop's stage (stage.gd): the open item's look on real pieces of the
## bench's own kind, with other kinds to add beside them. A bench sets its kind and how the open item
## is used (_setup), adds its own tools (_fill_extra) and reacts to inspector edits (_restyle).

const STAGE: Script = preload("res://addons/workshop/stage.gd")

var stage: Control


## The bench's settings: { kind, label (its Add menu name), looks ({ kind: resource }), prefix }.
## Empty: the open item didn't load, no stage.
func _setup() -> Dictionary:
	return {}


## Inspector edits: show them on the pieces.
func _restyle() -> void:
	pass


## The bench's own tools, after the stage's.
func _fill_extra(_bar: HBoxContainer) -> void:
	pass


func _ready() -> void:
	super()
	if view == null:
		return
	var s: Dictionary = _setup()
	if s.is_empty():
		return
	stage = STAGE.new()
	stage.set(&"primary", s.kind)
	stage.set(&"primary_label", s.get("label", ""))
	stage.set(&"looks", s.get("looks", {}))
	stage.set(&"bench", view.get(&"bench"))
	stage.set(&"save_bench", func() -> void: view.call(&"save_bench"))
	stage.set(&"prefix", s.prefix)
	add_child(stage)
	if view.has_signal(&"edited") and not view.is_connected(&"edited", _restyle):
		view.connect(&"edited", _restyle)


func _exit_tree() -> void:
	if view != null and view.has_signal(&"edited") and view.is_connected(&"edited", _restyle):
		view.disconnect(&"edited", _restyle)


func fill_toolbar(bar: HBoxContainer) -> void:
	if stage != null:
		stage.call(&"fill_toolbar", bar, _button)
		_fill_extra(bar)
	super(bar)


## The bench's own pieces now.
func own_pieces() -> Array[Node2D]:
	var out: Array[Node2D] = []
	if stage != null:
		out.assign(stage.call(&"pieces_of", stage.get(&"primary")))
	return out
