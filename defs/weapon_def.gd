@tool
class_name WeaponDef
extends Resource
## A primary (shown as Fast) or a special (shown as Heavy). The melee, Beast, is a BeastDef. What it fires lives in `on_fire`; the slot does the timing.

enum Slot { PRIMARY, SPECIAL }
enum Pattern { FAN, SCATTER }
## How a special sends its projectiles: lobbed (forward and up, falling), or straight ahead.
enum Throw { LOB, FORWARD }
## What a special's charges become: a volley (one throw per charge), or one throw that carries them
## (its split count and ground run grow with them).
enum ChargesAs { VOLLEY, ONE_SHOT }
## What kind of summon a special is: a super is made from these (SuperRecipe).
enum Family { NONE, BOMB, DRILL, MISSILE, TENTACLE, SHARD, QUAKE, TEAR }

@export var name: String = ""
@export var slot: Slot = Slot.PRIMARY:
	set(v):
		slot = v
		notify_property_list_changed()
## Specials: its type, for the super.
@export var family: Family = Family.NONE
## Primary: seconds between shots. Special: seconds after a release before the next charge.
@export_range(0, 5, 0.005, "suffix:s") var cooldown: float = 0.0
## How strongly its hits set off relics (many small bullets: less).
@export_range(0, 2, 0.05) var proc: float = 1.0
## Its own code (Gatling, Blades, Chainsaw). Its numbers are in the behaviour.
@export var behaviour: WeaponBehaviour

@export_group("Fire")
## Fired together on each shot.
@export var on_fire: Array[ProjectileDef] = []
## Launch point, from the player's centre, facing right.
@export var from: Vector2 = Vector2.ZERO
## How much of the player's velocity each projectile keeps (x, y).
@export var inherit: Vector2 = Vector2.ZERO
## Each on_fire projectile is fired this many times per shot.
@export_range(1, 32, 1) var count: int = 1
## How the `count` copies spread: an even fan, or random within `arc`.
@export var pattern: Pattern = Pattern.FAN
## Width of the fan or the scatter.
@export_range(0, 3.1416, 0.01, "suffix:rad") var arc: float = 0.0
## At most this many of its projectiles out at once. 0: no limit.
@export_range(0, 20, 1) var limit: int = 0
## Tune.bullet_speed applies to its shots.
@export var uses_bullet_speed: bool = true

@export_group("Feel")
## Pushes the player back this far on each shot.
@export_range(0, 50, 0.5, "suffix:px") var kick: float = 0.0
## Screen shake on each shot.
@export_range(0, 10, 0.5) var fire_shake: float = 0.0
## Sparks at the muzzle on each shot.
@export_range(0, 20, 1) var muzzle_sparks: int = 2
## Specials: kick and shake grow this much per charge.
@export_range(0, 20, 0.1, "suffix:px") var kick_per_charge: float = 0.0
@export_range(0, 5, 0.05) var shake_per_charge: float = 0.0

@export_group("Surge")
## While surging: seconds between shots. 0: the cooldown ÷ Tune.surge_fire_rate.
@export_range(0, 5, 0.005, "suffix:s") var surge_cooldown: float = 0.0
## While surging: its count and arc. 0: the same as usual.
@export_range(0, 64, 1) var surge_count: int = 0
@export_range(0, 3.1416, 0.01, "suffix:rad") var surge_arc: float = 0.0

@export_group("Charge")
@export var throw: Throw = Throw.LOB
@export var charges_as: ChargesAs = ChargesAs.VOLLEY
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
## The ones at either end of a volley are thrown this much softer (fraction of speed).
@export_range(0, 1, 0.01) var volley_flatter: float = 0.0

@export_group("Legendary")
## A named weapon with its effects built in: one copy at most in a loadout, marked in the pickers.
@export var legendary: bool = false
## The pickup line (relic style), shown as the pickers' tooltip.
@export_multiline var caption: String = ""
## Scrap from its kills is multiplied by this (not ink, not its relics' kills).
@export_range(1, 10, 1) var scrap_multiplier: int = 1


## The weapon's colour (muzzle sparks, the orb ring): its first projectile's, or its behaviour's.
func main_color() -> Color:
	if not on_fire.is_empty() and on_fire[0] != null:
		return on_fire[0].color
	return behaviour.color if behaviour != null else Color("#ece4d0")


## Can `w` go into `list`? Ordinary weapons stack; a legendary only once (same file or same def).
static func can_add(list: Array[WeaponDef], w: WeaponDef) -> bool:
	if w == null:
		return false
	if not w.legendary:
		return true
	return not list.any(func(x: WeaponDef) -> bool:
		return x == w or (x != null and x.resource_path != "" and x.resource_path == w.resource_path))


## Add `w` to `list` if it may go in (see can_add). True if it was added.
static func add_to(list: Array[WeaponDef], w: WeaponDef) -> bool:
	if not can_add(list, w):
		return false
	list.append(w)
	return true


## The gold the pickers name a legendary in.
const LEGENDARY_COLOR: Color = Color("#ffc94a")


func _validate_property(property: Dictionary) -> void:
	var special_only: Array[String] = ["family", "charges_max", "full_charge", "throw", "charges_as",
		"volley_flatter", "kick_per_charge", "shake_per_charge",
		"volley_every", "volley_farther", "volley_higher", "Charge", "Volley"]
	if slot != Slot.SPECIAL and property.name in special_only:
		_hide(property)


## Hidden fields still save; hidden group headers aren't properties at all.
func _hide(property: Dictionary) -> void:
	var is_group: bool = property.usage & (PROPERTY_USAGE_GROUP | PROPERTY_USAGE_SUBGROUP) != 0
	property.usage = PROPERTY_USAGE_NONE if is_group else PROPERTY_USAGE_NO_EDITOR
