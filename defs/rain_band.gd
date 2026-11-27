@tool
class_name RainBand
extends Resource
## One depth band of rain (plans/rain.md RN2): where it is and how it differs from the weather's
## look. It parallaxes like a depth layer at `depth` and takes that depth's light and haze.

@export var on: bool = true
## Like a layer's name: negative behind the play layer, positive in front.
@export_range(-1000, 1000, 10) var depth: float = 0.0
## Multipliers on the weather's look (RainLook.band).
@export_range(0, 4, 0.01) var density: float = 1.0
@export_range(0, 4, 0.01) var thickness: float = 1.0
@export_range(0, 4, 0.01) var opacity: float = 1.0
@export_range(0, 4, 0.01) var length: float = 1.0
## The most opaque its drops get (the near band stays light so it never hides the player).
@export_range(0, 1, 0.01) var opacity_max: float = 1.0
## Extra softness (screen px): a slight blur for the near band.
@export_range(0, 4, 0.1) var soft: float = 0.0
## Darker ink (0: as the weather's).
@export_range(0, 1, 0.01) var ink_dark: float = 0.0
## The shader's grid (px in the band): one drop per cell at most.
@export var cell: Vector2 = Vector2(9, 90)
@export var pattern_seed: float = 0.0


static func make(d: float, dens: float, thick: float, opac: float, cap: float, cell_size: Vector2, s: float) -> RainBand:
	var b: RainBand = RainBand.new()
	b.depth = d
	b.density = dens
	b.thickness = thick
	b.opacity = opac
	b.opacity_max = cap
	b.cell = cell_size
	b.pattern_seed = s
	return b


## Far (fine, faint, dense, hazed), mid (behind the play layer) and near (thick, few, soft, dark).
static func defaults() -> Array[RainBand]:
	var far: RainBand = make(-800.0, 1.5, 0.6, 0.6, 1.0, Vector2(7, 70), 11.0)
	far.length = 0.8
	var mid: RainBand = make(-150.0, 1.0, 1.0, 1.0, 1.0, Vector2(9, 90), 23.0)
	var near: RainBand = make(200.0, 0.2, 2.2, 1.0, 0.5, Vector2(16, 160), 37.0)
	near.soft = 1.0
	near.ink_dark = 0.5
	return [far, mid, near]
