@tool
class_name RelicDef
extends Resource
## A relic: passive, stacks with copies (port of content/relics/*.json, effects/relics.js). Either a
## stat relic (each copy adds to the player's numbers) or one that does something when its trigger
## goes off. Only the chosen trigger's and action's settings show. Files: content/relics/<id>.tres.

enum Trigger { NONE, ON_HIT, ON_KILL, ON_SHOOT, ON_FULL_CHARGE, ON_BOOST, ON_HEAVY, ON_SURGE,
	TIMER, READY, ENEMY_NEAR, ALWAYS, ON_SURGE_END }
enum Action { NONE, STATUS, SHOOT, CHAIN, WAVE, MINE, ORBIT, RICOCHET, TENTACLE }
enum Pattern { RING, RING_AT_TARGET, FORWARD_FAN, FORWARD_AT_TARGET, LOB_AT_TARGET }
enum StackMode { LINEAR, DIMINISHING }

const DIR: String = "res://content/relics"
static var _cache: Dictionary = {}

@export var name: String = ""
## The dry one-liner.
@export var caption: String = ""
@export var color: Color = Color.WHITE
@export var trigger: Trigger = Trigger.NONE:
	set(v):
		trigger = v
		notify_property_list_changed()
@export var action: Action = Action.NONE:
	set(v):
		action = v
		notify_property_list_changed()

@export_group("When")
## On a hit: the chance (× the hit's proc), and at most this often.
@export_range(0, 1, 0.01) var chance: float = 0.0
@export_range(0, 10, 0.05, "suffix:s") var cooldown: float = 0.0
## Timer: every this long, the first after `first`.
@export_range(0, 30, 0.05, "suffix:s") var every: float = 0.0
@export_range(0, 30, 0.05, "suffix:s") var first: float = 0.0
## Timer: only when an enemy is within this (0: always); if none, look again after `retry`.
## Ready: if it did nothing, try again after `retry`.
@export_range(0, 2000, 10, "suffix:px") var needs_within: float = 0.0
@export_range(0, 5, 0.05, "suffix:s") var retry: float = 0.0
## Enemy near: when an enemy comes this close.
@export_range(0, 1000, 5, "suffix:px") var within: float = 0.0

@export_group("Stat")
## Each copy adds this share (0.1 = 10% more).
@export_range(0, 2, 0.01) var fire_rate: float = 0.0
@export_range(0, 2, 0.01) var damage: float = 0.0
@export_range(0, 2, 0.01) var bullet_speed: float = 0.0
@export_range(0, 2, 0.01) var charge_speed: float = 0.0
@export_range(0, 2, 0.01) var move_speed: float = 0.0
## Surge lasts this share longer / the meter fills this share faster.
@export_range(0, 2, 0.01) var surge_time: float = 0.0
@export_range(0, 2, 0.01) var surge_fill: float = 0.0

@export_group("Stack")
## What each copy after the first adds: to the chance, to how many it fires, to its damage (share).
@export_range(0, 1, 0.01) var stack_chance: float = 0.0
@export_range(0, 10, 1) var stack_count: int = 0
@export_range(0, 3, 0.05) var stack_damage: float = 0.0
## Diminishing: each extra copy is worth a quarter less than the last.
@export var stack_mode: StackMode = StackMode.LINEAR

@export_group("Status")
@export var status: StringName = &""
## Also a spatter of ink off what it hit.
@export var ink_splat: bool = false

@export_group("Shoot")
@export var shot: ProjectileDef
@export_range(1, 30, 1) var shot_count: int = 1
@export var shot_pattern: Pattern = Pattern.RING
@export_range(0, 2000, 5, "suffix:px/s") var shot_speed: float = 0.0
@export_range(0, 3.1416, 0.01, "suffix:rad") var shot_jitter: float = 0.0
## Forward: thrown upward this fast too. Lob at target: never quicker than this.
@export_range(0, 1000, 5, "suffix:px/s") var shot_rise: float = 0.0
@export_range(0, 2, 0.01, "suffix:s") var shot_min_time: float = 0.0
## Forward fan: spread this far up and down, angled out by `fan_vy`.
@export_range(0, 200, 1, "suffix:px") var fan_y: float = 0.0
@export_range(0, 2000, 10, "suffix:px/s") var fan_vy: float = 0.0
@export var shot_from: Vector2 = Vector2.ZERO

@export_group("Chain")
@export_range(0, 1000, 10, "suffix:px") var chain_reach: float = 0.0
@export_range(0, 20, 1) var chain_hops: int = 0
@export_range(0, 50, 0.1) var chain_damage: float = 0.0

@export_group("Wave")
## A ring that grows out to `wave_reach` over `wave_time`, hitting each enemy once; lingers a moment.
@export_range(0, 1000, 5, "suffix:px") var wave_reach: float = 0.0
@export_range(0, 2, 0.01, "suffix:s") var wave_time: float = 0.0
@export_range(0, 2, 0.01, "suffix:s") var wave_linger: float = 0.0
@export_range(0, 50, 0.1) var wave_damage: float = 0.0
@export_range(0, 2000, 10) var wave_knock: float = 0.0
@export var wave_wipes_shots: bool = false
## Screen shake when it goes off.
@export_range(0, 20, 0.5) var wave_shake: float = 0.0

@export_group("Mine")
## Dropped behind the player (x is backward).
@export var mine_at: Vector2 = Vector2(-14, 6)
@export_range(0, 5, 0.05, "suffix:s") var mine_arm: float = 0.0
@export_range(0, 300, 1, "suffix:px") var mine_reach: float = 0.0
@export_range(0, 300, 1, "suffix:px") var mine_blast: float = 0.0
@export_range(0, 50, 0.1) var mine_damage: float = 0.0
@export_range(0, 60, 0.5, "suffix:s") var mine_life: float = 0.0
## At most this many of its mines out.
@export_range(1, 20, 1) var mine_most: int = 4

@export_group("Orbit")
@export_range(1, 12, 1) var orbit_count: int = 3
@export_range(0, 300, 1, "suffix:px") var orbit_reach: float = 48.0
@export_range(0, 20, 0.1, "suffix:rad/s") var orbit_spin: float = 4.0
@export_range(0, 20, 0.1) var orbit_damage: float = 0.0

@export_group("Ricochet")
## The player's shots bounce off walls at full speed this many times.
@export_range(0, 10, 1) var ricochet: int = 0

@export_group("Tentacle")
## Lashes on its own at the nearest enemy in reach, every `lash_every`.
@export var lash: TentaclesBehaviour
@export_range(0, 10, 0.05, "suffix:s") var lash_every: float = 0.9


## The relic with this id (its file name), or null.
static func find(id: StringName) -> RelicDef:
	if not _cache.has(id):
		var path: String = DIR.path_join("%s.tres" % id)
		_cache[id] = load(path) if ResourceLoader.exists(path) else null
	return _cache[id]


## What n copies add up to: n, or (diminishing) each extra worth a quarter less than the last.
static func copies(n: float, mode: StackMode) -> float:
	return (1.0 - pow(0.75, n)) / 0.25 if mode == StackMode.DIMINISHING else n


## What the copies after the first add to `base` (stack_chance, stack_count, stack_damage).
func extra(base: float, n: int) -> float:
	return base * copies(maxi(0, n - 1), stack_mode)


## With n copies its damage is × this (1 + stack_damage per extra copy).
func damage_multiplier(n: int) -> float:
	return 1.0 + extra(stack_damage, n)


## With n copies it fires this many more (stack_count per extra copy).
func count_bonus(n: int) -> int:
	return roundi(extra(stack_count, n))


## What these relics (id → copies) add to a stat key, each copy adding its share; diminishing
## relics less with each copy.
static func sum_stat(relics: Dictionary, key: StringName) -> float:
	var out: float = 0.0
	for id: StringName in relics:
		var r: RelicDef = find(id)
		if r != null and relics[id] > 0:
			out += float(r.get(key)) * copies(relics[id], r.stack_mode)
	return out


func _validate_property(property: Dictionary) -> void:
	var shown: Dictionary = {
		"When": trigger != Trigger.NONE,
		"chance": trigger in [Trigger.ON_HIT], "cooldown": trigger in [Trigger.ON_HIT, Trigger.READY, Trigger.ENEMY_NEAR],
		"every": trigger == Trigger.TIMER, "first": trigger == Trigger.TIMER,
		"needs_within": trigger == Trigger.TIMER, "retry": trigger in [Trigger.TIMER, Trigger.READY],
		"within": trigger == Trigger.ENEMY_NEAR,
		"Stat": trigger == Trigger.NONE, "fire_rate": trigger == Trigger.NONE, "damage": trigger == Trigger.NONE,
		"bullet_speed": trigger == Trigger.NONE, "charge_speed": trigger == Trigger.NONE,
		"move_speed": trigger == Trigger.NONE, "surge_time": trigger == Trigger.NONE,
		"surge_fill": trigger == Trigger.NONE,
		"Status": action == Action.STATUS, "status": action == Action.STATUS, "ink_splat": action == Action.STATUS,
		"Chain": action == Action.CHAIN, "Wave": action == Action.WAVE, "Mine": action == Action.MINE,
		"Orbit": action == Action.ORBIT, "Ricochet": action == Action.RICOCHET, "Tentacle": action == Action.TENTACLE,
		"Shoot": action == Action.SHOOT,
	}
	for prefix: String in ["shot", "fan_", "chain_", "wave_", "mine_", "orbit_", "lash"]:
		if property.name.begins_with(prefix):
			var group: String = {"shot": "Shoot", "fan_": "Shoot", "chain_": "Chain", "wave_": "Wave",
				"mine_": "Mine", "orbit_": "Orbit", "lash": "Tentacle"}[prefix]
			shown[property.name] = shown[group]
	if property.name == "ricochet":
		shown["ricochet"] = shown["Ricochet"]
	if shown.has(property.name) and not shown[property.name]:
		var is_group: bool = property.usage & (PROPERTY_USAGE_GROUP | PROPERTY_USAGE_SUBGROUP) != 0
		property.usage = PROPERTY_USAGE_NONE if is_group else PROPERTY_USAGE_NO_EDITOR
