@tool
class_name EyeIris
extends Resource
## One retina of a boss eye (plans/eyeballs.md EY5; EyeDef.irises): its colours, where it
## sits in the white, its size, its own pupil, and how it looks at you (a little out of step).

## Art for a one-iris eye only (Eye.specs_of copies the def's iris_texture here). A boss's
## retinas are procedural: full circles melding into each other (fx/eye_retinas.gdshader).
@export var texture: Texture2D
@export var iris_dark: Color = Color("#3a0d10")
@export var iris_light: Color = Color("#e0823a")
## Where it sits (shares of the white's radius from its middle) and its radius (share of the
## white's).
@export var at: Vector2 = Vector2.ZERO
@export_range(0.05, 0.9, 0.01) var size: float = 0.22
## Its pupil at rest (share of its radius; the def's other pupil sizes scale with it).
@export_range(0, 1, 0.01) var pupil_base: float = 0.4
## How far it rolls toward you (share of the white's radius − its own).
@export_range(0, 1, 0.01) var look_reach: float = 0.3
## How far behind the others it follows (0 in step; 1 twice as slow).
@export_range(0, 3, 0.01) var lag: float = 0.0
