class_name TalkBox
extends Control
## The talk box (port of ui/dialog.js): placeholder portraits of you and whoever you're talking to,
## each on the side of the screen they stood on; their name and one line at a time in a box at the
## bottom. advance() shows the next line (past the last, it closes). Areas opens it, feeds it
## confirm / Use (advance) and back (close), and holds the world still while it's open.

signal closed

const INK: Color = Color("#0b0a12")
const CREAM: Color = Color("#ece4d0")
const PINK: Color = Color("#ff3f7f")
const PLAYER: Dictionary = { "name": "You", "color": Color("#35e0c0"), "build": "human" }
## Portrait shapes (viewBox 200×300 or 280×300, facing right; mirrored on the right).
const BUILDS: Dictionary = {
	"human": { "w": 200.0, "h": 300.0,
		"body": [52,300, 46,196, 54,134, 78,108, 104,99, 138,103, 160,124, 168,192, 158,300],
		"arm": [150,140, 172,150, 182,230, 166,300, 150,300, 156,230],
		"head": [92,24, 118,14, 140,24, 148,48, 144,74, 132,92, 112,98, 96,90, 86,66, 84,42],
		"face": [126,40, 146,46, 146,70, 134,90, 122,88, 128,64] },
	"big": { "w": 280.0, "h": 300.0,
		"body": [14,300, 6,186, 22,112, 66,84, 128,74, 196,82, 240,110, 256,190, 242,300],
		"arm": [226,120, 262,140, 276,236, 256,300, 232,300, 240,226],
		"head": [126,30, 150,20, 172,28, 180,50, 176,70, 162,82, 140,84, 126,74, 120,52],
		"face": [160,40, 180,46, 180,66, 168,80, 158,76, 162,58] },
}

var who: Dictionary = {}
var line: int = 0
var npc_side: StringName = &"right"
var _shown: float = 0.0  ## 0 to 1: the open animation


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func is_open() -> bool:
	return not who.is_empty()


## who: { name, color, lines, build }. side: where they stand ("left" or "right" of you).
func start(talker: Dictionary, side: StringName) -> void:
	who = talker
	line = 0
	npc_side = side
	_shown = 0.0
	visible = true
	Sfx.play(&"talk")
	queue_redraw()


func advance() -> void:
	line += 1
	if line >= (who.lines as PackedStringArray).size():
		close()
	else:
		Sfx.play(&"talk")
	queue_redraw()


func close() -> void:
	who = {}
	visible = false
	closed.emit()


func _process(delta: float) -> void:
	if not is_open():
		return
	_shown = minf(1.0, _shown + delta / 0.18)
	queue_redraw()


func _draw() -> void:
	if not is_open():
		return
	var vp: Vector2 = size
	var k: float = _shown
	var player_side: StringName = &"left" if npc_side == &"right" else &"right"
	_portrait(PLAYER, player_side, vp, k, 0.7)  # the player listens: a little dimmer
	_portrait(who, npc_side, vp, k, 1.0)
	# The box: bottom centre, 520 wide, a pink shadow on the speaker's side.
	var font: Font = ThemeDB.fallback_font
	var w: float = minf(520.0, vp.x - 40.0)
	var text: String = (who.lines as PackedStringArray)[line]
	var lines_h: float = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w - 32.0, 17).y
	var h: float = 22.0 + 18.0 + lines_h + 22.0
	var box: Rect2 = Rect2((vp.x - w) / 2.0, vp.y - 28.0 - h + (1.0 - k) * 12.0, w, h)
	var a: float = k
	var shadow: Vector2 = Vector2(-4 if npc_side == &"left" else 4, 4)
	draw_rect(Rect2(box.position + shadow, box.size), Color(PINK, a))
	draw_rect(box, Color(INK, a))  # (opaque, so the shadow only shows outside it)
	draw_rect(box, Color(CREAM, a), false, 2.0)
	var name_align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT if npc_side == &"left" else HORIZONTAL_ALIGNMENT_RIGHT
	draw_string(font, box.position + Vector2(16, 26), String(who.name).to_upper(), name_align, w - 32.0, 12,
		Color(who.color as Color, a))
	draw_multiline_string(font, box.position + Vector2(16, 50), text, HORIZONTAL_ALIGNMENT_LEFT, w - 32.0, 17, -1,
		Color(CREAM, a))
	draw_string(font, box.position + Vector2(16, h - 10), "▸", HORIZONTAL_ALIGNMENT_RIGHT, w - 32.0, 12,
		Color(Color("#9a92ae"), a))


func _portrait(p: Dictionary, side: StringName, vp: Vector2, k: float, bright: float) -> void:
	var b: Dictionary = BUILDS.get(String(p.get("build", "human")), BUILDS.human)
	var hgt: float = vp.y * (0.62 if String(p.get("build", "")) == "big" else 0.46)
	var s: float = hgt / float(b.h)
	var w: float = float(b.w) * s
	var slide: float = (1.0 - k) * 40.0
	var x0: float = vp.x * 0.02 - slide if side == &"left" else vp.x * 0.98 - w + slide
	var flip: bool = side == &"right"
	var col: Color = (p.color as Color) * Color(bright, bright, bright, 1.0)
	col.a = k
	var shape: Callable = func(pts: Array) -> PackedVector2Array:
		var out: PackedVector2Array = []
		for i: int in range(0, pts.size(), 2):
			var x: float = float(pts[i])
			if flip:
				x = float(b.w) - x
			out.append(Vector2(x0 + x * s, vp.y - hgt + float(pts[i + 1]) * s))
		return out
	for part: String in ["body", "head"]:  # a dark outline round each, then the fill
		var poly: PackedVector2Array = shape.call(b[part])
		var closed_poly: PackedVector2Array = poly.duplicate()
		closed_poly.append(poly[0])
		draw_polyline(closed_poly, Color(INK, k), 6.0, true)
		draw_colored_polygon(poly, col)
	draw_colored_polygon(shape.call(b.arm), Color(0, 0, 0, 0.22 * k))
	draw_colored_polygon(shape.call(b.face), Color(1, 1, 1, 0.18 * k))
