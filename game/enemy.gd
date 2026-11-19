@tool
class_name Enemy
extends Node2D
## One enemy, driven by its EnemyDef's brain (port of enemies/enemies.js + motions.js).
## Home is where it's placed; it respawns there.

@export var def: EnemyDef:
	set(v):
		def = v
		queue_redraw()

var hp: float = 0.0
var vel: Vector2 = Vector2.ZERO
var flash: float = 0.0
var wobble: float = 0.0
## Seconds until it comes back; > 0 while dead.
var dead: float = 0.0
var home: Vector2
var _t: float = 0.0  ## its own clock (hover path, wing flaps), starts random


func _ready() -> void:
	home = position
	if Engine.is_editor_hint() or def == null:
		return
	_spawn()
	if Combat.current != null:
		Combat.current.enemies.append(self)


func _exit_tree() -> void:
	if Combat.current != null:
		Combat.current.enemies.erase(self)


## Statuses on it: id → its state (T2.3 gives them effects).
var statuses: Dictionary = {}


func add_status(id: StringName) -> void:
	statuses[id] = statuses.get(id, {})


func alive() -> bool:
	return dead <= 0.0


func die() -> void:
	dead = def.respawn if def.respawn > 0.0 else INF
	visible = false


func _spawn() -> void:
	hp = def.hp
	position = home
	vel = Vector2.ZERO
	flash = 0.0
	wobble = 0.0
	dead = 0.0
	_t = randf() * 10.0
	visible = true


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or Combat.frozen() or def == null:
		return
	if dead > 0.0:
		dead -= delta
		if dead <= 0.0:
			_spawn()
		return
	_t += delta
	flash = maxf(0.0, flash - delta)
	wobble *= exp(-delta * 14.0)
	match def.brain:
		EnemyDef.Brain.HOVER:
			_hover(delta)
		EnemyDef.Brain.SWARM:
			_swarm(delta)
	if def.mass > 0.0:
		vel *= exp(-delta * 3.0)
		position += vel * delta
		var room: Room = Room.current(self)
		if room != null:
			position = room.solids.push_out(position, def.radius)
	queue_redraw()


## Drift round home on a looping path (a figure-eight when y's rate is twice x's).
func _hover(delta: float) -> void:
	var target: Vector2 = home + Vector2(sin(_t * def.hover_rate.x) * def.hover_size.x,
		sin(_t * def.hover_rate.y) * def.hover_size.y)
	vel += (target - position) * def.hover_pull * delta


## Seek the player when seen, else go home; buzz about; keep apart from the pack; cap the speed.
func _swarm(delta: float) -> void:
	var combat: Combat = Combat.current
	var to: Vector2 = combat.player.position - position
	var d: float = maxf(to.length(), 0.001)
	if d < def.sight:
		vel += to / d * def.speed * def.seek_push * delta
	else:
		var h: Vector2 = home - position
		if h.length() > 20.0:
			vel += h.normalized() * def.speed * 2.0 * delta
	vel += Vector2(randf() - 0.5, randf() - 0.5) * def.jitter * delta
	for o: Enemy in combat.enemies:
		if o == self or o.def != def or not o.alive():
			continue
		var away: Vector2 = position - o.position
		var od: float = away.length()
		if od > 0.0 and od < def.apart:
			vel += away / od * def.apart_push * delta
	var top: float = def.speed * def.speed_max
	if vel.length() > top:
		vel = vel.normalized() * top
	if def.touch_damage > 0.0:
		_touch_player(combat, to, d)


## Hurts the player on contact and bounces off.
func _touch_player(combat: Combat, to: Vector2, d: float) -> void:
	var pr: float = (combat.player.get_node("Shape").shape as CircleShape2D).radius
	if d > def.radius + pr + 2.0:
		return
	combat.hurt_player(to / d, def.touch_damage)
	vel = -to / d * (def.speed if def.speed > 0.0 else 200.0) * 1.6


func _draw() -> void:
	if def == null:
		return
	var r: float = def.radius
	var col: Color = Color.WHITE if flash > 0.0 else def.color
	var ink: Color = Color("#0b0a12")
	var t: float = Combat.current.t if Combat.current != null else 0.0
	draw_set_transform(Vector2(sin(t * 60.0) * wobble, 0.0))
	match def.brain:
		EnemyDef.Brain.STILL:  # dummy: an egg with target rings
			draw_set_transform(Vector2(sin(t * 60.0) * wobble, 0.0), 0.0, Vector2(0.8, 1.25))
			draw_circle(Vector2.ZERO, r, col)
			draw_circle(Vector2.ZERO, r, ink, false, 2.0)
			draw_set_transform(Vector2(sin(t * 60.0) * wobble, 0.0))
			var ring: Color = Color("#ff3f7f") if flash > 0.0 else ink
			draw_circle(Vector2.ZERO, r * 0.55, ring, false, 2.0)
			draw_circle(Vector2.ZERO, r * 0.25, ring, false, 2.0)
		EnemyDef.Brain.HOVER:  # drifter: a diamond
			var pts: PackedVector2Array = [Vector2(0, -r), Vector2(r * 0.8, 0), Vector2(0, r), Vector2(-r * 0.8, 0)]
			draw_colored_polygon(pts, col)
			pts.append(pts[0])
			draw_polyline(pts, ink, 2.0)
		EnemyDef.Brain.SWARM:  # swarmer: a dot with buzzing wings
			draw_circle(Vector2.ZERO, r, col)
			draw_circle(Vector2.ZERO, r, ink, false, 2.0)
			var f: float = sin(t * 80.0 + _t) * 3.0
			var wing: Color = Color(1, 1, 1, 0.6)
			draw_set_transform(Vector2(-2, -r - f * 0.3), 0.4, Vector2(1.0, 0.5))
			draw_circle(Vector2.ZERO, 3.0, wing)
			draw_set_transform(Vector2(2, -r + f * 0.3), -0.4, Vector2(1.0, 0.5))
			draw_circle(Vector2.ZERO, 3.0, wing)
	draw_set_transform(Vector2.ZERO)
	if hp < def.hp:  # health bar once it's been hurt
		var w: float = maxf(24.0, r * 2.0)
		draw_rect(Rect2(-w / 2.0, -r - 14.0, w, 4.5), Color(0.043, 0.04, 0.07, 0.8))
		draw_rect(Rect2(-w / 2.0, -r - 14.0, w * maxf(0.0, hp) / def.hp, 4.5), def.color)
