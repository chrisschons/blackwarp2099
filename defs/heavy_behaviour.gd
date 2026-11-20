@tool
class_name HeavyBehaviour
extends Resource
## A heavy's own code: its strike's shape (who it reaches), anything that lasts after the press
## (the ram's dash, the slam's ring) and its drawing. The slot does what every heavy shares: the
## input, the cooldown, the block, `Events.heavy` (see HeavySlot). Subclasses keep their shape
## numbers as exported fields (as GatlingBehaviour does). `st` is this heavy's own state in the
## slot (a Dictionary, emptied when the heavy changes).


## The press: the slot has already set the cooldown.
func strike(_slot: HeavySlot, _h: HeavyDef, _st: Dictionary) -> void:
	pass


## One physics step (every step, strike or not).
func tick(_slot: HeavySlot, _h: HeavyDef, _st: Dictionary, _delta: float) -> void:
	pass


## Draw onto the slot (player-relative coordinates, not flipped).
func draw(_canvas: Node2D, _slot: HeavySlot, _h: HeavyDef, _st: Dictionary) -> void:
	pass
