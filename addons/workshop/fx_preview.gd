@tool
extends Fx
## Fx running in the editor (the effect workspace's preview, inside its SubViewport): replays one
## effect with the caller's settings, every `period` seconds (a looping effect just keeps going).
## Its feel layers reach no fight here (fx.gd skips Combat in the editor); the zoom kick (`punch`)
## and the flash still show.

var def: EffectDef
var args: Dictionary = {}  ## power, count, dir, color, radius (as Fx.play takes them)
var center: Vector2 = Vector2.ZERO
var moving: bool = false
var host_speed: float = 400.0
var period: float = 1.5
var running: bool = true

var _host: Node2D
var _inst: Dictionary = {}
var _since: float = 0.0
var _a: float = 0.0


func _ready() -> void:
	# Fx isn't @tool, so the editor never runs its static initialisers: DOT stays null.
	if Fx.DOT == null:
		Fx.DOT = Fx._make_dot(64)
	super()
	_host = Node2D.new()
	add_child(_host)


## Seconds since the effect last started (the timeline's playhead).
func elapsed() -> float:
	return _since


func restart() -> void:
	if not _inst.is_empty():
		_inst.stopped = true
	_inst = {}
	_since = 0.0
	if def == null or _host == null:
		return
	var a: Dictionary = args.duplicate()
	a["at"] = center
	if moving or def.loop:
		a["host"] = _host
	_inst = play(def, a)


func _process(delta: float) -> void:
	if not running or _host == null:
		return
	var radius: float = 110.0
	if moving:
		_a += delta * host_speed / radius
		_host.position = center + Vector2.from_angle(_a) * radius
	else:
		_host.position = center
	_since += delta
	if _inst.is_empty() or (not def.loop and _since >= period):
		restart()
