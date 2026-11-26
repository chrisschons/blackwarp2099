class_name Aura
extends Node
## Puts a looping effect on its parent (the parent is the effect's host: it emits from the parent's
## outline, trails behind it when it moves). Drop it under an NPC, a pickup or a prop.
## Stops when it leaves the tree.

@export var effect: EffectDef
## The caller's colour (otherwise the effect's own).
@export var use_color: bool = false
@export var color: Color = Color.WHITE

var _inst: Dictionary = {}


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_start.call_deferred()


func _start() -> void:
	var host: Node2D = get_parent() as Node2D
	var combat: Combat = Combat.current
	if effect == null or host == null or combat == null or combat.fx == null:
		return
	var args: Dictionary = { "host": host }
	if use_color:
		args["color"] = color
	_inst = combat.fx.play(effect, args)


func _exit_tree() -> void:
	if not _inst.is_empty():
		_inst.stopped = true
