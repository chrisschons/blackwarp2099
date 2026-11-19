@tool
class_name RigSocket
extends Marker2D
## A named point on a rig (a muzzle, a saddle): on a part, or along a chain. The Rig places it.

@export var socket_id: StringName = &""
@export var part_id: StringName = &""
@export var at: Vector2 = Vector2.ZERO
@export var rot: float = 0.0
## Along a chain instead (0 its start, 1 its end).
@export var chain_id: StringName = &""
@export_range(0, 1, 0.01) var along: float = 1.0
## An effect that lives on it (it loops while the rig is in play).
@export var effect: EffectDef
