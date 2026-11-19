class_name ThingTrigger
extends Resource
## What moves a thing between states or sets an effect off (things.js triggers). On each event the
## first trigger that fits fires (one per event).

enum On { USE, HIT, NEAR, FAR, TIMER }

## Used (E), hit by your shots, you coming within `within`, you going beyond it, or every `every` s.
@export var on: On = On.USE
## Only from this state (empty: any).
@export var from: StringName
## Go to this state (empty: stay).
@export var to: StringName
@export var effect: EffectDef
## Fires once, ever (per visit to the room).
@export var once: bool = false
## NEAR / FAR: how close counts as near.
@export var within: float = 120.0
## TIMER: seconds between.
@export var every: float = 1.0
