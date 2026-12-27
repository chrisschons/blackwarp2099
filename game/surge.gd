class_name Surge
extends Node
## Surge: a few seconds of being completely juiced (docs/design/attacks.md; never built in the JS).
## A meter (`Run.surge`, 0 to 1) fills from kills, ink and close-range hits; at full, `surge` starts
## it: Tune.surge_time seconds (longer with the surge_time relic stat), then a hard stop and an empty
## meter. While surging (`Run.surging`): weapons fire their surge numbers (or ×Tune.surge_fire_rate),
## specials always release at full charge, the no-proc-chain rule is lifted, and the screen flips to
## an ink wash. A surge pickup starts one at once. Combat makes one if the room has none.
## With Tune.super_attacks on and a bomb or drill held, the same meter and button fire a super attack
## instead (SuperRecipe, SuperAttack; plans/super-attacks.md).

const CLOSE: float = 120.0  ## a hit from within this counts as close range

var time_left: float = 0.0
var _length: float = 0.0
var _layer: CanvasLayer
var _wash: ColorRect
var _look: float = 0.0  ## the ink wash, fading in and out
var _was_ready: bool = false
var _flash: float = 0.0  ## a super's flash of the wash, seconds left
var _super: SuperAttack


func _ready() -> void:
	Events.kill.connect(func(s: HitSource, _e: Enemy) -> void:
		if s == null or not s.from_super:  # (a super doesn't pay for the next one)
			fill(Tune.surge_fill_kill))
	Events.hit.connect(_on_hit)
	_layer = CanvasLayer.new()
	_layer.layer = 3  # over the world and the halftone, under the HUD
	_wash = ColorRect.new()
	_wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = load("res://fx/surge.gdshader")
	_wash.material = m
	_wash.visible = false
	_layer.add_child(_wash)
	add_child(_layer)


func _on_hit(source: HitSource, target: Enemy, info: Dictionary) -> void:
	if info.get("status", false) or (source != null and (source.from_relic or source.from_super)):
		return
	var p: Player = Combat.current.player if Combat.current != null else null
	if p != null and p.position.distance_to(target.position) < CLOSE + target.def.radius:
		fill(Tune.surge_fill_close_hit)


## Add to the meter (× the surge_fill relic stat). Nothing fills it while surging.
func fill(amount: float) -> void:
	if Run.surging:
		return
	Run.surge = minf(1.0, Run.surge + amount * (1.0 + Run.stat(&"surge_fill")))


func ready() -> bool:
	return Run.surge >= 1.0 and not Run.surging


## The surge button at a full meter: the super your summons make, else a Surge.
func fire() -> void:
	var recipe: SuperRecipe = SuperRecipe.held()
	if recipe == null:
		start()
		return
	if Area.peaceful(Combat.current):  # stowed, like the weapons; the meter keeps
		return
	if _super == null or not is_instance_valid(_super):
		_super = SuperAttack.new()
		_super.name = "SuperAttack"
		Combat.current.get_parent().add_child(_super)
	Run.surge = 0.0
	Combat.current.stop = maxf(Combat.current.stop, Tune.super_freeze)
	Combat.current.add_shake(6.0)
	_flash = Tune.super_flash
	_look = 1.0
	_super.fire(recipe)
	Events.super_fired.emit(recipe)


## A surge pickup: fills the super's meter, so you choose the moment; without a super, a Surge at once.
func collect() -> void:
	if SuperRecipe.held() == null:
		start()
	else:
		Run.surge = 1.0


## Start a Surge (from the meter, or at once from a pickup).
func start() -> void:
	if Run.surging:
		return
	_length = Tune.surge_time * (1.0 + Run.stat(&"surge_time"))
	time_left = _length
	Run.surging = true
	Run.surge = 1.0
	Combat.current.add_shake(6.0)
	Events.surge_start.emit()


func _physics_process(delta: float) -> void:
	var p: Player = Combat.current.player if Combat.current != null else null
	if p != null and not p.dead and Input.is_action_just_pressed("surge") and ready():
		fire()
	if ready() and not _was_ready:
		Events.surge_ready.emit()
	_was_ready = ready()
	if Run.surging and not Combat.frozen():
		time_left -= delta
		Run.surge = maxf(0.0, time_left / maxf(0.01, _length))  # the meter drains as it runs
		if time_left <= 0.0:  # hard stop
			Run.surging = false
			Run.surge = 0.0
			Events.surge_end.emit()
	_flash = maxf(0.0, _flash - delta)
	_look = move_toward(_look, 1.0 if Run.surging or _flash > 0.0 else 0.0, delta * 4.0)
	_wash.visible = _look > 0.0
	(_wash.material as ShaderMaterial).set_shader_parameter(&"amount", _look)


func _exit_tree() -> void:
	if Run.surging:  # leaving the room mid-Surge ends it
		Run.surging = false
		Run.surge = 0.0
