@tool
class_name ProjectileDef
extends Resource
## One kind of projectile: a bullet, a bomb, a bomblet. Every number at 0 means "off".

@export_group("Look")
## Outline points around (0, 0), facing right. Empty: a circle of `radius`.
@export var look: PackedVector2Array = PackedVector2Array()
@export var color: Color = Color("#ece4d0")
## An edge this wide round a plain dot (no `look`, `ring` or blast), in `outline_color`, so it shows on
## any background. It's outside `radius`: what hits is the dot. 0: none.
@export_range(0, 20, 0.5, "suffix:px") var outline: float = 0.0
@export var outline_color: Color = Color("#ff2f9e")
## Drawn as a ring of this line width (px) round `radius`, with an ink edge, instead of a dot (it
## still hits as a disc). 0: off. (The boss eye's big shots.)
@export_range(0, 40, 0.5, "suffix:px") var ring: float = 0.0
## Turns this fast as it flies (radians per second), instead of pointing along its path.
@export_range(0, 60, 0.5, "suffix:rad/s") var spin: float = 0.0

@export_group("Flight")
@export_range(0, 3000, 1, "or_greater", "suffix:px/s") var speed: float = 0.0
## Extra random speed, 0 to this much.
@export_range(0, 2000, 1, "suffix:px/s") var speed_random: float = 0.0
## Random aim error each way, in radians.
@export_range(0, 1, 0.005, "suffix:rad") var jitter: float = 0.0
## Thrown upward this fast at launch.
@export_range(0, 1000, 1, "or_greater", "suffix:px/s") var lift: float = 0.0
@export_range(0, 3000, 10, "or_greater", "suffix:px/s²") var gravity: float = 0.0
## Seconds before it ends (and blows, if it has a blast). 0: until it leaves the screen.
@export_range(0, 10, 0.01, "or_greater", "suffix:s") var life: float = 0.0
## Extra random life, 0 to this much.
@export_range(0, 5, 0.01, "suffix:s") var life_random: float = 0.0
## Weaves side to side this much as it flies. In a group fired together, the sides flip across it
## (two shots weave round each other).
@export_range(0, 50, 0.5, "suffix:px") var wave: float = 0.0
## After this long it turns and flies back to the player (a boomerang), able to hit each enemy once
## more. 0: never.
@export_range(0, 5, 0.01, "suffix:s") var returns_after: float = 0.0
## Bounces off terrain this many times; the next contact ends it.
@export_range(0, 8, 1) var bounces: int = 0

@export_group("Trail")
## A fading, tapering tail through where it's been, this many steps long. 0: none.
@export_range(0, 60, 1) var tail_length: int = 0:
	set(v):
		tail_length = v
		notify_property_list_changed()
@export var tail_color: Color = Color.WHITE
## Puffs of smoke left behind every `smoke_every` (the smoke-puff effect, at this size, growth and
## life). 0: none.
@export_range(0, 1, 0.002, "suffix:s") var smoke_every: float = 0.0:
	set(v):
		smoke_every = v
		notify_property_list_changed()
@export_range(0, 50, 0.5) var smoke_size: float = 4.0
@export_range(0, 100, 0.5) var smoke_grow: float = 14.0
@export_range(0, 10, 0.1, "suffix:s") var smoke_life: float = 2.0
@export var smoke_color: Color = Color(0.6, 0.56, 0.59)

@export_group("Hit")
@export_range(0, 100, 0.1, "or_greater") var damage: float = 0.0
@export_range(0, 50, 0.5, "or_greater", "suffix:px") var radius: float = 3.0
@export_range(0, 500, 1, "or_greater") var knock: float = 0.0
## Enemies it passes through before it ends.
@export_range(0, 20, 1, "or_greater") var pierce: int = 0
## Screen shake on each hit.
@export_range(0, 20, 0.5) var shake: float = 0.0
## Everything holds this long when it hits (hitstop).
@export_range(0, 0.3, 0.005, "suffix:s") var hitstop: float = 0.0
## Bounces up off an enemy it hits at this speed (and keeps going). 0: no hop.
@export_range(0, 1000, 10, "suffix:px/s") var hop: float = 0.0
## Status ids it puts on what it hits.
@export var inflicts: Array[StringName] = []


@export_group("Homing")
## Turns toward the nearest enemy this fast. 0: doesn't home.
@export_range(0, 30, 0.1, "suffix:rad/s") var home_rate: float = 0.0:
	set(v):
		home_rate = v
		notify_property_list_changed()
## Flies free this long first…
@export_range(0, 5, 0.01, "suffix:s") var home_after: float = 0.0
## …curling this fast meanwhile (sides alternate across a group), plus up to `curl_random` more.
@export_range(0, 20, 0.1, "suffix:rad/s") var curl: float = 0.0
@export_range(0, 20, 0.1, "suffix:rad/s") var curl_random: float = 0.0

@export_group("Dart")
## Hangs this long, slowing (by `dart_drag`), then flies straight at the nearest enemy at
## `dart_speed` and doesn't turn again. 0: no dart.
@export_range(0, 3, 0.01, "suffix:s") var dart_after: float = 0.0:
	set(v):
		dart_after = v
		notify_property_list_changed()
@export_range(0, 3000, 10, "suffix:px/s") var dart_speed: float = 0.0
@export_range(0, 30, 0.5) var dart_drag: float = 5.0

@export_group("Stick")
## Sticks into an enemy it hits (after doing its `damage`) for this long, grinding it, then pops
## (its blast). 0: doesn't stick.
@export_range(0, 5, 0.05, "suffix:s") var stick_time: float = 0.0:
	set(v):
		stick_time = v
		notify_property_list_changed()
## Damage every 0.1 s while stuck in an enemy.
@export_range(0, 20, 0.1) var stick_grind: float = 0.0
## Sticks into a wall it hits for this long, then pops. 0: ends at walls as usual.
@export_range(0, 5, 0.05, "suffix:s") var stick_wall_time: float = 0.0

@export_group("Drill")
## Bores through terrain at this fraction of its speed (and ends at the room's edge). 0: ends at
## walls as usual.
@export_range(0, 1, 0.01) var dig: float = 0.0
## Grinds through each enemy it touches for this long (instead of its `damage`), slowed to
## `bore_slow` of its speed, then carries on out the other side. 0: doesn't bore.
@export_range(0, 5, 0.01, "suffix:s") var bore_time: float = 0.0:
	set(v):
		bore_time = v
		notify_property_list_changed()
@export_range(0, 1, 0.01) var bore_slow: float = 0.12
## Damage every 0.1 s while boring.
@export_range(0, 20, 0.1) var bore_grind: float = 0.0

@export_group("Split")
## Splits into `split_count` of these when it blows. 0 count: as many as the shot's charges.
@export var split_into: ProjectileDef:
	set(v):
		split_into = v
		notify_property_list_changed()
@export_range(0, 30, 1) var split_count: int = 0
@export_range(0, 2000, 10, "suffix:px/s") var split_speed: float = 0.0
## Width of the fan they fly out in, upward (6.28: a full ring).
@export_range(0, 6.2832, 0.01, "suffix:rad") var split_arc: float = 0.0
## Random turn of each piece.
@export_range(0, 3.1416, 0.01, "suffix:rad") var split_jitter: float = 0.0
## A run of explosions crawling along the ground from where it blew (the Quake).
@export var ground_run: GroundRunDef:
	set(v):
		ground_run = v
		notify_property_list_changed()
## Something extra when it blows: chain lightning, laser beams, a black hole, an ink blob, or a mine
## (the bomb types).
@export var on_blow: OnBlowDef:
	set(v):
		on_blow = v
		notify_property_list_changed()

@export_group("Blast")
## Blows up when it ends or touches an enemy. 0: no blast.
@export_range(0, 400, 1, "or_greater", "suffix:px") var blast_radius: float = 0.0:
	set(v):
		blast_radius = v
		notify_property_list_changed()
@export_range(0, 100, 0.1, "or_greater") var blast_damage: float = 0.0
## A blast near terrain also throws dust: the halftone puff and, when big, the boiling (metaball)
## cloud. Off for every weapon (too heavy: they lag); on only to try it.
@export var blast_dust: bool = false
## Chance its blast knocks debris off the terrain near it (1: always, 0: never). Bombs: 0.
@export_range(0, 1, 0.01) var blast_debris: float = 1.0


func _validate_property(property: Dictionary) -> void:
	var show: bool = true
	match property.name:
		&"tail_color":
			show = tail_length > 0
		&"smoke_size", &"smoke_grow", &"smoke_life", &"smoke_color":
			show = smoke_every > 0.0
		&"home_after", &"curl", &"curl_random":
			show = home_rate > 0.0
		&"dart_speed", &"dart_drag":
			show = dart_after > 0.0
		&"stick_grind":
			show = stick_time > 0.0
		&"bore_slow", &"bore_grind":
			show = bore_time > 0.0
		&"split_count", &"split_speed", &"split_arc", &"split_jitter":
			show = split_into != null
		&"blast_damage":
			show = blast_radius > 0.0
		&"blast_dust", &"blast_debris":
			show = blast_radius > 0.0 or ground_run != null or on_blow != null
	if not show:
		property.usage &= ~PROPERTY_USAGE_EDITOR
