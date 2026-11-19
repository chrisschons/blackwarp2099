extends Node2D
## Faint lines along the path each of the weapon's projectiles will take (the playground).
## Straight shots also show their jitter as two fainter lines. Lobbed specials show the middle
## throw of a volley. Ignores walls and bounces.

const STEP: float = 1.0 / 60.0
const MAX_TIME: float = 1.5

var weapon: WeaponDef
var player: Player


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if weapon == null or player == null:
		return
	var face: float = player.face
	var at: Vector2 = player.position + Vector2(weapon.from.x * face, weapon.from.y)
	var lobbed: bool = weapon.slot == WeaponDef.Slot.SPECIAL
	for p: ProjectileDef in weapon.on_fire:
		var v: Vector2
		if lobbed:
			v = Vector2(face * p.speed, -p.lift)
		else:
			v = Vector2(face * p.speed * Combat.bullet_speed(), 0.0)
		var c: Color = p.color
		c.a = 0.35
		_path(at, v, p, c)
		if not lobbed and p.jitter > 0.0:
			c.a = 0.15
			_path(at, v.rotated(p.jitter), p, c)
			_path(at, v.rotated(-p.jitter), p, c)


func _path(at: Vector2, v: Vector2, p: ProjectileDef, color: Color) -> void:
	var t_max: float = p.life if p.life > 0.0 else MAX_TIME
	var pts: PackedVector2Array = [at]
	var t: float = 0.0
	while t < minf(t_max, MAX_TIME):
		v.y += p.gravity * STEP
		at += v * STEP
		pts.append(at)
		t += STEP
	if pts.size() > 1:
		draw_polyline(pts, color, 1.5)
