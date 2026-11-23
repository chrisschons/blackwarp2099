class_name ThingDef
extends Resource
## Something in a room that isn't an enemy (theblackwarp content/entities with template ambient,
## scenery, hazard or npc): a rig, plus what it can do. Placed as a Thing. Imported once
## from the JS build into content/things/ (the importer is archived in _archive/).
##   prompt     it can be used from close by; the "E" bubble says `prompt`
##   dialogue   using it starts a conversation (`lines`)
##   states     named states; triggers move it between them
##   damage     it hurts the player inside a radius (round itself, or round one of its sockets)

const DIR: String = "res://content/things"

@export var name: String = ""
@export var color: Color = Color("#ffd447")
## ambient (nothing touches it), scenery, hazard or npc.
@export var template: StringName = &"ambient"
@export var rig: PackedScene

@export_group("Prompt")
## The prompt's word (empty: can't be used).
@export var prompt: String = ""
@export var prompt_range: float = 70.0

@export_group("Dialogue")
@export var lines: PackedStringArray = []
## The talk box portrait: human or big.
@export var build: StringName = &"human"

@export_group("States")
@export var start: StringName
@export var states: Array[ThingState] = []
@export var triggers: Array[ThingTrigger] = []
## Your shots hit it (it has a "hit" trigger) inside this radius.
@export var hit_radius: float = 28.0

@export_group("Damage")
## Hurts the player inside this radius (0: never).
@export var damage_radius: float = 0.0
@export var damage: int = 1
## Round this rig socket (empty: round the thing itself).
@export var damage_socket: StringName

static var _cache: Dictionary = {}


static func find(id: StringName) -> ThingDef:
	if not _cache.has(id):
		var path: String = DIR.path_join("%s.tres" % id)
		_cache[id] = load(path) if ResourceLoader.exists(path) else null
	return _cache[id]


func state(state_name: StringName) -> ThingState:
	for s: ThingState in states:
		if s.name == state_name:
			return s
	return null


func reacts_to(on: ThingTrigger.On) -> bool:
	return triggers.any(func(t: ThingTrigger) -> bool: return t.on == on)
