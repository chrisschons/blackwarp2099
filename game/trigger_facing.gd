class_name TriggerFacing
extends RefCounted
## A controller scheme (P menu, "Triggers set facing"): the left trigger faces left, the right one
## faces right. A tap turns; holding also boosts: at once if you're moving or already face that way, else
## a moment after turning (Tune.trigger_boost_hold). A tap that turned you while moving cuts its burst short
## (`tapped`), so it stays mostly a turn. The default. Off: left boosts, right flips. Keys and mouse are the same
## either way. The choice is kept in `user://settings.cfg`, beside the volumes.

## The actions whose trigger is taken off them while this is on.
const REPLACES: Array[StringName] = [&"boost", &"flip"]

static var on: bool = false  ## (load_settings turns it on, with the input map)
static var settings_path: String = "user://settings.cfg"
static var _taken: Dictionary[StringName, InputEvent] = {}  ## action → the trigger taken off it

var boosting: bool = false
var _left: bool = false
var _right: bool = false
var _side: int = 0  ## the trigger that counts: the last one pressed that's still held (-1, 1; 0 none)
var _wait: float = 0.0  ## seconds left before it boosts
var tapped: bool = false  ## this step let go of a trigger that turned you, within the tap time
var _tap_left: float = 0.0  ## seconds left in which letting go counts as a tap


## One step with the triggers held or not. `hold`: how long a turn waits before it boosts
## (0 while moving); `tap`: letting go of a turn sooner than this is a tap. Returns the way to face (-1 or 1) when that changes, else 0.
func step(left: bool, right: bool, face: int, delta: float, hold: float, tap: float = 0.0) -> int:
	var was: int = _side
	if left and not _left:
		_side = -1
	elif right and not _right:
		_side = 1
	elif not (left if _side < 0 else right):  # let go: the other one, if it's held
		_side = -1 if left else (1 if right else 0)
	_left = left
	_right = right
	_tap_left = maxf(0.0, _tap_left - delta)
	tapped = false
	if _side == 0:
		tapped = boosting and _tap_left > 0.0
		_tap_left = 0.0
		boosting = false
		return 0
	_wait = minf(maxf(0.0, _wait - delta), hold)  # (starting to move ends the wait)
	if _side != was and not boosting:  # (changing sides mid-boost keeps the boost)
		_wait = 0.0 if _side == face else hold
		_tap_left = 0.0 if _side == face else tap
	boosting = boosting or _wait == 0.0
	return _side if _side != was else 0


## Switches the scheme now, without saving it.
static func apply(value: bool) -> void:
	on = value
	for action: StringName in REPLACES:
		if on and not _taken.has(action):
			for e: InputEvent in InputMap.action_get_events(action):
				if e is InputEventJoypadMotion:
					_taken[action] = e
					InputMap.action_erase_event(action, e)
					Input.action_release(action)  # (held right now: it would never be let go)
					break
		elif not on and _taken.has(action):
			InputMap.action_add_event(action, _taken[action])
			_taken.erase(action)


## Switches it and keeps the choice.
static func choose(value: bool) -> void:
	apply(value)
	var c: ConfigFile = ConfigFile.new()
	c.load(settings_path)  # keep anything else in there
	c.set_value("controls", "trigger_facing", on)
	c.save(settings_path)


static func load_settings() -> void:
	var c: ConfigFile = ConfigFile.new()
	c.load(settings_path)
	apply(bool(c.get_value("controls", "trigger_facing", true)))
