@tool
class_name EffectDef
extends Resource
## An effect: a stack of layers that start together (port of content/effects/*.json; played by
## Fx.play). Files: content/effects/<id>.tres; `EffectDef.find(id)`.

const DIR: String = "res://content/effects"
static var _cache: Dictionary = {}

@export var name: String = ""
## The colour for layers without their own (a caller's colour wins).
@export var color: Color = Color("#ece4d0")
## Runs until it's stopped (or its host goes).
@export var loop: bool = false
## Drawn under the shots (smoke, fog), not over them.
@export var under: bool = false
## Takes the play layer's light and haze (dust, debris, smoke, drips); off: glows (sparks, embers).
@export var lit: bool = false
## Mix (normal) or Add: added effects glow, brightening what's under them (flames, spirits); they
## draw in their own node, so the others are unchanged. Not lit, and (for now) not with their own
## shader layers.
enum Blend { MIX, ADD }
@export var blend: Blend = Blend.MIX
@export var layers: Array[EffectLayer] = []


static func find(id: StringName) -> EffectDef:
	if not _cache.has(id):
		var path: String = DIR.path_join("%s.tres" % id)
		_cache[id] = load(path) if ResourceLoader.exists(path) else null
	return _cache[id]
