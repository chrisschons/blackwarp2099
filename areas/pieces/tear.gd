@tool
class_name Tear
extends Node2D
## A tear in reality (plans/oil-and-tears.md TR1): a wobbling blob whose edge breaks into halftone
## dots, a window onto the other side (fog, stars, sparkles) fixed to the screen. Drawn with
## fx/tear.gdshader over a rect `size` big centred on the node (make it as big as the blob may wander).
## open() / close() tween `open_amount` over `open_time`; the other side shifts a little as the camera
## moves (`parallax`). In the glow group: it skips the light (the brightest thing on screen at night).
## In debug builds, `debug_key` (T) opens and closes every tear.
## TR2: a halo bending what's behind toward it (`def.halo` > 0: fx/tear_halo.gdshader), motes leaking
## out while open (`def.leak_effect`, an AmbientEffect it carries), a hum by distance (`def.hum`),
## and hooks for other things (open_near: Black Ink rain later). On a front layer give it an
## Occluder (FADE or OUTLINE) with it as the target, like other front art.

signal opened
signal closed

const SHADER: Shader = preload("res://fx/tear.gdshader")
const SHADER_HALO: Shader = preload("res://fx/tear_halo.gdshader")
const GROUP: StringName = &"tear"
## 0 low, 1 medium, 2 high (all star layers); a settings menu can set it. Tears made after use it.
static var quality: int = 2
const DEFAULT_DEF: TearDef = preload("res://content/tears/warp.tres")

@export var def: TearDef:
	set(v):
		def = v
		_look()
@export var size: Vector2 = Vector2(320, 320):
	set(v):
		size = v
		_look()
## Open when it arrives (else it waits for open()).
@export var start_open: bool = true
## How far open it is now (0: gone, 1: the whole tear).
@export_range(0, 1, 0.01) var open_amount: float = 1.0:
	set(v):
		open_amount = clampf(v, 0.0, 1.0)
		if _mat != null:
			_mat.set_shader_parameter(&"open", open_amount)
		if _leak != null:
			_leak.rate_scale = open_amount
## Seconds to open or close.
@export_range(0, 10, 0.05, "suffix:s") var open_time: float = 1.6
## How much the other side shifts as the camera moves (screen heights per screen height moved).
@export_range(0, 1, 0.005) var parallax: float = 0.04
## In front of the player (a front layer): FADE or OUTLINE (Occluder); NONE: nothing.
@export var occlude: Occluder.Mode = Occluder.Mode.NONE
## Debug builds: this key opens and closes it (KEY_NONE: no key).
@export var debug_key: Key = KEY_T

var _mat: ShaderMaterial
var _drawer: Node2D
var _tween: Tween
var _target: float = 1.0  ## where it's opening or closing to
var _leak: AmbientEffect
var _humming: bool = false


func _enter_tree() -> void:
	add_to_group(AtmosphereDef.GLOW)
	add_to_group(GROUP)


func _exit_tree() -> void:
	if _humming:
		Sfx.hold(_hum_key(), D().hum, false)
		_humming = false


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_drawer = Node2D.new()
	_drawer.material = _mat
	_drawer.draw.connect(_draw_rect)
	add_child(_drawer, false, INTERNAL_MODE_FRONT)
	_look()
	if Engine.is_editor_hint():
		set_process(false)
		return
	if occlude == Occluder.Mode.FADE or occlude == Occluder.Mode.OUTLINE:
		var o: Occluder = Occluder.new()
		o.mode = occlude
		o.targets = [self]
		add_child(o, false, INTERNAL_MODE_BACK)
	elif occlude != Occluder.Mode.NONE:
		push_warning("Tear: occlude %s isn't supported (only FADE or OUTLINE)" % Occluder.Mode.keys()[occlude])
	if D().leak_effect != null:
		_leak = AmbientEffect.new()
		_leak.name = "Leak"
		_leak.effect = D().leak_effect
		_leak.cap = 80
		add_child(_leak, false, INTERNAL_MODE_BACK)
	open_amount = open_amount if start_open else 0.0
	_target = 1.0 if start_open else 0.0
	_follow_camera()


func _process(_delta: float) -> void:
	_follow_camera()
	_hum()


func _hum_key() -> String:
	return "tear:%d" % get_instance_id()


## The hum by the player's distance (the def's hum; none set: quiet).
func _hum() -> void:
	var d: TearDef = D()
	var gain: float = 0.0
	var c: Combat = Combat.current
	if d.hum != &"" and c != null and c.player != null:
		gain = d.hum_gain(c.player.global_position.distance_to(global_position), open_amount)
	if gain > 0.0:
		Sfx.hold(_hum_key(), d.hum, true)
		Sfx.hold_gain(_hum_key(), gain)
		_humming = true
	elif _humming:
		Sfx.hold(_hum_key(), d.hum, false)
		_humming = false


## How open the most open tear within `reach` px of global point `p` is (0: none). A hook for things
## that react to tears (Black Ink rain turning upward near one, later).
static func open_near(tree: SceneTree, p: Vector2, reach: float) -> float:
	var best: float = 0.0
	for n: Node in tree.get_nodes_in_group(GROUP):
		var t: Tear = n as Tear
		if t != null and t.global_position.distance_to(p) <= reach:
			best = maxf(best, t.open_amount)
	return best


func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not OS.is_debug_build() or debug_key == KEY_NONE:
		return
	var k: InputEventKey = event as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode == debug_key:
		toggle()


## The def in use.
func D() -> TearDef:
	return def if def != null else DEFAULT_DEF


func open() -> void:
	_tween_to(1.0)


func close() -> void:
	_tween_to(0.0)


func toggle() -> void:
	_tween_to(0.0 if is_opening() else 1.0)


## Open or opening.
func is_opening() -> bool:
	return _target >= 0.5


func _tween_to(to: float) -> void:
	if (to >= 0.5) != (_target >= 0.5):
		(opened if to >= 0.5 else closed).emit()
	_target = to
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if open_time <= 0.0 or not is_inside_tree():
		open_amount = to
		return
	_tween = create_tween()
	_tween.tween_property(self, ^"open_amount", to, open_time * absf(to - open_amount)) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## The other side's parallax offset for a camera centred on `cam` (world) with a view `view` high.
static func parallax_for(cam: Vector2, view: float, k: float) -> Vector2:
	return cam / maxf(view, 1.0) * k


func _follow_camera() -> void:
	var vp: Viewport = get_viewport()
	if vp == null or _mat == null:
		return
	var ct: Transform2D = vp.get_canvas_transform()
	var vs: Vector2 = vp.get_visible_rect().size
	var centre: Vector2 = ct.affine_inverse() * (vs * 0.5)
	var view: float = vs.y / maxf(ct.get_scale().y, 0.0001)
	_mat.set_shader_parameter(&"parallax_offset", parallax_for(centre, view, parallax))


## Where it draws, in its own space (Occlusion reads it for the occluder box).
func occlusion_rect() -> Rect2:
	return Rect2(-size * 0.5, size)


## The material it draws with (tests).
func tear_material() -> ShaderMaterial:
	return _mat


func _look() -> void:
	if _mat == null:
		return
	var want: Shader = SHADER_HALO if D().halo > 0.0 else SHADER
	if _mat.shader != want:
		_mat.shader = want
	D().apply(_mat, quality)
	_mat.set_shader_parameter(&"rect_size", size)
	_mat.set_shader_parameter(&"open", open_amount)
	_drawer.queue_redraw()


func _draw_rect() -> void:
	var r: Rect2 = Rect2(-size * 0.5, size)
	_drawer.draw_texture_rect(_white(), r, false)


static var _white_tex: ImageTexture


## A 1×1 white texture (so the rect has UVs 0..1).
static func _white() -> Texture2D:
	if _white_tex == null:
		var img: Image = Image.create(1, 1, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white_tex = ImageTexture.create_from_image(img)
	return _white_tex
