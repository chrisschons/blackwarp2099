@tool
class_name OnBlowDef
extends Resource
## Something extra a shot does when it blows (the bomb types; port of bomb-types/*.json onBlow and
## trigger, and weapons/bomb.js chainFrom / laserLine). Only the chosen kind's settings show.

enum Kind { NONE, CHAIN, BEAMS, HOLE, INK, MINE }

@export var kind: Kind = Kind.NONE:
	set(v):
		kind = v
		notify_property_list_changed()

@export_group("Chain")
## Lightning to the nearest enemy within reach, then hopping on (230 reach, ×0.8 damage per hop),
## leaving each one shocked.
@export_range(0, 1000, 10, "suffix:px") var chain_reach: float = 320.0
@export_range(0, 20, 1) var chain_hops: int = 4
@export_range(0, 50, 0.1) var chain_damage: float = 4.0

@export_group("Beams")
## Laser lines at the nearest `beam_count` enemies within `beam_within` (left and right if none),
## each reaching `beam_reach` or the first wall.
@export_range(1, 20, 1) var beam_count: int = 3
@export_range(0, 2000, 10, "suffix:px") var beam_within: float = 600.0
@export_range(0, 3000, 10, "suffix:px") var beam_reach: float = 700.0
@export_range(0, 50, 0.1) var beam_damage: float = 5.0

@export_group("Zone")
## Hole: pulls things in within `reach`, grinds what's at its heart (`dps`), then pops.
## Ink: inks (slows) anything within `reach`, hurting it by `dps` if set (a puddle). Mine: arms after `arm`, then blows (the shot's own
## blast) when an enemy comes within `reach`; gone after `life`.
@export_range(0, 1000, 5, "suffix:px") var reach: float = 120.0
@export_range(0, 60, 0.1, "suffix:s") var life: float = 4.0
@export_range(0, 50, 0.1) var dps: float = 0.0
@export_range(0, 400, 1, "suffix:px") var pop_radius: float = 0.0
@export_range(0, 50, 0.1) var pop_damage: float = 0.0
@export_range(0, 5, 0.05, "suffix:s") var arm: float = 0.3


func _validate_property(property: Dictionary) -> void:
	var groups: Dictionary = {
		"Chain": [Kind.CHAIN], "chain_reach": [Kind.CHAIN], "chain_hops": [Kind.CHAIN], "chain_damage": [Kind.CHAIN],
		"Beams": [Kind.BEAMS], "beam_count": [Kind.BEAMS], "beam_within": [Kind.BEAMS], "beam_reach": [Kind.BEAMS],
		"beam_damage": [Kind.BEAMS],
		"Zone": [Kind.HOLE, Kind.INK, Kind.MINE], "reach": [Kind.HOLE, Kind.INK, Kind.MINE],
		"life": [Kind.HOLE, Kind.INK, Kind.MINE], "dps": [Kind.HOLE, Kind.INK], "pop_radius": [Kind.HOLE],
		"pop_damage": [Kind.HOLE], "arm": [Kind.MINE],
	}
	if groups.has(property.name) and not (kind in groups[property.name]):
		var is_group: bool = property.usage & (PROPERTY_USAGE_GROUP | PROPERTY_USAGE_SUBGROUP) != 0
		property.usage = PROPERTY_USAGE_NONE if is_group else PROPERTY_USAGE_NO_EDITOR
