@tool
class_name WeaponBehaviour
extends Resource
## A weapon's own code, for weapons that aren't just "fire on_fire every cooldown" (the Godot
## version of the JS `behaviour` field). Subclasses keep their numbers as exported fields and
## override tick / draw / speed. `st` is that weapon's own state in its slot (a Dictionary).

## The colour of what it draws (when it has no projectiles to take a colour from).
@export var color: Color = Color("#ece4d0")


## Is an enemy at `offset` from the player (radius `r`) inside an arc in front (facing `face`), out
## to `reach_` and `half` radians each way? Its radius counts both for the reach and for the angle.
## (The Scythe's sweep, the Mace's swing.)
static func in_arc(offset: Vector2, r: float, face: float, reach_: float, half: float) -> bool:
	var d: float = offset.length()
	if d > reach_ + r:
		return false
	if d <= r:
		return true  # on top of you
	var off_angle: float = absf(Vector2(face, 0.0).angle_to(offset))
	return off_angle <= half + asin(minf(1.0, r / d))


## One physics step. held: the slot's button (or auto-fire).
func tick(_slot: PrimarySlot, _w: WeaponDef, _st: Dictionary, _held: bool, _delta: float) -> void:
	pass


## Draw onto the slot's canvas (player-relative coordinates, not flipped).
func draw(_canvas: Node2D, _slot: PrimarySlot, _w: WeaponDef, _st: Dictionary) -> void:
	pass


## The player's speed factor while this weapon is doing what it does (1 = full speed).
func speed(_st: Dictionary) -> float:
	return 1.0
