@tool
class_name PlayerLight
extends LampLight
## The player's own light (plans/underground.md UG2): a LampLight that follows the player, as bright
## as the look's glow (none by day, full at night and in deep depth looks), so it's strongest in the
## dark. Put one anywhere in an area (Pieces); in the editor it stays where it's placed. No halo and
## no terrain shadows by default (they'd be rebuilt every time it moves).

## Where it sits from the player's middle (px).
@export var lift: Vector2 = Vector2(0, -6)
## How fast it catches up with the player (seconds to get most of the way; 0: stuck to it).
@export_range(0, 1, 0.01, "suffix:s") var lag: float = 0.08


func _init() -> void:
	radius = 280.0
	strength = 0.75
	bands = 3
	edge = 0.5
	dot_size = 5.0
	rim_width = 3.0
	line_dist = 4.0
	halo = false
	shadows = false
	color = Color(1.0, 0.9, 0.75)


func _ready() -> void:
	super._ready()
	set_process(not Engine.is_editor_hint())
	_snap()


func _process(delta: float) -> void:
	var p: Node2D = _player()
	if p == null:
		return
	var want: Vector2 = p.global_position + lift
	global_position = followed(global_position, want, delta, lag)


## Moves straight onto the player (on arrival).
func _snap() -> void:
	var p: Node2D = _player()
	if p != null:
		global_position = p.global_position + lift


func _player() -> Node2D:
	if Engine.is_editor_hint() or Combat.current == null:
		return null
	var p: Node2D = Combat.current.player
	return p if p != null and is_instance_valid(p) else null


## `now` eased toward `want` over `delta` s with time constant `tau` (0: at once).
static func followed(now: Vector2, want: Vector2, delta: float, tau: float) -> Vector2:
	if tau <= 0.0:
		return want
	return now.lerp(want, 1.0 - exp(-delta / tau))
