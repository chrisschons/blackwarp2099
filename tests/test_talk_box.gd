extends GdUnitTestSuite
## The talk screen (ui/talk_box.gd): where the NPC's drawing lands for each alignment at 1280×720
## (and wider), and that the open animation ends at scale 1 and alpha 1.

const VIEW: Vector2 = Vector2(1280, 720)
const TEX: Vector2 = Vector2(2405, 2160)  # npc-merchant.png's size

var box: TalkBox


func before_test() -> void:
	box = TalkBox.new()
	add_child(box)
	box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	box.position = Vector2.ZERO
	box.size = VIEW


func after_test() -> void:
	box.free()


func _tex() -> Texture2D:
	var img: Image = Image.create(int(TEX.x), int(TEX.y), false, Image.FORMAT_RGBA8)
	return ImageTexture.create_from_image(img)


func test_portrait_rect_per_alignment() -> void:
	var w: float = 720.0 * TEX.x / TEX.y
	var c: Rect2 = TalkBox.portrait_rect(TEX, VIEW, "center")
	assert_float(c.size.y).is_equal_approx(720.0, 0.01)
	assert_float(c.size.x).is_equal_approx(w, 0.01)
	assert_float(c.position.x).is_equal_approx((1280.0 - w) / 2.0, 0.01)
	assert_float(c.end.y).is_equal_approx(720.0, 0.01)
	var l: Rect2 = TalkBox.portrait_rect(TEX, VIEW, "bottom_left")
	assert_float(l.position.x).is_equal(0.0)
	assert_float(l.end.y).is_equal_approx(720.0, 0.01)
	var r: Rect2 = TalkBox.portrait_rect(TEX, VIEW, "bottom_right")
	assert_float(r.end.x).is_equal_approx(1280.0, 0.01)
	assert_float(r.end.y).is_equal_approx(720.0, 0.01)
	# A wider window (aspect expand): same height, right edge still on the right.
	var wide: Rect2 = TalkBox.portrait_rect(TEX, Vector2(1680, 720), "bottom_right")
	assert_float(wide.end.x).is_equal_approx(1680.0, 0.01)
	assert_float(wide.size.y).is_equal_approx(720.0, 0.01)
	# portrait_scale: half height, bottom still on the bottom.
	var half: Rect2 = TalkBox.portrait_rect(TEX, VIEW, "center", 0.5)
	assert_float(half.size.y).is_equal_approx(360.0, 0.01)
	assert_float(half.end.y).is_equal_approx(720.0, 0.01)


func test_pivot_is_the_anchor() -> void:
	var s: Vector2 = Vector2(800, 720)
	assert_vector(TalkBox.portrait_pivot(s, "center")).is_equal(Vector2(400, 720))
	assert_vector(TalkBox.portrait_pivot(s, "bottom_left")).is_equal(Vector2(0, 720))
	assert_vector(TalkBox.portrait_pivot(s, "bottom_right")).is_equal(Vector2(800, 720))


func test_open_animation_settles() -> void:
	var at0: Dictionary = TalkBox.open_look(0.0)
	assert_float(at0.scale).is_equal_approx(TalkBox.OPEN_SCALE, 0.001)
	assert_float(at0.alpha).is_equal(0.0)
	box.start({ "id": "t", "name": "T", "color": Color.WHITE, "lines": PackedStringArray(["a", "b"]),
		"portrait": _tex(), "portrait_align": "bottom_right" }, &"right")
	assert_float(box.portrait_scale_now()).is_equal_approx(TalkBox.OPEN_SCALE, 0.001)
	assert_float(box.alpha_now()).is_equal(0.0)
	for i: int in 30:
		box.step(1.0 / 60.0)
	assert_float(box.portrait_scale_now()).is_equal(1.0)
	assert_float(box.alpha_now()).is_equal(1.0)
	var r: Rect2 = box.portrait_rect_now()
	assert_float(r.end.x).is_equal_approx(1280.0, 0.01)
	assert_float(r.end.y).is_equal_approx(720.0, 0.01)
	box.close()


func test_no_portrait_does_not_crash() -> void:
	box.start({ "id": "t", "name": "T", "color": Color.WHITE, "lines": PackedStringArray(["a"]) }, &"left")
	box.step(1.0)
	assert_bool(box.is_open()).is_true()
	box.advance()
	assert_bool(box.is_open()).is_false()


func test_town_npcs_have_their_drawings() -> void:
	var town: Node = (load("res://areas/town.tscn") as PackedScene).instantiate()
	var want: Dictionary = { "merchant": "center", "heavy_momma": "bottom_left", "wanda": "bottom_right" }
	var got: Dictionary = {}
	for n: Node in town.get_node("Pieces").get_children():
		if n is Npc and want.has(String((n as Npc).id)):  # (the night watch, L4, has no drawing yet)
			var npc: Npc = n as Npc
			assert_object(npc.portrait).is_not_null()
			got[String(npc.id)] = npc.portrait_align
	town.free()
	assert_dict(got).is_equal(want)
