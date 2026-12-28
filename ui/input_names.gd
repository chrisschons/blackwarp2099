class_name InputNames
extends RefCounted
## What to press, in words, read from the input map: "J or left mouse" for `primary`, or "X" while a
## pad is in use. For prompts and the tutorial's text.

const MOUSE: Dictionary = { MOUSE_BUTTON_LEFT: "left mouse", MOUSE_BUTTON_RIGHT: "right mouse", MOUSE_BUTTON_MIDDLE: "middle mouse" }
const PAD: Dictionary = { JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB" }
const PAD_AXIS: Dictionary = { JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT" }
const MOVES: Array[StringName] = [&"move_up", &"move_left", &"move_down", &"move_right"]
## The actions `all` names, besides moving ("move").
const ACTIONS: Array[StringName] = [&"boost", &"flip", &"primary", &"special", &"heavy", &"surge", &"use", &"pause"]

## The last thing touched was a pad (Areas passes every input event to `note`).
static var pad: bool = false


static func note(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false


## Its first key alone ("O"), or its pad button.
static func short(action: StringName, on_pad: bool = pad) -> String:
	var names: PackedStringArray = _names(action, on_pad)
	return names[0] if not names.is_empty() else "?"


## Its first key and its mouse button ("J or left mouse"), or its pad button.
static func full(action: StringName, on_pad: bool = pad) -> String:
	var names: PackedStringArray = _names(action, on_pad)
	return " or ".join(names) if not names.is_empty() else "?"


## Every action's name, for String.format: "{primary}", "{move}"…
static func all(on_pad: bool = pad) -> Dictionary:
	var out: Dictionary = { "move": "the left stick" if on_pad else
		" ".join(MOVES.map(func(a: StringName) -> String: return short(a, false))) + " or the arrows" }
	for a: StringName in ACTIONS:
		out[String(a)] = full(a, on_pad)
	return out


static func _names(action: StringName, on_pad: bool) -> PackedStringArray:
	var key: String = ""
	var mouse: String = ""
	for e: InputEvent in InputMap.action_get_events(action):
		if on_pad and e is InputEventJoypadButton and PAD.has((e as InputEventJoypadButton).button_index):
			return [PAD[(e as InputEventJoypadButton).button_index]]
		if on_pad and e is InputEventJoypadMotion and PAD_AXIS.has((e as InputEventJoypadMotion).axis):
			return [PAD_AXIS[(e as InputEventJoypadMotion).axis]]
		if not on_pad and key == "" and e is InputEventKey:
			key = _key(e)
		elif not on_pad and mouse == "" and e is InputEventMouseButton:
			mouse = MOUSE.get((e as InputEventMouseButton).button_index, "")
	var out: PackedStringArray = []
	for s: String in [key, mouse]:
		if s != "":
			out.append(s)
	return out


## The letter printed on that key on this keyboard (the map holds where the key is).
static func _key(e: InputEventKey) -> String:
	if e.physical_keycode == KEY_NONE:
		return OS.get_keycode_string(e.keycode)
	var here: Key = KEY_NONE
	if DisplayServer.get_name() != "headless" and not OS.has_feature("web"):  # (they can't tell)
		here = DisplayServer.keyboard_get_keycode_from_physical(e.physical_keycode)
	return OS.get_keycode_string(here if here != KEY_NONE else e.physical_keycode)
