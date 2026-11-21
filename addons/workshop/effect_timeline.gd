@tool
class_name EffectTimeline
extends RefCounted
## The effect workspace's timeline maths (kept apart so the tests can check them): where each
## layer's bar sits, how long the whole effect lasts, and the rules for dragging a bar.

const KIND_COLORS: Array[Color] = [Color("#ffd447"), Color("#35e0c0"), Color("#ff7fbf"), Color("#ff6a3d"), Color("#9a7bff")]
const KIND_NAMES: Array[String] = ["emitter", "shape", "ribbon", "feel", "shader"]
const SNAP: float = 0.01
const MIN_DURATION: float = 0.05


## Does the layer run for a while (its `duration` is the bar's length)? Steady emitters and shaders.
static func runs(L: EffectLayer) -> bool:
	return (L.kind == EffectLayer.Kind.EMITTER and (L.rate > 0.0 or L.rate_by_speed)) or L.kind == EffectLayer.Kind.SHADER


## The bar: when the layer starts and stops doing things.
static func bar(L: EffectLayer) -> Vector2:
	var length: float = 0.0
	if runs(L):
		length = L.duration if L.duration > 0.0 else (1.0 if L.kind == EffectLayer.Kind.SHADER else 0.0)
	elif L.kind == EffectLayer.Kind.FEEL:
		length = maxf(L.flash_time, L.hitstop)
	return Vector2(L.at, L.at + length)


## How long what it made stays after the bar (particles' and shapes' life), drawn faint.
static func tail(L: EffectLayer) -> float:
	match L.kind:
		EffectLayer.Kind.EMITTER, EffectLayer.Kind.RIBBON:
			return L.life + L.life_plus
		EffectLayer.Kind.SHAPE:
			return L.life
	return 0.0


## From the start to the last thing fading: the preview's loop and the timeline's width.
static func length(def: EffectDef) -> float:
	var end: float = 0.0
	for L: EffectLayer in def.layers:
		end = maxf(end, bar(L).y + tail(L))
	return end


## A bar dragged by `dt` seconds: its new start (snapped, never before 0).
static func moved(at: float, dt: float) -> float:
	return maxf(0.0, snappedf(at + dt, SNAP))


## A bar's end dragged by `dt`: its new duration (snapped, never shorter than MIN_DURATION).
static func stretched(duration: float, dt: float) -> float:
	return maxf(MIN_DURATION, snappedf(duration + dt, SNAP))


static func label(L: EffectLayer, i: int) -> String:
	var s: String = "%d %s" % [i + 1, KIND_NAMES[L.kind]]
	match L.kind:
		EffectLayer.Kind.EMITTER:
			s += " ×%d" % L.burst if L.burst > 0 else (" %d/s" % L.rate if L.rate > 0.0 else " by speed")
		EffectLayer.Kind.SHADER:
			s += " " + String(L.shader)
		EffectLayer.Kind.SHAPE:
			s += " ring" if L.shape == EffectLayer.Shape.RING else " disc"
	return s
