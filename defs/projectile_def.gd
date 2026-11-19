@tool
class_name ProjectileDef
extends Resource
## One kind of projectile: a bullet, a bomb, a bomblet. Every number at 0 means "off".

@export_group("Look")
## Outline points around (0, 0), facing right. Empty: a circle of `radius`.
@export var look: PackedVector2Array = PackedVector2Array()
@export var color: Color = Color("#ece4d0")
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
## Status ids it puts on what it hits.
@export var inflicts: Array[StringName] = []


@export_group("Blast")
## Blows up when it ends or touches an enemy. 0: no blast.
@export_range(0, 400, 1, "or_greater", "suffix:px") var blast_radius: float = 0.0
@export_range(0, 100, 0.1, "or_greater") var blast_damage: float = 0.0
