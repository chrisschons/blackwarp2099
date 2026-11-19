@tool
class_name RigChain
extends Line2D
## A hanging chain on a rig: points joined by links of fixed length, pinned where it's attached,
## pulled by gravity and wind, resting on the ground if asked (port of rig.js hangingChain).

@export var chain_id: StringName = &""
@export var from_part: StringName = &""
@export var from_at: Vector2 = Vector2.ZERO
## Strung across to here too (empty: hangs free).
@export var to_part: StringName = &""
@export var to_at: Vector2 = Vector2.ZERO
@export_range(1, 64, 1) var segments: int = 10
@export var length: float = 100.0
@export_range(0, 1, 0.05) var stiffness: float = 0.8
@export_range(0, 1, 0.01) var damping: float = 0.02
@export var gravity: float = 1.0
@export var wind: float = 0.0
@export var collide_ground: bool = false

var pts: PackedVector2Array = []
var prev: PackedVector2Array = []
