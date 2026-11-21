@tool
extends Fx
## WS0 spike: Fx running in the editor (inside the Spike tab's SubViewport), replaying one effect.
## A looping effect follows a host circling the centre (spark-spray emits by the host's speed).

var effect: StringName = &"spark-spray":
	set(v):
		effect = v
		_restart()
var center: Vector2 = Vector2(320, 200)
var every: float = 1.4

var _host: Node2D
var _inst: Dictionary = {}
var _wait: float = 0.0
var _a: float = 0.0


func _ready() -> void:
	# Fx isn't @tool, so the editor never runs its static initialisers: DOT stays null.
	if Fx.DOT == null:
		Fx.DOT = Fx._make_dot(64)
	super()


func _process(delta: float) -> void:
	if _host == null:
		_host = Node2D.new()
		add_child(_host)
	_a += delta * 3.0
	_host.position = center + Vector2.from_angle(_a) * 90.0
	_wait -= delta
	if _wait <= 0.0:
		_restart()


func _restart() -> void:
	if _host == null:
		return
	var def: EffectDef = EffectDef.find(effect)
	if def == null:
		_wait = every
		return
	if def.loop:
		if not _inst.is_empty() and _inst.get("def") == def and not _inst.stopped:
			_wait = every
			return
	if not _inst.is_empty():
		_inst.stopped = true
	_inst = play(def, { "at": center, "host": _host if def.loop else null, "dir": Vector2.RIGHT })
	_wait = every


## For the tab: what's on screen right now.
func counts() -> Dictionary:
	return { "live": _live.size(), "over": (_over.parts as Array).size(), "owned": _owned.size(),
		"screen": _screen_fx.size() }
