class_name EyePiece
extends Node2D
## A retina torn out of a boss eye (plans/eyeballs.md EY5): flies off spinning, falls and fades.
## Drawn with a copy of its iris material, unclipped, its own middle at the iris's.

const GRAVITY: float = 900.0
const LIFE: float = 0.9

var _mat: ShaderMaterial
var _r: float = 10.0
var _vel: Vector2 = Vector2.ZERO
var _spin: float = 0.0
var _t: float = 0.0


## m: a copy of the iris's material; r: its radius (px); vel (px/s) and spin (radians/s).
func setup(m: ShaderMaterial, r: float, vel: Vector2, spin: float) -> void:
	_mat = m
	_r = r
	_vel = vel
	_spin = spin
	m.set_shader_parameter(&"ext", 1.6)
	m.set_shader_parameter(&"clip_r", 100.0)
	m.set_shader_parameter(&"iris_at", Vector2.ZERO)
	m.set_shader_parameter(&"iris_r", 1.0)
	m.set_shader_parameter(&"squash_k", 1.0)
	m.set_shader_parameter(&"pupil", 0.0)
	material = m


func _process(delta: float) -> void:
	_t += delta
	_vel.y += GRAVITY * delta
	position += _vel * delta
	rotation += _spin * delta
	_mat.set_shader_parameter(&"fade", clampf(1.0 - (_t - LIFE * 0.4) / (LIFE * 0.6), 0.0, 1.0))
	if _t >= LIFE:
		queue_free()


func _draw() -> void:
	var e: float = _r * 1.6
	draw_colored_polygon(
		PackedVector2Array([Vector2(-e, -e), Vector2(e, -e), Vector2(e, e), Vector2(-e, e)]),
		Color.WHITE, PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]))
