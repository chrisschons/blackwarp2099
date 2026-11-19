@tool
class_name WeaponBehaviour
extends Resource
## A weapon's own code, for weapons that aren't just "fire on_fire every cooldown" (the Godot
## version of the JS `behaviour` field). Subclasses keep their numbers as exported fields and
## override tick / draw / speed. `st` is that weapon's own state in its slot (a Dictionary).

## The colour of what it draws (when it has no projectiles to take a colour from).
@export var color: Color = Color("#ece4d0")


## One physics step. held: the slot's button (or auto-fire).
func tick(_slot: PrimarySlot, _w: WeaponDef, _st: Dictionary, _held: bool, _delta: float) -> void:
	pass


## Draw onto the slot's canvas (player-relative coordinates, not flipped).
func draw(_canvas: Node2D, _slot: PrimarySlot, _w: WeaponDef, _st: Dictionary) -> void:
	pass


## The player's speed factor while this weapon is doing what it does (1 = full speed).
func speed(_st: Dictionary) -> float:
	return 1.0
