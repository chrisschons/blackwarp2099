class_name HeartTest
extends Node2D
## The dungeon hearts, one at a time, and you can't die. Open heart_test.tscn and press F6.
## Each one: find the way through its shields, hurt the heart while it's open, and again, till it dies. Then the
## next comes; after the last, the first again.
## N / B: the next or last heart. G: break its shields now. H: open it and take it to the next layer.
## P: your weapons and relics (Respawn there starts this heart again).
## New hearts in content/hearts/ join by themselves (after those in ORDER).

const HEARTS: String = "res://content/hearts/"
const ORDER: Array[String] = ["boiler", "tidewheel", "storm-organ", "glass-heart", "rooted-heart", "glutton", "music-box", "black-sun"]
## The next heart this long after the last one has gone.
const REST: float = 3.2
const CREAM: Color = Color("#ece4d0")
## You start this far from it.
const START: Vector2 = Vector2(-720, 0)

@export var room: PackedScene = preload("res://tools/heart_test/heart_chamber.tscn")

static var _last: int = 0  ## the heart you were on, for Respawn

var kinds: Array[EnemyDef] = []
var at: int = 0
var heart: Heart
var area: HeartArea
var junk: HeartJunk
var motes: HeartMotes
var _was_god: bool = false
var _rest: float = 0.0
var _hud: Control


func _enter_tree() -> void:
	_was_god = Tune.god
	Tune.god = true


func _exit_tree() -> void:
	Tune.god = _was_god


func _ready() -> void:
	kinds = all_kinds()
	area = room.instantiate()
	area.heart_at = area.size / 2.0
	var start: Entrance = Entrance.new()  # (before the Area places the player)
	start.id = &"heart-test"
	start.position = area.heart_at + START
	area.add_child(start)
	start.owner = area  # (it only looks among its own)
	area.default_entrance = start.id
	add_child(area)
	motes = HeartMotes.new()
	motes.area = area
	area.add_child(motes)
	junk = HeartJunk.new()
	junk.area = area
	area.add_child(junk)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 4  # with the HUD
	add_child(layer)
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.draw.connect(_draw_hud)
	layer.add_child(_hud)
	go(_last)


static func all_kinds() -> Array[EnemyDef]:
	var ids: Array[String] = ORDER.duplicate()
	for file: String in ResourceLoader.list_directory(HEARTS):
		if file.ends_with(".tres") and not ids.has(file.get_basename()):
			ids.append(file.get_basename())
	var out: Array[EnemyDef] = []
	for id: String in ids:
		out.append(load(HEARTS + id + ".tres"))
	return out


## Bring in this heart, in place of what's here.
func go(i: int) -> void:
	at = posmod(i, kinds.size())
	_last = at
	_rest = 0.0
	var combat: Combat = Combat.current
	if is_instance_valid(heart):
		heart.queue_free()
	for c: HeartChunk in junk.chunks():
		c.queue_free()
	combat.bullets.cut_enemy_shots(func(_p: Vector2, _r: float) -> bool: return true, CREAM)
	var d: EnemyDef = kinds[at]
	var brain: HeartBrain = d.brain
	junk.kind = brain.junk_kind
	junk.color = brain.plate_color.lerp(brain.shot_color, 0.25).lightened(0.2)
	motes.color = brain.shot_color.lerp(CREAM, 0.45)
	var air: AtmosphereDef = area.atmosphere.duplicate()
	air.background = brain.back_color
	area.atmosphere = air
	(area.get_node("-1000 sky") as Backdrop).color = brain.back_color
	area.player_load = 1.0
	area.view = brain.view_out
	area.framing = brain.framing
	area.shift(Vector2(0, 1))
	heart = Heart.make(d, area, junk)
	area.add_child(heart)
	combat.fx.play(EffectDef.find(&"dissolve-burst"), { "at": heart.position, "color": d.color })
	Sfx.play(&"tear", heart.position)


func _physics_process(delta: float) -> void:
	Redraw.once(_hud)
	if Combat.frozen():
		return
	_rest = 0.0 if is_instance_valid(heart) and heart.alive() else _rest + delta
	if _rest >= REST:
		go(at + 1)


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.physical_keycode:
		KEY_N:
			go(at + 1)
		KEY_B:
			go(at - 1)
		KEY_G:
			if is_instance_valid(heart):
				heart.crack()
		KEY_H:
			next_layer()


## Straight to its next layer, as if you'd done all the damage it takes this time.
func next_layer() -> void:
	if not is_instance_valid(heart) or heart.phase == Heart.Phase.DYING:
		return
	heart.crack()
	heart.phase = Heart.Phase.OPEN
	heart.left = 1.0
	Combat.current.damage_enemy(heart, heart.hp, Vector2.UP, 0.0)


# ---------------- on the HUD ----------------

func _draw_hud() -> void:
	if Combat.current == null:
		return
	var mid: float = _hud.size.x / 2.0
	DungeonRoom.label(_hud, kinds[at].name, Vector2(mid, 44.0), 32, CREAM)
	var brain: HeartBrain = kinds[at].brain
	var here: bool = is_instance_valid(heart) and heart.alive()
	var line: String = "Next: " + kinds[(at + 1) % kinds.size()].name
	if here:
		match heart.phase:
			Heart.Phase.SHIELD:
				line = "%s   %d / %d" % [brain.hint, heart.done, heart.need]
			Heart.Phase.BREAK, Heart.Phase.OPEN:
				line = "The heart is open"
			Heart.Phase.DYING:
				line = "It's going"
			_:
				line = "Its shields are coming up"
	DungeonRoom.label(_hud, "%d / %d   ·   %s" % [at + 1, kinds.size(), line], Vector2(mid, 72.0), 18, CREAM)
	DungeonRoom.label(_hud, "N  next    B  back    G  break its shields    H  next layer    P  weapons", Vector2(mid, _hud.size.y - 24.0), 16, Color(CREAM, 0.7))
	if here and heart.phase == Heart.Phase.OPEN:  # how long it stays open
		var k: float = clampf(heart.left / brain.open_time, 0.0, 1.0)
		_hud.draw_rect(Rect2(mid - 143.0, 85.0, 286.0, 12.0), Fx.INK)
		_hud.draw_rect(Rect2(mid - 140.0, 88.0, 280.0 * k, 6.0), kinds[at].color.lightened(0.3))
	_draw_dial(Vector2(_hud.size.x - 52.0, 52.0))
	if here and heart.phase == Heart.Phase.SHIELD:
		for p: Vector2 in brain.targets(heart):
			DungeonRoom.point_at(_hud, area.to_global(p), brain.shot_color)
		DungeonRoom.point_at(_hud, heart.global_position, CREAM)


## Which way gravity pulls where you are, and how hard.
func _draw_dial(c: Vector2) -> void:
	var g: Vector2 = area.pull_here(Combat.current.player.position)
	_hud.draw_circle(c, 27.0, Color(Fx.INK, 0.75))
	_hud.draw_arc(c, 25.0, 0.0, TAU, 32, Color(CREAM, 0.6), 2.0)
	if g.length() < 0.08:
		_hud.draw_circle(c, 3.0, CREAM)
		return
	var d: Vector2 = g.normalized()
	var l: float = 6.0 + 11.0 * minf(1.0, g.length() / 1.7)
	var n: Vector2 = d.orthogonal()
	_hud.draw_line(c - d * l, c + d * (l - 6.0), CREAM, 4.0)
	_hud.draw_colored_polygon([c + d * l, c + d * (l - 9.0) + n * 7.0, c + d * (l - 9.0) - n * 7.0], CREAM)
