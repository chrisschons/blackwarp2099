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
## The band fades in from this `rain` (0: always there) to full at `full` (RainBand.fade).
@export_range(0, 1, 0.01) var from: float = 0.0
@export_range(0, 1, 0.01) var full: float = 1.0
## Draws over everything (the play layer and the foreground too), not just in front of its depth.
@export var over_all: bool = false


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


## How much of the band shows at this `rain`: 0 up to `from`, 1 from `full` on, smooth between.
static func fade(b: RainBand, rain: float) -> float:
	if b.from <= 0.0:
		return 1.0
	if rain <= b.from:
		return 0.0
	return smoothstep(b.from, maxf(b.full, b.from + 0.0001), rain)


## Far (fine, faint, dense, hazed), mid (behind the play layer), near (thick, few, soft, dark) and
## the heavy-rain screen: over everything, half the mid band's drops, fading in from rain 0.5.
static func defaults() -> Array[RainBand]:
	var far: RainBand = make(-800.0, 1.5, 0.6, 0.6, 1.0, Vector2(7, 70), 11.0)
	far.length = 0.8
	var mid: RainBand = make(-150.0, 1.0, 1.0, 1.0, 1.0, Vector2(9, 90), 23.0)
	var near: RainBand = make(200.0, 0.2, 2.2, 1.0, 0.5, Vector2(16, 160), 37.0)
	near.soft = 1.0
	near.ink_dark = 0.5
	var screen: RainBand = make(400.0, 0.5, 1.6, 0.9, 0.45, Vector2(12, 120), 53.0)
	screen.soft = 0.6
	screen.ink_dark = 0.3
	screen.from = 0.5
	screen.full = 0.85
	screen.over_all = true
	return [far, mid, near, screen]
