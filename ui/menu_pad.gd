extends Node
## Autoload `MenuPad`: the gamepad in menus (pause, death screen, F8 list, option popups).
## Godot's built-in ui_accept / ui_up / ui_down have no pad A and no left stick, so a pad could
## move nowhere and press nothing. This turns, while a control has focus:
## - `confirm` from a pad (A) into ui_accept, so it presses whatever is focused (buttons, checkboxes,
##   option menus, list items);
## - `back` from a pad (B) into ui_cancel (closes popups), and closes the pause screen;
## - the left stick into ui_up / ui_down / ui_left / ui_right (one step per push).
## Keyboard events are left alone (Enter, Space and the arrows already work).

const STICK: float = 0.5
const RELEASE: float = 0.3

## Per axis: -1, 0 or 1, the way it's held (one step per push past STICK).
var _held: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		_button(event as InputEventJoypadButton)
	elif event is InputEventJoypadMotion:
		_stick(event as InputEventJoypadMotion)


func _button(e: InputEventJoypadButton) -> void:
	if e.is_action("back") and e.pressed and Pause.is_open() and not _popup_open():
		Pause.close()
		get_viewport().set_input_as_handled()
		return
	if _focus() == null:
		return
	if e.is_action("confirm"):
		_send(&"ui_accept", e.pressed)
		get_viewport().set_input_as_handled()
	elif e.is_action("back"):
		_send(&"ui_cancel", e.pressed)
		get_viewport().set_input_as_handled()


func _stick(e: InputEventJoypadMotion) -> void:
	if e.axis != JOY_AXIS_LEFT_X and e.axis != JOY_AXIS_LEFT_Y:
		return
	var was: int = _held.get(e.axis, 0)
	var now: int = was
	if absf(e.axis_value) >= STICK:
		now = signi(roundi(signf(e.axis_value)))
	elif absf(e.axis_value) < RELEASE:
		now = 0
	if now == was:
		return
	_held[e.axis] = now
	if now == 0 or _focus() == null:
		return
	var action: StringName
	if e.axis == JOY_AXIS_LEFT_Y:
		action = &"ui_down" if now > 0 else &"ui_up"
	else:
		action = &"ui_right" if now > 0 else &"ui_left"
	_send(action, true)
	_send(action, false)
	get_viewport().set_input_as_handled()


func _focus() -> Control:
	var c: Control = get_viewport().gui_get_focus_owner()
	return c if c != null and c.is_visible_in_tree() else null


## An option menu's list is open (B should close that, not the pause screen).
func _popup_open() -> bool:
	for n: Node in Pause.find_children("*", "OptionButton", true, false):
		if (n as OptionButton).get_popup().visible:
			return true
	return false


func _send(action: StringName, pressed: bool) -> void:
	var a: InputEventAction = InputEventAction.new()
	a.action = action
	a.pressed = pressed
	Input.parse_input_event(a)
