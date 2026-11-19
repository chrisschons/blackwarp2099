class_name Combat
extends Node
## Damage and the feedback that makes it feel good: hit flash, knockback, ink, shake, hitstop
## (port of theblackwarp game/combat.js). One per room; reach it with Combat.current.
## Keep it above the player, enemies and bullets in the tree so it ticks first.

static var current: Combat

@export var player: Player
@export var bullets: Bullets
@export var fx: Fx

## Screen shake in world units. Decays 40 per second.
var shake: float = 0.0
## Hitstop seconds left. While > 0, the player, enemies and bullets hold; effects keep going.
var stop: float = 0.0
## Seconds since the room started (for wobble and wing flaps).
var t: float = 0.0
var enemies: Array[Enemy] = []


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _physics_process(delta: float) -> void:
	t += delta
	shake = maxf(0.0, shake - delta * 40.0)
	stop = maxf(0.0, stop - delta)


## True while hitstop holds everything.
static func frozen() -> bool:
	return current != null and current.stop > 0.0


## Hurt an enemy. n: hit direction (unit). quiet: no ink burst.
func damage_enemy(e: Enemy, dmg: float, n: Vector2, knock: float, hit_shake: float = 0.0,
		hitstop: float = 0.0, quiet: bool = false) -> void:
	if not e.alive():
		return
	e.hp -= dmg
	e.flash = 0.07
	if knock > 0.0:
		if e.def.mass > 0.0:
			e.vel += n * knock / e.def.mass
		else:
			e.wobble = minf(8.0, e.wobble + knock / 40.0)
	if not quiet:
		fx.ink(e.position - n * e.def.radius * 0.5, n, e.def.color, 3 + roundi(dmg))
	shake += hit_shake * Tune.shake
	if hitstop > 0.0:
		stop = maxf(stop, hitstop * Tune.hitstop)
	if e.hp <= 0.0:
		_kill(e, n)


func _kill(e: Enemy, n: Vector2) -> void:
	e.die()
	fx.ink(e.position, n, e.def.color, 16, 1.6)
	fx.ink(e.position, n, Fx.INK, 10, 1.3)
	shake += 5.0 * Tune.shake


## The player gets hit: knocked back, a second of blinking invulnerability. (No health yet.)
func hurt_player(n: Vector2) -> void:
	if player.hurt > 0.0:
		return
	player.hurt = 1.0
	player.position += n * 26.0
	shake += 9.0 * Tune.shake
	fx.ink(player.position, n, Color("#35e0c0"), 10, 1.2)


func nearest_enemy(p: Vector2, max_d: float = INF) -> Enemy:
	var best: Enemy = null
	for e: Enemy in enemies:
		if not e.alive():
			continue
		var d: float = p.distance_to(e.position) - e.def.radius
		if d < max_d:
			max_d = d
			best = e
	return best
