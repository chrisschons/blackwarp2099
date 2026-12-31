@tool
class_name TentacleDef
extends Resource
## How a live tentacle moves and looks (areas/pieces/tentacle_arm.gd). Presets: tools/tentacle_demo/.
## Change a field in the Inspector and the arms using it change straight away, in the editor too.

## RINGS: stacked ink discs, each over the last, like the planet core's tendrils. FLESH: a smooth
## body in a flat colour with an ink outline (and a second tone on its shaded side, with shade_share
## up). PRINTED: the same body, its shaded side in halftone dots. BLACK: a plain silhouette, all `fill`.
enum Look { RINGS, FLESH, PRINTED, BLACK }

@export_group("Body")
## Root to tip, at full stretch.
@export_range(60, 2000, 5, "suffix:px") var length: float = 600.0:
	set(v):
		length = v
		emit_changed()
@export_range(2, 200, 0.5, "suffix:px") var radius_root: float = 42.0:
	set(v):
		radius_root = v
		emit_changed()
@export_range(1, 200, 0.5, "suffix:px") var radius_tip: float = 8.0:
	set(v):
		radius_tip = v
		emit_changed()
## The taper from root to tip: 1 straight, over 1 thins early (a whip), under 1 stays thick.
@export_range(0.2, 4, 0.05) var taper: float = 0.9:
	set(v):
		taper = v
		emit_changed()
## Uneven width: how much it swells and pinches along the way, on top of the taper. 0: smooth.
@export_range(0, 0.9, 0.01) var vary: float = 0.0:
	set(v):
		vary = v
		emit_changed()
## How many swells and pinches from root to tip. Each arm's `seed` gives it its own.
@export_range(2, 30, 1) var vary_count: int = 8:
	set(v):
		vary_count = v
		emit_changed()
## Joints the solver moves. More bend finer and cost more.
@export_range(4, 60, 1) var joints: int = 24:
	set(v):
		joints = v
		emit_changed()

@export_group("Solver")
## Passes back and forth along the arm each frame. 2 is plenty: it carries on from the last frame.
@export_range(1, 8, 1) var iterations: int = 2
## The most one joint can turn from the last (degrees). Low: a stiff, sweeping arm. High: tight curls.
@export_range(2, 90, 1, "suffix:°") var max_bend: float = 22.0
## How much of its motion each joint carries on with: 0 none, higher whips and overshoots.
@export_range(0, 0.98, 0.01) var momentum: float = 0.8

@export_group("Wave")
## The ripple running along it: how far it pushes sideways, how many waves fit, how fast they run.
@export_range(0, 120, 0.5, "suffix:px") var wave_size: float = 16.0
@export_range(0, 6, 0.05) var wave_count: float = 1.6
@export_range(0, 20, 0.1) var wave_speed: float = 2.4

## A second, tighter ripple that grows toward the tip, so the end snakes from side to side: how far it
## leans at the very tip (0: none), and how many waves fit from root to tip.
@export_range(0, 90, 1, "suffix:°") var tip_wiggle: float = 55.0
@export_range(0, 5, 0.05) var tip_waves: float = 2.3

@export_group("Manner")
## How fast the tip goes after what it wants (higher: quicker).
@export_range(0.5, 40, 0.1) var eagerness: float = 4.0
## It keeps this far from you while it sizes you up.
@export_range(0, 600, 5, "suffix:px") var standoff: float = 120.0
## Loses interest after this long, and looks elsewhere for `bored_time`.
@export_range(0.5, 60, 0.1, "suffix:s") var interest: float = 9.0
@export_range(0, 60, 0.1, "suffix:s") var bored_time: float = 2.5
## Lunges at you this often while you're in reach (0: never), after drawing back for `wind_up`.
@export_range(0, 30, 0.1, "suffix:s") var strike_every: float = 2.6
@export_range(0.05, 3, 0.05, "suffix:s") var wind_up: float = 0.6
@export_range(0.05, 2, 0.01, "suffix:s") var strike_time: float = 0.24
@export_range(0, 20, 0.5) var strike_damage: float = 1.0

@export_group("Hurt")
@export_range(1, 5000, 1) var hp: float = 60.0
## This much damage makes it snap back and curl up for `recoil_time`.
@export_range(0, 1000, 0.5) var flinch_at: float = 8.0
@export_range(0.1, 10, 0.1, "suffix:s") var recoil_time: float = 0.9
## Out of health, it shoots back into its hole and grows out again after this long.
@export_range(0.1, 60, 0.1, "suffix:s") var regrow_after: float = 3.0

@export_group("Look")
@export var look: Look = Look.RINGS:
	set(v):
		look = v
		emit_changed()
@export var fill: Color = Color("#0b0a12"):
	set(v):
		fill = v
		emit_changed()
## The shaded side (Flesh, Printed).
@export var shade: Color = Color("#0b0a12"):
	set(v):
		shade = v
		emit_changed()
## The rings' lines, or the body's outline.
@export var line: Color = Color("#f2ede2"):
	set(v):
		line = v
		emit_changed()
@export_range(0, 20, 0.1, "suffix:px") var line_width: float = 1.6:
	set(v):
		line_width = v
		emit_changed()
## How much of its width is in shade (Flesh, Printed). 0: none.
@export_range(0, 1, 0.01) var shade_share: float = 0.36:
	set(v):
		shade_share = v
		emit_changed()
## Px between the halftone's dots (Printed, and the shadow).
@export_range(2, 40, 0.5, "suffix:px") var dot: float = 7.0:
	set(v):
		dot = v
		emit_changed()
## Discs or pieces it's drawn with.
@export_range(8, 200, 1) var beads: int = 64:
	set(v):
		beads = v
		emit_changed()
## The pulse that runs up it as it draws back to lunge.
@export var hot: Color = Color("#ff3f7f"):
	set(v):
		hot = v
		emit_changed()
@export_range(0, 1, 0.01) var pulse_swell: float = 0.3

@export_group("Shadow")
## A halftone shadow behind it, further off toward the tip. See-through: none.
@export var shadow: Color = Color(0.04, 0.04, 0.07, 0.0):
	set(v):
		shadow = v
		emit_changed()
@export var shadow_root: Vector2 = Vector2(6, 8)
@export var shadow_tip: Vector2 = Vector2(34, 44)
