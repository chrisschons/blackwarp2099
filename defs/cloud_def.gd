@tool
class_name CloudDef
extends Resource
## A kind of cloud (plans/cloud-art.md): painted images, packed by tools/pack_cloud.py
## (img/clouds/README.md), drawn by Cloud (areas/pieces/cloud.gd) with fx/cloud.gdshader. No colour
## is baked in: white, tone and ink come from the States (day, sunset, night, blended by the look's
## cloud_sunset and cloud_night) × the area's look, so one image works at every hour.
##
## Painting rules: pure black lines, white, one flat grey (#c3c3c3) for tone, no gradients (the
## packer feathers the tone), transparent outside, the flat base at the bottom, any tail on one side
## (set art_tail), drawn about 3000–4000 px wide, tone shapes wider than 3 px.

## Which way a drawing's tail already points (Cloud flips it to trail downwind).
enum ArtTail { LEFT, RIGHT, NONE }

@export_group("Art")
## Packed images (img/clouds/): R ink, G tone, B rim distance, A coverage. The seed picks one.
@export var art: Array[Texture2D] = []:
	set(v):
		art = v
		emit_changed()
## Local px per texture px.
@export_range(0.05, 4, 0.01) var art_scale: float = 0.5:
	set(v):
		art_scale = v
		emit_changed()
@export var art_tail: ArtTail = ArtTail.NONE:
	set(v):
		art_tail = v
		emit_changed()

@export_group("States")
## The colours by day, at sunset and at night (each a CloudLook: body, under, ink).
@export var day: CloudLook:
	set(v):
		day = _hook(day, v)
@export var sunset: CloudLook:
	set(v):
		sunset = _hook(sunset, v)
@export var night: CloudLook:
	set(v):
		night = _hook(night, v)

@export_group("Look")
## The underside's height as a share of the image's (0: none).
@export_range(0, 1, 0.01) var under_h: float = 0.2:
	set(v):
		under_h = v
		emit_changed()
## Halftone dot size (screen px at scale 1); 0: hard edges.
@export_range(0, 16, 0.5) var dot: float = 5.0:
	set(v):
		dot = v
		emit_changed()
## The halftone fringe above the underside, as a share of the image's height.
@export_range(0, 0.5, 0.01) var dot_edge: float = 0.12:
	set(v):
		dot_edge = v
		emit_changed()
## How strongly the tone covers the white (0: no tone, 1: the full `under` colour). The cloud stays
## opaque; this only fades the tone toward `body`.
@export_range(0, 1, 0.01) var tone_opacity: float = 1.0:
	set(v):
		tone_opacity = v
		emit_changed()
## Shifts the tone's soft edges: up grows the shading, down shrinks it (0 and 1 stay put).
@export_range(-0.5, 0.5, 0.01) var tone_bias: float = 0.0:
	set(v):
		tone_bias = v
		emit_changed()
## The rim on edges facing the light, in the drawing's own px (the packer's rim distance runs 48).
@export_range(0, 48, 0.5, "suffix:px") var rim_px: float = 12.0:
	set(v):
		rim_px = v
		emit_changed()


## A state's colours ("day", "sunset", "night"); made (as a day copy) if it's missing.
func state(id: StringName) -> CloudLook:
	var l: CloudLook = get(id) as CloudLook
	if l == null:
		l = CloudLook.new()
		set(id, l)
	return l


## Re-emits a state's edits as this def's.
func _hook(old: CloudLook, new: CloudLook) -> CloudLook:
	if old != null and old.changed.is_connected(emit_changed):
		old.changed.disconnect(emit_changed)
	if new != null and not new.changed.is_connected(emit_changed):
		new.changed.connect(emit_changed)
	emit_changed()
	return new
