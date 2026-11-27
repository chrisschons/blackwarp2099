@tool
class_name TimeRules
extends Node
## What changes in an area at night besides its look (plans/complete/light.md L4): it can stop being
## peaceful (weapons out, enemies appear) and play other music. Put one in the area's Pieces, before
## its enemies (so the rule is set when they appear). Night is `ActiveWhen.window(night)`.

## The window that counts as night here.
@export var night: ActiveWhen.When = ActiveWhen.When.NIGHT
## A peaceful area allows fighting at night.
@export var fight_at_night: bool = true
## Music at night (empty: the area's own all day).
@export var night_music: MusicDef

var _area: Area
var _peaceful: bool = false
var _was_night: int = -1  ## -1 not yet set
var _since: float = 0.0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_area = Area.current(self)
	if _area == null:
		return
	_peaceful = _area.category == Area.Category.PEACEFUL
	apply(is_night(WorldTime.hour()))


func _process(delta: float) -> void:
	if _area == null or Engine.is_editor_hint():
		return
	_since += delta
	if _since >= ActiveWhen.CHECK:
		_since = 0.0
		var n: bool = is_night(WorldTime.hour())
		if int(n) != _was_night:
			apply(n)


func is_night(t: float) -> bool:
	return ActiveWhen.inside(t, ActiveWhen.window(night))


## The area's category for night or day: a peaceful area that allows fighting at night is normal then.
static func category_for(peaceful: bool, fight: bool, at_night: bool) -> Area.Category:
	return Area.Category.NORMAL if (not peaceful or (fight and at_night)) else Area.Category.PEACEFUL


func apply(at_night: bool) -> void:
	_was_night = int(at_night)
	_area.category = category_for(_peaceful, fight_at_night, at_night)
	var m: MusicDef = night_music if at_night and night_music != null else _area.music
	(func() -> void: Sfx.music(m)).call_deferred()  # after the area's own Sfx.music on entry
