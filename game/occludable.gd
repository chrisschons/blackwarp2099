class_name Occludable
extends Node
## On a character (Player, Enemy, Thing): its screen rect for the `Occlusion` manager, and how much
## it's hidden behind front art (`amount`, eased 0–1). The rect is the union of the screen rects of
## the visible Sprite2D / Polygon2D under its parent.

enum Kind { PLAYER, ENEMY, NPC }

## Every Occludable in the tree.
static var all: Array[Occludable] = []

var kind: Kind = Kind.ENEMY
## Its screen rect this step (empty when nothing of it is drawn).
var rect: Rect2 = Rect2()
## The character's z (what it's drawn at): only art drawn above it hides it.
var z: int = 0
## 0–1: eased toward 1 while covered, 0 when not.
var amount: float = 0.0
## 0–1: the same, for occluders that outline (OUTLINE, BOTH): the outline's strength.
var outline_amount: float = 0.0
## The occluders covering it this step (kept between steps; leaving one while behind another
## keeps it covered).
var covering: Array[Occluder] = []
var _sources: Array[Node2D] = []
## Its outline over covering art (made the first time it's covered, kept after).
var outline: OcclusionOutline
var _since_collect: int = 1000

## Sources are looked for again this often (steps): rigs can be added after it.
const RECOLLECT: int = 30


static func make(k: Kind) -> Occludable:
	var o: Occludable = Occludable.new()
	o.name = "Occludable"
	o.kind = k
	return o


func _enter_tree() -> void:
	if not all.has(self):
		all.append(self)


func _exit_tree() -> void:
	all.erase(self)


## The character it's on.
func body() -> CanvasItem:
	return get_parent() as CanvasItem


## Works out this step's screen rect and z.
func refresh() -> void:
	var b: CanvasItem = body()
	rect = Rect2()
	if b == null or not b.is_visible_in_tree():
		return
	_since_collect += 1
	if _since_collect > RECOLLECT or _sources.is_empty():
		_since_collect = 0
		_sources.clear()
		Afterimage.collect(b, _sources)
	z = Occlusion.effective_z(b)
	var first: bool = true
	for s: Node2D in _sources:
		if not is_instance_valid(s) or not s.is_visible_in_tree():
			continue
		var r: Rect2 = Occlusion.screen_rect(s)
		if r.size == Vector2.ZERO:
			continue
		rect = r if first else rect.merge(r)
		first = false


## The drawings it's made of (for the outline's copies).
func sources() -> Array[Node2D]:
	return _sources


## How bright the outline flashes now (0–1): the body's hit flash, or an enemy's tell.
func boost() -> float:
	var b: Node = get_parent()
	var f: Variant = b.get(&"flash")
	var k: float = clampf(float(f) * 4.0, 0.0, 1.0) if f is float else 0.0
	var tell: Variant = b.get(&"tell")
	if tell is float and float(tell) > 0.0:
		k = maxf(k, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.025))
	return k
