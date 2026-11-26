extends Node2D
## Playground only: drifts round where it started (a loose figure eight), still for 3 s in every 8,
## so an effect worn by it shows both at rest and moving.

@export var reach: Vector2 = Vector2(160, 60)
@export var speed: float = 0.9

var _home: Vector2
var _clock: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	_home = position


func _process(delta: float) -> void:
	_clock += delta
	if fmod(_clock, 8.0) < 5.0:
		_t += delta * speed
	position = _home + Vector2(sin(_t) * reach.x, sin(_t * 2.0) * reach.y)
