class_name DungeonRoom
extends Node2D
## Makes an area a dungeon room (one per area; plans/dungeon-runs.md). A fight room runs the
## area's WaveSpawner (turn its `autostart` off) and opens the doors once everything is dead. A
## boss room (`boss` on) brings in this dungeon's boss here, where this node is; when it dies you
## heal, the doors open, and it leaves its offers.

## The boss's room (it comes in at this node's position).
@export var boss: bool = false

const BOSS_DELAY: float = 1.6
const OFFER_GAP: float = 210.0
## Offers keep this far from the area's edges.
const OFFER_MARGIN: Vector2 = Vector2(330, 260)
## After the wave ends, the last few enemies are pointed at from the screen's edge.
const POINT_AT: int = 6
const TITLE_TIME: float = 3.0

var spawner: WaveSpawner
var the_boss: Enemy
## Its enemies are dead and the doors are open.
var clear: bool = false
var offers: Array[DungeonOffer] = []
var _title: float = TITLE_TIME
var _hud: Control


func _ready() -> void:
	var area: Area = Area.current(self)
	for n: Node in area.find_children("*", "WaveSpawner", true, false):
		spawner = n
	Events.kill.connect(_on_kill)
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 4  # with the HUD
	add_child(layer)
	_hud = Control.new()
	_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.draw.connect(_draw_hud)
	layer.add_child(_hud)
	_begin.call_deferred()  # (once the area has its solids and the player is placed)


func _begin() -> void:
	Dungeon.adopt(Area.current(self).id)
	if boss:
		Combat.current.after(BOSS_DELAY, _bring_boss)
	elif spawner == null or spawner.wave == null:
		_open()
	else:
		var wave: WaveDef = spawner.wave.duplicate()
		wave.count_max = Dungeon.def.count_at(wave.count_max, Dungeon.number)
		spawner.wave = wave
		spawner.cleared.connect(_open)
		spawner.start()


func _bring_boss() -> void:
	var b: DungeonBoss = Dungeon.def.boss_at(Dungeon.number)
	the_boss = Enemy.new()
	the_boss.def = b.enemy
	the_boss.health = b.health
	the_boss.respawns = false
	the_boss.elite = true
	the_boss.position = position
	var combat: Combat = Combat.current
	combat.fx.play(EffectDef.find(&"dissolve-burst"), { "at": global_position, "color": b.enemy.color })
	combat.fx.ink(global_position, Vector2.ZERO, Fx.INK, 30, 1.8)
	combat.add_shake(8.0)
	Sfx.play(&"tear", global_position)
	get_parent().add_child(the_boss)


func _on_kill(_source: HitSource, e: Enemy) -> void:
	if the_boss == null or e != the_boss:
		return
	the_boss = null
	_boss_died.call_deferred(e.global_position)


func _boss_died(at: Vector2) -> void:
	var combat: Combat = Combat.current
	if combat == null or combat.player.dead:
		return
	for e: Enemy in combat.enemies.duplicate():  # what it let out goes with it
		if is_instance_valid(e) and e.alive():
			combat.fx.ink(e.position, Vector2.ZERO, e.def.color, 10, 1.2)
			e.respawns = false
			e.die()
	combat.bullets.cut_enemy_shots(func(_p: Vector2, _r: float) -> bool: return true, Color("#ece4d0"))
	combat.player.hp = combat.player.max_hp
	_open()
	var drawn: Array[WeaponDef] = DungeonDef.draw_offers(DungeonDef.pool(), Dungeon.def.offers, Dungeon.rng)
	var area: Area = Area.current(self)
	var mid: Vector2 = offers_at(area.to_local(at), area.size, drawn.size())
	for i: int in drawn.size():
		_put_down(drawn[i], 1, mid + Vector2((i - (drawn.size() - 1) / 2.0) * OFFER_GAP, 0.0), true)


## The middle of a row of `n` offers for a boss that died at `at`: as near as the area allows.
static func offers_at(at: Vector2, size: Vector2, n: int) -> Vector2:
	var half: Vector2 = OFFER_MARGIN + Vector2((n - 1) / 2.0 * OFFER_GAP, 0.0)
	half = half.min(size / 2.0)
	return at.clamp(half, size - half)


func _put_down(w: WeaponDef, n: int, at: Vector2, fresh: bool) -> void:
	var o: DungeonOffer = DungeonOffer.new()
	o.weapon = w
	o.copies = n
	o.fresh = fresh
	o.position = at
	o.taken.connect(_on_taken)
	offers.append(o)
	get_parent().add_child(o)


## One was taken: the boss's others go, what you gave up stays here, and the run is kept from the
## next dungeon on (so quitting now doesn't lose it).
func _on_taken(o: DungeonOffer, dropped: WeaponDef, n: int) -> void:
	Sfx.play(&"ui_select")
	var fx: Fx = Combat.current.fx
	for x: DungeonOffer in offers.duplicate():
		if x == o or (o.fresh and x.fresh):
			fx.sparks(x.global_position, x.weapon.main_color(), 14 if x == o else 6, 0.7)
			offers.erase(x)
			x.queue_free()
	if dropped != null:
		_put_down(dropped, n, o.position, false)
	Dungeon.checkpoint(Dungeon.number + 1)


func _open() -> void:
	clear = true
	_title = TITLE_TIME
	for n: Node in Area.current(self).find_children("*", "DungeonDoor", true, false):
		(n as DungeonDoor).open = true
	Sfx.play(&"travel")


# ---------------- on the HUD: where you are, and the last enemies ----------------

func _process(delta: float) -> void:
	_title = maxf(0.0, _title - delta)
	_hud.visible = Dungeon.active
	_hud.queue_redraw()


func _status() -> String:
	if clear:
		return "Take one, then choose a door" if not offers.is_empty() and offers[0].fresh else "The way is open"
	if boss:
		return "Beat the boss"
	if spawner != null and spawner.done:
		return "%d left" % spawner.alive_count()
	return "Clear the room"


func _draw_hud() -> void:
	var w: float = _hud.size.x
	var where: String = "BOSS" if boss else "ROOM %d OF %d" % [Dungeon.index + 1, Dungeon.rooms.size()]
	# (all on one line: the HUD's banners, "LEVEL 2", come in just under it)
	_text("DUNGEON %d  ·  %s  ·  %s" % [Dungeon.number, where, _status()], Vector2(w / 2.0, 34.0), 18,
		Color("#9fe0a8") if clear else Color("#ece4d0"))
	if _title > 0.0 and not clear and Dungeon.index == 0:
		_text("DUNGEON %d" % Dungeon.number, Vector2(w / 2.0, _hud.size.y * 0.3), 64,
			Color(Color("#ece4d0"), minf(1.0, _title / 0.6)))
	if clear or spawner == null or not spawner.done or spawner.alive_count() > POINT_AT:
		return
	var ct: Transform2D = get_viewport().get_canvas_transform()
	for e: Enemy in Combat.current.enemies:
		if not is_instance_valid(e) or not e.alive():
			continue
		var mark: Dictionary = WaveSpawner.edge_mark(ct * e.global_position, _hud.size, 26.0)
		if mark.is_empty():
			continue
		var out: Vector2 = mark.out
		var tip: PackedVector2Array = [mark.at + out * 14.0, mark.at - out * 8.0 + mark.along * 13.0,
			mark.at - out * 8.0 - mark.along * 13.0]
		_hud.draw_colored_polygon(tip, e.def.color)
		tip.append(tip[0])
		_hud.draw_polyline(tip, Fx.INK, 3.0)


func _text(s: String, at: Vector2, size: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	at.x -= font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	_hud.draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(5, size / 6), Color(Fx.INK, color.a))
	_hud.draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
