@tool
class_name Occluder
extends Node
## Marks front art that can hide characters, and how it shows them (plans/complete/occlusion.md). The
## drawings that hide things are its `targets`: by default its parent when that's a Sprite2D (add
## one by hand under any front-layer sprite); a TerrainPiece makes its own for `Front` (and `Base`
## when `base_over`). The `Occlusion` manager finds which characters are behind it on screen.
##   OUTLINE: characters behind it show an outline over it (OC2).
##   HALFTONE: its fill breaks into dots round the player (OC3). BOTH: both.
##   FADE: it fades while the player is behind it (canopies, things that hide on entry).
##   NONE: nothing (see-through art: vines, lattices). No Occluder is made for NONE.
##
## Which mode for which art:
##   - Solid front art a character can be fully behind (a rock's front, a pillar, an overhang):
##     OUTLINE. Characters stay readable; the art stays whole.
##   - Big solid art the player spends time behind (a huge rock, a wall): BOTH, or HALFTONE when the
##     outline isn't wanted. The fill breaks into dots round the player only (not enemies, so a
##     crowd doesn't turn it into a sieve). `radius` sets the hole.
##   - A canopy, a roof, something you go into: FADE.
##   - See-through art (vines, grass, lattices, thin bones): NONE.
## When to add one by hand: front art that isn't a TerrainPiece (a plain Sprite2D on a front layer):
## add an Occluder node under the sprite and pick the mode. A TerrainPiece makes its own from its
## `occlude` setting. Only Sprite2D targets are traced by alpha; other drawings count by their rect.

enum Mode { NONE, OUTLINE, HALFTONE, BOTH, FADE }

## Every Occluder in the tree that does something (not NONE), in game only.
static var all: Array[Occluder] = []

@export var mode: Mode = Mode.OUTLINE
## The halftone cut's radius, in base-resolution screen pixels (HALFTONE, BOTH).
@export var radius: float = 120.0

## The drawings that hide characters. HALFTONE and BOTH give each its own depth material.
var targets: Array[CanvasItem] = []:
	set(v):
		targets = v
		if is_node_ready() and not Engine.is_editor_hint():
			_prepare()
## How much a player is behind it (0–1, eased by the manager): the fade and the halftone follow it.
var amount_for_player: float = 0.0
## Set by the manager each step: some player has it in its covering set.
var player_behind: bool = false
## Per target, filled by the manager: { xf (screen → texture px), bounds (screen), bitmap, z }.
var shapes: Array[Dictionary] = []
var on_screen: bool = false
var _alpha0: Dictionary = {}  ## target → its own modulate alpha (FADE)


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if targets.is_empty() and get_parent() is Sprite2D:
		targets = [get_parent() as CanvasItem]
	_prepare()


func cuts() -> bool:
	return mode == Mode.HALFTONE or mode == Mode.BOTH


## HALFTONE / BOTH: each target draws with its own copy of the depth material (masked, so the area
## keeps its layer look and light on it) with the cut switched on.
func _prepare() -> void:
	if not cuts():
		return
	var area: Area = Area.current(self)
	for t: CanvasItem in targets:
		if not is_instance_valid(t):
			continue
		var m: ShaderMaterial = t.material as ShaderMaterial
		if m == null or m.shader == null or m.shader.resource_path != "res://fx/depth.gdshader":
			m = AtmosphereDef.material({ "color": Color.WHITE, "amount": 0.0 })
			t.material = m
		elif not m.get_shader_parameter(&"occ_on"):  # (its own copy: a material can be shared)
			m = m.duplicate() as ShaderMaterial
			t.material = m
		m.set_shader_parameter(&"masked", true)
		m.set_shader_parameter(&"occ_on", true)
		if area != null:
			area.keep_look(t)


func _enter_tree() -> void:
	if not Engine.is_editor_hint() and mode != Mode.NONE and not all.has(self):
		all.append(self)


func _exit_tree() -> void:
	all.erase(self)


## FADE: the targets' alpha follows the player amount, down to `faded` (their own alpha kept).
func apply_fade(faded: float) -> void:
	for t: CanvasItem in targets:
		if not is_instance_valid(t):
			continue
		if not _alpha0.has(t):
			_alpha0[t] = t.modulate.a
		t.modulate.a = float(_alpha0[t]) * lerpf(1.0, faded, amount_for_player)
