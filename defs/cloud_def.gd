@tool
class_name CloudDef
extends Resource
## A kind of cloud (plans/sky.md SK1): flat bottoms, big flat masses, a faceted top (straight
## segments between noise samples, never a bubble outline), a blunt head upwind and a long thin
## tail downwind that can split into strands; bigger ones are stacked tiers (shelves). Built by
## CloudShape, drawn by Cloud (areas/pieces/cloud.gd) with fx/cloud.gdshader. Sizes in world px.

enum Ink { NONE, THIN, HEAVY }
## FACETED: straight segments between noise samples (streaks, flat banks). PUFFY: a cumulus of
## overlapping round puffs on a flat base, each with a shadow crescent on its lower right and
## broken inner ink arcs where puffs overlap (the comic-book look).
enum Style { FACETED, PUFFY }

@export var style: Style = Style.FACETED:
	set(v):
		style = v
		emit_changed()

@export_group("Shape")
## Width of the lowest tier (a random pick between min and max per seed).
@export var width_min: float = 420.0:
	set(v):
		width_min = v
		emit_changed()
@export var width_max: float = 640.0:
	set(v):
		width_max = v
		emit_changed()
## Height as a share of the width (low: flat masses).
@export_range(0.04, 0.4, 0.01) var height: float = 0.14:
	set(v):
		height = v
		emit_changed()
## Px between top samples: bigger is chunkier.
@export_range(12, 120, 1, "suffix:px") var facet: float = 44.0:
	set(v):
		facet = v
		emit_changed()
## Noise on the top (0: smooth envelope, 1: very lumpy).
@export_range(0, 1, 0.01) var lumps: float = 0.45:
	set(v):
		lumps = v
		emit_changed()
## 1: a ruler-flat base; lower adds a slight wobble and the odd step.
@export_range(0, 1, 0.01) var flat_base: float = 0.9:
	set(v):
		flat_base = v
		emit_changed()
## How blunt the upwind end is (1: a wall, 0: a slow ramp).
@export_range(0, 1, 0.01) var head: float = 0.6:
	set(v):
		head = v
		emit_changed()
## Share of the width the tail takes (downwind).
@export_range(0, 0.8, 0.01) var tail: float = 0.35:
	set(v):
		tail = v
		emit_changed()
## Px thick at the very end of the tail.
@export_range(0, 20, 0.5, "suffix:px") var tail_thin: float = 3.0:
	set(v):
		tail_thin = v
		emit_changed()
## The tail splitting: 1 one tail, 2–3 strands.
@export_range(1, 3) var strands: int = 1:
	set(v):
		strands = v
		emit_changed()
## Stacked slabs (shelves), 1–3.
@export_range(1, 3) var tiers: int = 1:
	set(v):
		tiers = v
		emit_changed()
## How far each tier sits off the one below, as a share of the width.
@export_range(0, 0.5, 0.01) var tier_offset: float = 0.15:
	set(v):
		tier_offset = v
		emit_changed()

@export_group("Look")
## The body's colour as drawn (the area's light and haze go over it).
@export var body: Color = Color("#f2f1ee"):
	set(v):
		body = v
		emit_changed()
## The lit top band.
@export var top: Color = Color("#ffffff"):
	set(v):
		top = v
		emit_changed()
## The underside band: shadow by day (the atmosphere's cloud_under multiplies it).
@export var under: Color = Color("#c9ccd8"):
	set(v):
		under = v
		emit_changed()
## Band heights as a share of each slab's height: the underside up to under_h, the top above top_h.
@export_range(0, 1, 0.01) var under_h: float = 0.2:
	set(v):
		under_h = v
		emit_changed()
@export_range(0, 1, 0.01) var top_h: float = 0.72:
	set(v):
		top_h = v
		emit_changed()
## Halftone dot size (screen px) where bands meet; 0: hard band edges.
@export_range(0, 16, 0.5) var dot: float = 5.0:
	set(v):
		dot = v
		emit_changed()
## Share of each band given to the halftone fringe.
@export_range(0, 0.5, 0.01) var dot_edge: float = 0.12:
	set(v):
		dot_edge = v
		emit_changed()
## The rim on edges facing the light (px, before the cloud's scale).
@export_range(0, 16, 0.5) var rim: float = 5.0:
	set(v):
		rim = v
		emit_changed()
## Ink outline. NONE suits far clouds (far reads as haze).
@export var ink: Ink = Ink.THIN:
	set(v):
		ink = v
		emit_changed()
@export var ink_color: Color = Color("#0b0a12"):
	set(v):
		ink_color = v
		emit_changed()

@export_group("Puffs")
## PUFFY: how big puffs are (× facet), how much of the inside gets puffs (shadows and inner arcs),
## the shadow crescent's width (share of a puff's radius) and the inner ink arcs' amount.
@export_range(0.5, 3, 0.05) var puff_size: float = 1.2:
	set(v):
		puff_size = v
		emit_changed()
## How much puff sizes differ: 0 all about the same, 1 from a third of puff_size to nearly three
## times it (many small, a few big).
@export_range(0, 1, 0.01) var puff_vary: float = 0.3:
	set(v):
		puff_vary = v
		emit_changed()
@export_range(0, 1, 0.01) var puff_fill: float = 0.4:
	set(v):
		puff_fill = v
		emit_changed()
@export_range(0, 0.8, 0.01) var shade: float = 0.32:
	set(v):
		shade = v
		emit_changed()
@export_range(0, 1, 0.01) var inner_lines: float = 0.6:
	set(v):
		inner_lines = v
		emit_changed()


const INK_PX: Array[float] = [0.0, 2.0, 4.0]


## The width for a seed, between min and max.
func width_for(seed: int) -> float:
	return lerpf(width_min, maxf(width_min, width_max), CloudShape.hash01(seed, 0.5))
