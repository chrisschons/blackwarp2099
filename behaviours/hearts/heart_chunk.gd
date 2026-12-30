class_name HeartChunk
extends RigidBody2D
## A loose piece in a heart's chamber: a real physics body that falls whichever way gravity pulls. Shots push and
## break it, a Beast attack knocks it flying. An `ore` one glows, can't be shot apart, and is for punching into
## something (`ore_punched`).

const LAYER: int = 2  ## its own layer: it bumps into terrain, the player, others and the heart; nothing else minds it
const HEART_LAYER: int = 4
const LIFE: float = 17.0
const ORE_LIFE: float = 26.0
const PUNCHED: float = 950.0
const ORE: Color = Color("#ffd977")

## Someone punched it: which way.
signal ore_punched(dir: Vector2)

var size: float = 14.0
var kind: HeartJunk.Kind = HeartJunk.Kind.ROCK
var color: Color = Color("#8a8791")
var ore: bool = false
## Flying by itself (an ore on its way): gravity leaves it alone.
var thrown: bool = false
var age: float = 0.0
var hit: Hit
var _art: Node2D
var _shape: PackedVector2Array = []


## What weapons hit: an Enemy that isn't one. It goes where the chunk goes.
class Hit extends Breakable:
	var chunk: HeartChunk

	func _physics_process(delta: float) -> void:
		if not alive() or not is_instance_valid(chunk):
			return
		position = chunk.position
		statuses.clear()
		if flash > 0.0:
			flash -= delta
			if flash <= 0.0:
				chunk._art.queue_redraw()
		if vel != Vector2.ZERO:  # (what knocked it)
			chunk.linear_velocity += vel
			vel = Vector2.ZERO

	func smash(n: Vector2, _source: HitSource) -> void:
		dead = INF
		chunk.shatter(n)

	func die() -> void:
		dead = INF
		chunk.shatter(Vector2.UP)

	func _draw() -> void:
		pass


class HitBrain extends EnemyBrain:
	func guard(e: Enemy, dmg: float, n: Vector2, source: HitSource, _status: bool) -> float:
		var c: HeartChunk = (e as Hit).chunk
		if source != null and source.breaks_shields:
			c.punched(n)
			return 0.0
		c._art.queue_redraw()
		if c.ore:
			c.linear_velocity += n * 40.0
			return 0.0
		return dmg


func _ready() -> void:
	gravity_scale = 0.0  # (the area's pull instead)
	mass = maxf(0.2, pow(size / 20.0, 2.0))
	linear_damp = 0.3
	angular_damp = 0.4
	can_sleep = false
	collision_layer = LAYER
	collision_mask = 1 | LAYER | HEART_LAYER
	var feel: PhysicsMaterial = PhysicsMaterial.new()
	feel.bounce = 0.32
	feel.friction = 0.5
	physics_material_override = feel
	var c: CollisionShape2D = CollisionShape2D.new()
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = size
	c.shape = circle
	add_child(c)
	z_index = -2
	_shape = outline_of(kind, size)
	_art = Node2D.new()
	_art.draw.connect(_paint)
	add_child(_art)
	hit = Hit.new()
	hit.chunk = self
	hit.def = EnemyDef.new()
	hit.def.name = "Debris"
	hit.def.radius = size + 4.0
	hit.def.hp = 1.0 + size * 0.22
	hit.def.mass = mass
	hit.def.color = color
	hit.def.brain = HitBrain.new()
	hit.position = position
	get_parent().add_child(hit)


func _exit_tree() -> void:
	if is_instance_valid(hit):
		hit.queue_free()


func _physics_process(delta: float) -> void:
	age += delta
	var left: float = (ORE_LIFE if ore else LIFE) - age
	if left < 0.5:
		_art.scale = Vector2.ONE * maxf(0.05, left * 2.0)
	if left <= 0.0:
		queue_free()
		return
	if ore:
		_art.queue_redraw()
	if not thrown:
		apply_central_force(Area.pull_at(Area.NORMAL_GRAVITY * 0.6, position) * mass)


func punched(n: Vector2) -> void:
	var dir: Vector2 = n.normalized() if n.length() > 0.01 else Vector2.RIGHT
	linear_velocity = dir * PUNCHED
	angular_velocity = randf_range(-12.0, 12.0)
	var combat: Combat = Combat.current
	combat.fx.sparks(position, ORE if ore else color.lightened(0.4), 8, 1.1)
	combat.add_shake(2.0)
	Sfx.play(&"mace_hit", position, randf_range(1.0, 1.2), -4.0)
	if ore:
		ore_punched.emit(dir)


func shatter(n: Vector2) -> void:
	if is_queued_for_deletion():
		return
	Combat.current.fx.ink(position, n, color, 5 + int(size * 0.2), 0.9)
	Combat.current.fx.sparks(position, color.lightened(0.4), 4, 0.7)
	queue_free()


static func outline_of(k: HeartJunk.Kind, r: float) -> PackedVector2Array:
	var pts: PackedVector2Array = []
	match k:
		HeartJunk.Kind.GEAR:
			for i: int in 32:
				pts.append(Vector2.from_angle(TAU * i / 32.0) * r * (1.12 if i % 4 < 2 else 0.84))
		HeartJunk.Kind.BOLT:
			pts = [Vector2(-1, -0.6), Vector2(-0.45, -0.6), Vector2(-0.45, -0.3), Vector2(1, -0.3), Vector2(1, 0.3),
				Vector2(-0.45, 0.3), Vector2(-0.45, 0.6), Vector2(-1, 0.6)]
			pts = Transform2D(0.0, Vector2.ONE * r * 1.1, 0.0, Vector2.ZERO) * pts
		HeartJunk.Kind.SHARD:
			var n: int = 5
			for i: int in n:
				pts.append(Vector2.from_angle(TAU * i / n) * r * (randf_range(1.1, 1.35) if i % 2 == 0 else randf_range(0.5, 0.75)))
		HeartJunk.Kind.BONE:
			pts = [Vector2(-0.8, -0.2), Vector2(-1.0, -0.5), Vector2(-1.25, -0.3), Vector2(-1.15, 0), Vector2(-1.25, 0.3),
				Vector2(-1.0, 0.5), Vector2(-0.8, 0.2), Vector2(0.8, 0.2), Vector2(1.0, 0.5), Vector2(1.25, 0.3),
				Vector2(1.15, 0), Vector2(1.25, -0.3), Vector2(1.0, -0.5), Vector2(0.8, -0.2)]
			pts = Transform2D(0.0, Vector2.ONE * r, 0.0, Vector2.ZERO) * pts
		HeartJunk.Kind.NOTE:
			pts = [Vector2(-0.9, 0.55), Vector2(-0.45, 0.25), Vector2(0.05, 0.3), Vector2(0.05, -1.1), Vector2(0.95, -0.7),
				Vector2(0.95, -0.35), Vector2(0.25, -0.65), Vector2(0.25, 0.65), Vector2(-0.2, 0.95), Vector2(-0.75, 0.95)]
			pts = Transform2D(0.0, Vector2.ONE * r, 0.0, Vector2.ZERO) * pts
		_:
			for i: int in 8:
				pts.append(Vector2.from_angle(TAU * i / 8.0) * r * randf_range(0.82, 1.14))
	return pts


func _paint() -> void:
	var white: bool = is_instance_valid(hit) and hit.flash > 0.0
	var c: Color = Color.WHITE if white else color
	if ore:
		var k: float = 0.5 + 0.5 * sin(age * 7.0)
		_art.draw_circle(Vector2.ZERO, size * (1.5 + 0.2 * k), Color(ORE, 0.22 + 0.12 * k))
		c = ORE.lerp(Color.WHITE, 0.5 * k)
	_art.draw_colored_polygon(_shape, c)
	var line: PackedVector2Array = _shape.duplicate()
	line.append(line[0])
	line.append(line[1])
	_art.draw_polyline(line, Fx.INK, 3.0)
	match kind:
		HeartJunk.Kind.GEAR:
			_art.draw_circle(Vector2.ZERO, size * 0.36, Fx.INK)
		HeartJunk.Kind.EMBER:
			_art.draw_circle(Vector2.ZERO, size * 0.5, Color("#ff8a33"))
			_art.draw_circle(Vector2.ZERO, size * 0.25, Color("#ffe9a8"))
		HeartJunk.Kind.ROCK:
			_art.draw_line(Vector2(-size * 0.4, -size * 0.35), Vector2(size * 0.15, -size * 0.1), Color(Fx.INK, 0.5), 2.5)
