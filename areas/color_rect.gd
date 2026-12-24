extends ColorRect

var _elapsed: float = 0.0
@onready var _flame_material: ShaderMaterial = material.duplicate() as ShaderMaterial

func _ready() -> void:
    material = _flame_material
    mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
    _elapsed += delta
    _flame_material.set_shader_parameter(&"elapsed", _elapsed)