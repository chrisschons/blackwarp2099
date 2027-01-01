@tool
class_name SceneryBitDef
extends Resource
## One small piece of scenery (a fern, an icicle, a rib) that gets used over and over. SceneryEdge grows
## them along terrain; SceneryBit places one by hand. Several make a SceneryKit (a biome).
##
## **Your drawing replaces the placeholder by its file name:** content/scenery/jungle/fern.tres looks for
## img/scenery/jungle/fern.png (or .svg), then fern-2, fern-3… up to 9 for more versions, picked at random.
## Draw it standing on the bottom edge of the picture (the root in the middle); things that hang
## (`grows` Down) hang from the top edge. It's scaled to `size`'s height, so any resolution works: about
## twice `size` is sharp.

## Which way it points. Out: away from the surface. Up: always up. Down: hangs.
enum Grows { OUT, UP, DOWN }
## The placeholder's shape (SceneryShapes).
enum Shape { TUFT, FERN, LEAF, BUSH, VINE, ROOT, MUSHROOM, ROCK, CRYSTAL, SPIKE, BONE, RIBS, SKULL, SPINE,
	POD, KELP, CORAL, TUBES, TRUNK, SLAB, RING, CABLE, MOUND, FAN, CURTAIN, ORB,
	COMB, JELLY, BLOOM, FEATHER, WEB, COIL, CLAM, TENTACLE, FLAME, TERRACE, BOLT, CACTUS, HOODOO, COCOON,
	PANEL, GEAR, PISTON, PIPE, CUBE, SOLID, JAR, WINDOW, LAMP, CIRCUIT, CONSOLE, BIOPIPE, MASK, EGG, TURBINE, CHAIN, GIRDER,
	PILLAR, CANDLES, GARGOYLE, CHANDELIER, BANNER, COFFIN, ARMOUR, TOWER, CLOCK, GOOP, BUBBLES, BRACKET, FERRO, PINE, STREAM, PALM, SHELL, BOAT,
	SALT, PLATES }

const CONTENT: String = "res://content/scenery/"
const ART: String = "res://img/scenery/"
## Placeholder versions of each bit.
const VERSIONS: int = 4

@export var name: String = ""
## What to draw.
@export_multiline var note: String = ""
## Its size in the world (px, at scale 1). The view is 720 px high in the test scene, 540 in most areas.
@export var size: Vector2 = Vector2(60, 60)
@export_range(0.1, 3, 0.05) var scale_min: float = 0.75
@export_range(0.1, 3, 0.05) var scale_max: float = 1.2
## Pictures to use instead of looking them up by file name.
@export var art: Array[Texture2D] = []

@export_group("Where it grows")
@export var grows: Grows = Grows.OUT
@export var on_floor: bool = true
@export var on_wall: bool = false
@export var on_ceiling: bool = false
## About how far apart (px along the surface).
@export_range(10, 4000, 5, "suffix:px") var every: float = 160.0
## Grows in clumps of up to this many.
@export_range(1, 8) var clump: int = 1
## The share of its height that's under the surface.
@export_range(0, 0.6, 0.01) var sink: float = 0.08
## Leans up to this much either way.
@export_range(0, 60, 1, "suffix:°") var lean: float = 8.0
## The share that stands behind the terrain (its root hidden), and the share in front of you. The rest
## sits on the terrain, behind you.
@export_range(0, 1, 0.05) var behind: float = 0.5
@export_range(0, 1, 0.05) var in_front: float = 0.0

@export_group("Moving")
## How much it bends in the wind and when you brush past (0: stiff, 1: grass).
@export_range(0, 1.5, 0.05) var sway: float = 0.0

@export_group("Placeholder")
@export var shape: Shape = Shape.TUFT
@export var color: Color = Color("#2fae66")
@export var color_2: Color = Color("#1a6d5a")
## How many blades, caps, spikes…
@export_range(1, 24) var count: int = 5
## How much it curves (-1..1).
@export_range(-1, 1, 0.05) var curl: float = 0.3
## Extras, by shape (an eye in a pod, holes in a leaf, glyphs on a slab).
@export_range(0, 3) var extra: int = 0

static var _art: Dictionary = {}  ## file path without its ending → Array[Texture2D]
static var _meshes: Dictionary = {}  ## placeholder key → ArrayMesh


## Its id: the file's name (`fern`), and its kit's folder with it (`jungle/fern`).
func id() -> String:
	return resource_path.trim_prefix(CONTENT).get_basename()


func hangs() -> bool:
	return grows == Grows.DOWN


## The pictures: `art`, else those found by file name.
func pictures() -> Array[Texture2D]:
	if not art.is_empty() or not resource_path.begins_with(CONTENT):
		return art
	var key: String = id()
	if not _art.has(key):
		_art[key] = find_art(key)
	return _art[key]


## img/scenery/<key>.png (or .svg), then <key>-2 … -9.
static func find_art(key: String) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for i: int in range(1, 10):
		for ending: String in [".png", ".svg", ".webp"]:
			var path: String = ART + key + ("" if i == 1 else "-%d" % i) + ending
			if ResourceLoader.exists(path):
				out.append(load(path))
				break
	return out


## Look for pictures again (new files).
static func forget_art() -> void:
	_art.clear()


## The placeholder for this version (shared by every bit that looks the same).
func placeholder(version: int) -> ArrayMesh:
	var v: int = posmod(version, VERSIONS)
	var key: int = hash([shape, size, color, color_2, count, curl, extra, grows, v])
	if not _meshes.has(key):
		_meshes[key] = SceneryShapes.build(self, v)
	return _meshes[key]


## May it grow on a surface facing `n` (out of the terrain)?
func fits(n: Vector2) -> bool:
	match SceneryPlan.facing(n):
		SceneryPlan.Facing.FLOOR:
			return on_floor
		SceneryPlan.Facing.CEILING:
			return on_ceiling
	return on_wall
