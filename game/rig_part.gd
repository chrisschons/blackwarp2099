@tool
class_name RigPart
extends Node2D
## One part of a rig (port of a rigs/*.json part). Its art is its children (a Sprite2D, or a
## Polygon2D with a Line2D outline, or a Line2D). The Rig places it every step; these are its
## settings. Rest is relative to its parent part (or the rig).

@export var part_id: StringName = &""
@export var parent_id: StringName = &""
@export var rest: Vector2 = Vector2.ZERO
@export var rest_rot: float = 0.0
@export var rest_scale: float = 1.0
## Only shown when the rig's set is on this option ("set:option"). Empty: always.
@export var set_option: String = ""
## Keeps its own colour; otherwise it takes the rig's (the host's).
@export var own_color: bool = false
## Flashes white while the host winds up (`tell`).
@export var blinks: bool = false

@export_group("Follow")
## How loosely it chases where it should be (0 rigid; 1 about 1.2 swings a second), in position and
## turn; how much the swing dies away; never further than `leash` (below 0: no leash).
@export_range(0, 1, 0.05) var follow_pos: float = 0.0
@export_range(0, 1, 0.05) var follow_rot: float = 0.0
@export_range(0, 2, 0.05) var damping: float = 0.7
@export var leash: float = -1.0

@export_group("Limits")
## Its turn relative to its parent stays within these.
@export var has_limits: bool = false
@export var limits: Vector2 = Vector2.ZERO

# The simulation (world space).
var wx: float = 0.0
var wy: float = 0.0
var wrot: float = 0.0
var wsx: float = 1.0
var wscale: float = 1.0
var vx: float = 0.0
var vy: float = 0.0
var vr: float = 0.0
var aim: float = 0.0
var placed: bool = false


## Paint its non-sprite art in this colour (unless it keeps its own).
func paint(c: Color) -> void:
	if own_color:
		return
	for n: Node in get_children():
		if n is Polygon2D:
			(n as Polygon2D).color = c
		elif n is Line2D and n.name != &"Outline":
			(n as Line2D).default_color = c
