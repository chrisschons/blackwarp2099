@tool
class_name ActiveWhen
extends Node
## Put under any node (an NPC, a door, an enemy, a light, a sound, a window) to have it only at some
## times of day (plans/complete/light.md L4). Outside its window the parent is hidden, stops (process off, so
## bodies and sounds stop too) and leaves its groups (so doors and NPCs can't be used). In a held
## area (a town) the time doesn't move, so it's set once on entry; in a live area it fades in and
## out as the window opens and closes (NPCs fade; they don't walk off yet). In the editor, a parent
## that's inactive at the day cycle's preview hour is drawn faint.

enum When { ALWAYS, DAY, DUSK, NIGHT, DUSK_AND_NIGHT, NOT_NIGHT, HOURS }

## The times of day, by hour (night wraps past midnight).
const DAY_FROM: float = 7.0
const DUSK_FROM: float = 18.0
const NIGHT_FROM: float = 21.0
const FADE: float = 1.0  ## seconds, live areas
const CHECK: float = 0.25  ## seconds between looks at the clock

@export var when: When = When.NIGHT:
	set(v):
		when = v
		_preview()
## For HOURS: from this hour up to (not including) `to_hour`; wraps past midnight (22 → 4).
@export_range(0, 24, 0.25, "suffix:h") var from_hour: float = 21.0:
	set(v):
		from_hour = v
		_preview()
@export_range(0, 24, 0.25, "suffix:h") var to_hour: float = 6.0:
	set(v):
		to_hour = v
		_preview()
## Off: when inactive the parent stays drawn and only stops and leaves its groups (a locked door).
@export var hide: bool = true

var active: bool = true
var _groups: Array[StringName] = []
var _since: float = 0.0
var _tween: Tween


## The window [from, to) in hours for a setting.
static func window(w: When, from: float = 0.0, to: float = 24.0) -> Vector2:
	match w:
		When.DAY:
			return Vector2(DAY_FROM, DUSK_FROM)
		When.DUSK:
			return Vector2(DUSK_FROM, NIGHT_FROM)
		When.NIGHT:
			return Vector2(NIGHT_FROM, DAY_FROM)
		When.DUSK_AND_NIGHT:
			return Vector2(DUSK_FROM, DAY_FROM)
		When.NOT_NIGHT:
			return Vector2(DAY_FROM, NIGHT_FROM)
		When.HOURS:
			return Vector2(from, to)
	return Vector2(0.0, 24.0)


## Hour `t` is inside [from, to), wrapping past midnight when from > to.
static func inside(t: float, win: Vector2) -> bool:
	t = fposmod(t, 24.0)
	if win.y - win.x >= 24.0:
		return true
	if win.x <= win.y:
		return t >= win.x and t < win.y
	return t >= win.x or t < win.y


func active_at(t: float) -> bool:
	return when == When.ALWAYS or inside(t, window(when, from_hour, to_hour))


## The hour that counts: the world clock while playing, the cycle's preview hour in the editor.
static func hour_now() -> float:
	if Engine.is_editor_hint():
		var c: DayCycleDef = DayCycleDef.main()
		return c.preview_hour if c != null else 12.0
	return WorldTime.hour()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE  # keeps looking at the clock while the parent is off
	if Engine.is_editor_hint():
		_preview()
		return
	set_active(active_at(hour_now()), true)


func _process(delta: float) -> void:
	_since += delta
	if _since < CHECK:
		return
	_since = 0.0
	if Engine.is_editor_hint():
		_preview()
		return
	var want: bool = active_at(hour_now())
	if want != active:
		set_active(want, false)


## Switches the parent on or off (`instant`: no fade).
func set_active(on: bool, instant: bool) -> void:
	var p: Node = get_parent()
	if p == null:
		return
	active = on
	if _tween != null:
		_tween.kill()
	var item: CanvasItem = p as CanvasItem if hide else null
	if on:
		for g: StringName in _groups:
			p.add_to_group(g, true)
		_groups.clear()
		p.process_mode = Node.PROCESS_MODE_INHERIT
		if item != null:
			item.visible = true
			if not instant:
				item.modulate.a = 0.0
				_tween = create_tween()
				_tween.tween_property(item, "modulate:a", 1.0, FADE)
			else:
				item.modulate.a = 1.0
		return
	for g: StringName in p.get_groups():
		if not String(g).begins_with("_") and g != AtmosphereDef.GLOW:
			_groups.append(g)
			p.remove_from_group(g)
	if item == null or instant:
		_off(p)
		return
	_tween = create_tween()
	_tween.tween_property(item, "modulate:a", 0.0, FADE)
	_tween.tween_callback(_off.bind(p))


func _off(p: Node) -> void:
	if p is CanvasItem and hide:
		(p as CanvasItem).visible = false
	p.process_mode = Node.PROCESS_MODE_DISABLED


## Editor: draw the parent faint when it's off at the preview hour (through the RenderingServer, so
## nothing is saved into the scene).
func _preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	var item: CanvasItem = get_parent() as CanvasItem
	if item != null and hide:
		RenderingServer.canvas_item_set_modulate(item.get_canvas_item(),
			item.modulate if active_at(hour_now()) else Color(item.modulate, item.modulate.a * 0.2))
