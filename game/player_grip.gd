class_name PlayerGrip
extends Node2D
## Something has hold of the player (the Gulper's tongue): they can't move till they mash out of it. Any button or
## direction counts, each press once. Whoever grabs them moves them, and hears when they're loose: held() is
## false. It shows MASH over their head, with a bar.

## Caught again only this long after getting loose.
const LOOSE: float = 1.5
const BUTTONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"boost", &"flip",
	&"primary", &"special", &"beast", &"surge", &"use", &"face_left", &"face_right"]
const HOT: Color = Color("#ffd977")

var _by: Enemy
var _needs: int = 0
var _done: int = 0
var _left: float = 0.0
var _loose: float = 0.0
var _pulse: float = 0.0
var _t: float = 0.0


func _init() -> void:
	z_index = 2


## Takes hold: `presses` to get out, or `most` seconds. False: they've only just got loose, or are held already.
func grab(by: Enemy, presses: int, most: float) -> bool:
	if held() or _loose > 0.0:
		return false
	_by = by
	_needs = maxi(1, presses)
	_done = 0
	_left = most
	queue_redraw()
	return true


func held() -> bool:
	return _by != null


func held_by(e: Enemy) -> bool:
	return _by == e and e != null


func let_go() -> void:
	if held():
		_by = null
		_loose = LOOSE
	queue_redraw()


## One press.
func struggle() -> void:
	if not held():
		return
	_done += 1
	_pulse = 1.0
	if _done >= _needs:
		if Combat.current != null:
			Combat.current.fx.sparks(global_position, HOT, 12, 1.2)
		let_go()


## One step (the player calls it).
func step(delta: float) -> void:
	_loose = maxf(0.0, _loose - delta)
	if _by == null:  # (a freed holder counts as null too: take the MASH down)
		if _needs > 0:
			_needs = 0
			queue_redraw()
		return
	_t += delta
	_pulse = maxf(0.0, _pulse - delta * 7.0)
	_left -= delta
	if not is_instance_valid(_by) or not _by.alive() or _left <= 0.0:
		_by = null
		_loose = LOOSE
	else:
		for b: StringName in BUTTONS:
			if Input.is_action_just_pressed(b):
				struggle()
	queue_redraw()


func _draw() -> void:
	if not held():
		return
	var font: Font = ThemeDB.fallback_font
	var size: int = 26 + int(5.0 * _pulse) + (2 if int(_t * 8.0) % 2 == 0 else 0)
	var at: Vector2 = Vector2(-80.0, -66.0)
	draw_string_outline(font, at, "MASH!", HORIZONTAL_ALIGNMENT_CENTER, 160.0, size, 8, FoeKit.INK)
	draw_string(font, at, "MASH!", HORIZONTAL_ALIGNMENT_CENTER, 160.0, size, HOT.lerp(Color.WHITE, _pulse))
	draw_rect(Rect2(-38.0, -58.0, 76.0, 12.0), FoeKit.INK)
	draw_rect(Rect2(-35.0, -55.0, 70.0 * float(_done) / _needs, 6.0), HOT)
