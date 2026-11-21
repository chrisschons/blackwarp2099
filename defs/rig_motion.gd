@tool
class_name RigMotion
extends Resource
## Procedural motion on one part's channel: a sine wave, or smooth noise, added on top of the pose.

enum Type { SINE, NOISE }
enum Channel { X, Y, ROT, SCALE }
## The channel names the noise seeds from (as in the JS).
const CHANNEL_NAMES: Array[String] = ["x", "y", "rot", "scale"]

@export var type: Type = Type.SINE
@export var part: StringName = &""
@export var channel: Channel = Channel.Y
@export var amp: float = 1.0
@export_range(0, 20, 0.01, "suffix:Hz") var freq: float = 1.0
## Sine only.
@export_range(-6.2832, 6.2832, 0.01) var phase: float = 0.0
## The clock it runs on, from the JS (not used yet: every motion runs on the rig's time).
@export var clock: StringName = &""


func channel_name() -> String:
	return CHANNEL_NAMES[channel]


static func from_dict(d: Dictionary) -> RigMotion:
	var m: RigMotion = RigMotion.new()
	m.type = Type.NOISE if d.get("type", "sine") == "noise" else Type.SINE
	m.part = StringName(d.get("part", ""))
	var ch: String = str(d.get("channel", "y"))
	m.channel = CHANNEL_NAMES.find(ch) as Channel if ch in ["x", "y", "rot"] else Channel.SCALE  # (anything else: scale, as in the JS)
	m.amp = float(d.get("amp", 1.0))
	m.freq = float(d.get("freq", 1.0))
	m.phase = float(d.get("phase", 0.0))
	m.clock = StringName(d.get("clock", ""))
	return m
