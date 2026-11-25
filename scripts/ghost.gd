class_name Ghost
extends MeshInstance3D
## Grey see-through copy of the target brick, shown at the goal slot. One visible at a time.

const GHOST_SHADER := preload("res://shaders/ghost.gdshader")


func _ready() -> void:
	var m := ShaderMaterial.new()
	m.shader = GHOST_SHADER
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## Show a ghost of `shape` at `xform` (in the parent's space).
func show_at(shape: String, xform: Transform3D) -> void:
	mesh = Brick.mesh_for(shape)
	transform = xform
	visible = true


func hide_ghost() -> void:
	visible = false
