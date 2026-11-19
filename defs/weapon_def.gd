@tool
class_name WeaponDef
extends Resource
## A primary or a special. What it fires lives in `on_fire`; the slot does the timing.

enum Slot { PRIMARY, SPECIAL }

@export var name: String = ""
@export var slot: Slot = Slot.PRIMARY:
	set(v):
		slot = v
		notify_property_list_changed()
## Primary: seconds between shots. Special: seconds after a release before the next charge.
@export_range(0, 5, 0.005, "suffix:s") var cooldown: float = 0.0
## How strongly its hits set off relics (many small bullets: less).
@export_range(0, 2, 0.05) var proc: float = 1.0

@export_group("Fire")
## Fired together on each shot.
@export var on_fire: Array[ProjectileDef] = []
## Launch point, from the player's centre, facing right.
@export var from: Vector2 = Vector2.ZERO
## How much of the player's velocity each projectile keeps (x, y).
@export var inherit: Vector2 = Vector2.ZERO

@export_group("Charge")
## Charges at full charge (the slot's charge, 0 to 1, times this; at least 1). One projectile
## set is fired per charge.
@export_range(0, 20, 1) var charges_max: int = 0
## What changes when released at full charge.
@export var full_charge: FullChargeDef

@export_group("Volley")
## The charges' projectile sets come out this far apart.
@export_range(0, 1, 0.005, "suffix:s") var volley_every: float = 0.0
## Later ones in a volley are thrown this much harder (fraction of speed).
@export_range(0, 2, 0.05) var volley_farther: float = 0.0
## Later ones in a volley get this much more lift.
@export_range(0, 1000, 5, "suffix:px/s") var volley_higher: float = 0.0


## The weapon's colour (muzzle sparks, the orb ring): its first projectile's.
func main_color() -> Color:
	return on_fire[0].color if not on_fire.is_empty() and on_fire[0] != null else Color("#ece4d0")


func _validate_property(property: Dictionary) -> void:
	var special_only: Array[String] = ["charges_max", "full_charge",
		"volley_every", "volley_farther", "volley_higher", "Charge", "Volley"]
	if slot != Slot.SPECIAL and property.name in special_only:
		_hide(property)


## Hidden fields still save; hidden group headers aren't properties at all.
func _hide(property: Dictionary) -> void:
	var is_group: bool = property.usage & (PROPERTY_USAGE_GROUP | PROPERTY_USAGE_SUBGROUP) != 0
	property.usage = PROPERTY_USAGE_NONE if is_group else PROPERTY_USAGE_NO_EDITOR
