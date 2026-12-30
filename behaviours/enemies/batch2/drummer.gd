@tool
class_name DrummerBrain
extends BossBrain
## The Loud. An octopus behind a flying drum kit. It counts in with its sticks, then plays a bar, and every drum does something: the kick rings out low and slow, the snare
## throws a fan, the toms lob, the crash hisses all round. Each drum lights up just before it's hit, so you can read the bar coming.

@export var fan_shot: ProjectileDef
@export var lob: ProjectileDef
@export_range(0, 2000, 10, "suffix:px") var above: float = 220.0
@export_range(0.05, 2, 0.01, "suffix:s") var beat: float = 0.24
## One bar: k kick, s snare, t tom, c crash, . nothing.
@export var bars: PackedStringArray = ["k.s.k.s.", "kks.kkst", "k.stk.sc", "tttsk.sc", "ksksttcc"]


func attacks() -> Array[StringName]:
	return [&"count"]


func begin(e: Enemy, _combat: Combat, _attack: StringName) -> void:
	e.state.n = 0
	e.state.bar = bars[int(e.state.turn) % bars.size()]
	go(e, &"count", beat * 4.0)


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	glide(e, combat.player.position + Vector2(sin(e.clock * 0.7) * 330.0, -above), delta, 1.0, 1.6)


func always(e: Enemy, _combat: Combat, delta: float) -> void:
	for k: String in ["k", "s", "t", "c"]:
		e.state["hit_" + k] = move_toward(float(e.state.get("hit_" + k, 0.0)), 0.0, delta * 4.0)


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	idle(e, combat, delta * 0.5)
	var step: float = beat * (0.8 if angry(e) else 1.0)
	if mode == &"count":
		e.tell = 0.5
		if e.state.t <= 0.0:
			e.tell = 0.0
			e.state.next = 0.0
			go(e, &"play", 60.0)
		elif fmod(e.state.t, beat) + delta >= beat:
			Sfx.play(&"block", e.position)
		return
	e.state.next -= delta
	if e.state.next > 0.0:
		return
	e.state.next += step
	var bar: String = e.state.bar
	var n: int = e.state.n
	if n >= bar.length() * (2 if angry(e) else 1):
		rest(e)
		return
	e.state.n = n + 1
	_hit(e, combat, bar[n % bar.length()])


## The drum about to be hit (for lighting it up).
func next_drum(e: Enemy) -> String:
	if e.state.get("mode", &"") != &"play":
		return (e.state.get("bar", ".") as String)[0] if e.state.get("mode", &"") == &"count" else "."
	var bar: String = e.state.bar
	return bar[int(e.state.n) % bar.length()]


func _hit(e: Enemy, combat: Combat, drum: String) -> void:
	var to: Vector2 = combat.player.position - e.position
	if drum == ".":
		return
	e.state["hit_" + drum] = 1.0
	match drum:
		"k":
			SonicWave.sing(e, e.position + Vector2(0, e.def.radius * 0.6), PI / 2.0, 1.25, 330.0, 820.0, Color("#7a5cff"), { "r": e.def.radius, "lines": 4, "thick": 10.0, "pitch": 6.0, "holes": PackedFloat32Array([to.angle() + (0.5 if int(e.state.n) % 2 == 0 else -0.5)]), "hole": 0.5 })
			combat.add_shake(3.0)
			Sfx.play(&"beast_shockwave", e.position)
		"s":
			FoeKit.fan(e, fan_shot, 7, 1.1, 430.0, to.normalized(), to.normalized() * e.def.radius)
		"t":
			for i: int in 2:
				var time: float = 0.9 + 0.2 * i
				e.shoot(lob, Vector2(to.x / time, to.y / time - 0.5 * lob.gravity * time))
		"c":
			SonicWave.sing(e, e.position, 0.0, PI, 460.0, 520.0, Color("#ffd447"), { "r": e.def.radius, "lines": 5, "thick": 4.0, "pitch": 34.0, "wobble": 9.0 })
			Sfx.play(&"ice_shatter", e.position)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var next: String = next_drum(e)
	var at: Dictionary = { "k": Vector2(0, 0.75) * r, "s": Vector2(-0.95, 0.1) * r, "t": Vector2(0.95, 0.05) * r, "c": Vector2(1.55, -0.85) * r }
	for i: int in 4:  # arms at the back
		var a: float = PI / 2.0 + (i - 1.5) * 0.7
		var arm: PackedVector2Array = [Vector2(0, -0.2) * r]
		for j: int in range(1, 6):
			arm.append(Vector2(0, -0.2) * r + Vector2.from_angle(a + 0.25 * sin(t * 3.0 + i - j * 0.6)) * r * 0.42 * j)
		FoeKit.limb(e, arm, r * 0.18, r * 0.06, col.darkened(0.25))
	var bob: float = 0.05 * r * sin(t * 8.0)
	FoeKit.poly(e, FoeArt.put([Vector2(-0.6, 0.2), Vector2(-0.85, -0.7), Vector2(-0.55, -1.45), Vector2(0, -1.7), Vector2(0.55, -1.45), Vector2(0.85, -0.7), Vector2(0.6, 0.2)], Vector2(0, bob), 0.05 * sin(t * 4.0), r), FoeKit.blink(col, e.tell * 0.5), 5.0)
	var look: Vector2 = Combat.current.player.position - e.position
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(e, Vector2(s * 0.34, -0.75) * r + Vector2(0, bob), r * 0.25, look)
	e.draw_line(Vector2(-0.75, -1.15) * r + Vector2(0, bob), Vector2(0.75, -1.15) * r + Vector2(0, bob), Color("#ff4f5e"), 12.0)  # a sweatband
	e.draw_line(at.c, at.c + Vector2(-0.35, 1.4) * r, FoeKit.INK, 7.0)
	e.draw_set_transform(at.c, 0.25 + 0.3 * sin(t * 40.0) * float(e.state.get("hit_c", 0.0)), Vector2(1.0, 0.24))
	FoeKit.disc(e, Vector2.ZERO, r * 0.62, Color("#f2c23e").lerp(Color.WHITE, maxf(float(e.state.get("hit_c", 0.0)), 0.6 if next == "c" else 0.0)), 8.0)
	e.draw_set_transform(Vector2.ZERO)
	for k: String in ["s", "t"]:
		var hit: float = e.state.get("hit_" + k, 0.0)
		var p: Vector2 = (at[k] as Vector2) + Vector2(0, 7.0 * hit)
		FoeArt.box(e, p + Vector2(0, 0.24) * r, Vector2(0.44, 0.24) * r, Color("#ff3f6e"), 0.0, 4.0)
		e.draw_set_transform(p, 0.0, Vector2(1.0, 0.32))
		FoeKit.disc(e, Vector2.ZERO, r * 0.46, FoeKit.CREAM.lerp(Color("#ffd447"), 1.0 if next == k else 0.0).lerp(Color.WHITE, hit), 6.0)
		e.draw_set_transform(Vector2.ZERO)
	var boom: float = e.state.get("hit_k", 0.0)
	FoeKit.disc(e, at.k, r * (0.68 + 0.07 * boom), Color("#ff3f6e"), 6.0)
	FoeKit.disc(e, at.k, r * (0.56 + 0.07 * boom), FoeKit.CREAM.lerp(Color("#ffd447"), 1.0 if next == "k" else 0.0), 4.0)
	FoeArt.note(e, at.k + Vector2(-0.12, 0.22) * r, r * 0.3, FoeKit.INK)
	for s: float in [-1.0, 1.0]:  # the two playing arms, sticks to whatever's being hit
		var home: Vector2 = Vector2(s * 0.95, -0.45) * r
		var drum: String = "s" if s < 0.0 else ("c" if float(e.state.get("hit_c", 0.0)) > 0.1 or next == "c" else "t")
		var hit: float = e.state.get("hit_" + drum, 0.0)
		var hand: Vector2 = home.lerp((at[drum] as Vector2) + Vector2(0, -0.35) * r, clampf(hit * 1.5, 0.0, 1.0))
		if e.state.get("mode", &"") == &"count":
			hand = Vector2(s * (0.25 + 0.3 * absf(cos(t * PI / beat))), -1.9) * r
		FoeKit.limb(e, [Vector2(s * 0.55, -0.25) * r, Vector2(s * 1.15, -0.1) * r, hand], r * 0.2, r * 0.12, col)
		var tip: Vector2 = hand + (Vector2(s * 0.1, -0.7) if hit < 0.3 else Vector2(s * 0.15, 0.35)) * r
		e.draw_line(hand, tip, FoeKit.INK, 9.0)
		e.draw_line(hand, tip, Color("#e8c890"), 5.0)
	return true
