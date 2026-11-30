@tool
class_name EyeDef
extends Resource
## An eyeball's look and manner (plans/eyeballs.md EY1; game/eye.gd, fx/eye_white.gdshader,
## fx/eye_iris.gdshader): the white, a coloured iris (Chris's greyscale art through a ramp), a
## pupil that contracts, a highlight that stays put, and how it looks at you.
## Sizes in the white's space are shares of `radius` (1: the white's edge).

@export_group("Body")
## The white's radius (px).
@export_range(4, 600, 1, "suffix:px") var radius: float = 48.0
@export var white_color: Color = Color("#f2ede2")
## Soft shading toward the edge (0 flat, 1 strong), so it reads as a ball.
@export_range(0, 1, 0.01) var rim: float = 0.45
## The shading's colour (mixed in at the edge by `rim`).
@export var rim_color: Color = Color("#7d7590")
## The ink outline's width (px; 0 off).
@export_range(0, 20, 0.5, "suffix:px") var outline: float = 3.0
@export var outline_color: Color = Fx.INK

@export_group("Iris")
## Chris's retina: greyscale PNG, square, centred, transparent outside the iris, no pupil drawn.
## null: a procedural placeholder (streaks from noise).
@export var iris_texture: Texture2D
## The iris's radius as a share of the white's.
@export_range(0.1, 0.95, 0.01) var iris_size: float = 0.5
## The art's black becomes iris_dark, its white iris_light.
@export var iris_dark: Color = Color("#1c3550")
@export var iris_light: Color = Color("#7fb7d6")
## Overrides the two colours (0 → black of the art, 1 → white) for 3+ tones.
@export var iris_ramp: GradientTexture1D

@export_group("Pupil")
## Sizes as shares of the iris's radius. base: at rest; focus: with the player right on it (it
## shrinks toward this as you come within `sight`); hit: snapped to on a hit, then relaxes;
## tell: while winding up an attack.
@export_range(0, 1, 0.01) var pupil_base: float = 0.42
@export_range(0, 1, 0.01) var pupil_focus: float = 0.2
@export_range(0, 1, 0.01) var pupil_hit: float = 0.08
@export_range(0, 1, 0.01) var pupil_tell: float = 0.7
## How fast the pupil follows (spring rate, 1/s).
@export_range(0.5, 40, 0.1) var pupil_speed: float = 6.0
## How long a hit's pull lasts (s, to fade by about two thirds).
@export_range(0.05, 3, 0.05, "suffix:s") var pupil_hit_time: float = 0.5
@export var pupil_color: Color = Fx.INK

@export_group("Highlight")
## The wet dot, fixed in the white's space (it doesn't move with the iris).
@export var highlight_at: Vector2 = Vector2(-0.34, -0.38)
@export_range(0, 0.5, 0.005) var highlight_size: float = 0.13
@export var highlight_color: Color = Color(1, 1, 1, 0.95)
## A second smaller dot (0 off), where.
@export_range(0, 0.5, 0.005) var highlight2_size: float = 0.05
@export var highlight2_at: Vector2 = Vector2(-0.14, -0.2)

@export_group("Look")
## How far it sees you (px from its centre).
@export_range(0, 4000, 10, "suffix:px") var sight: float = 700.0
## How far the iris may roll: a share of (white radius − iris radius).
@export_range(0, 1, 0.01) var look_reach: float = 0.9
## How fast the iris follows (spring rate, 1/s; damped).
@export_range(0.5, 40, 0.1) var look_speed: float = 7.0
## How much the iris flattens along the look direction at the edge (foreshortening; 0 none).
@export_range(0, 0.9, 0.01) var squash: float = 0.4
## Twitches: about every this many seconds (0 off), up to this far (share of the roll).
@export_range(0, 20, 0.1, "suffix:s") var saccade_every: float = 2.5
@export_range(0, 1, 0.01) var saccade_size: float = 0.25
## Out of sight: wander slowly instead of drifting back to the middle.
@export var idle_wander: bool = false
