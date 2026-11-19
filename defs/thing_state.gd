class_name ThingState
extends Resource
## One named state of a thing (closed / open / broken; things.js states.list): entering it can
## set a pose and play an effect. A hazard in a state with `hurts` off is safe.

@export var name: StringName
## The rig pose to take (empty: leave it).
@export var pose: StringName
## Played where the thing is, in its colour, on entering (not when the room loads).
@export var effect: EffectDef
@export var hurts: bool = true
