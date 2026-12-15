@tool
class_name Halo
extends MeshInstance3D
## Outline halo: a back-face box shell around an object's local bounds (see outline.gdshader).
## Add it as a child of the object; call fit() with the object's local AABB.
## A colour with alpha 0 hides it.

const OUTLINE_SHADER := preload("res://shaders/outline.gdshader")

var color := Color(0, 0, 0, 0)
var width := 1.0
var opacity := 1.0
var _material: ShaderMaterial


func _init() -> void:
	name = "Halo"
	_material = ShaderMaterial.new()
	_material.shader = OUTLINE_SHADER
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = BoxMesh.new()
	visible = false


func fit(box: AABB, outline: Mesh = null) -> void:
	if outline != null:
		mesh = outline
		position = Vector3.ZERO
		_material.set_shader_parameter("outline_center", box.get_center())
		_material.set_shader_parameter("outline_half_size", box.size * 0.5)
	else:
		(mesh as BoxMesh).size = box.size
		position = box.get_center()


func set_color(c: Color, w := 1.0) -> void:
	color = c
	width = w
	_update()


func set_opacity(a: float) -> void:
	opacity = a
	_update()


func _update() -> void:
	var c := color
	c.a *= opacity
	_material.set_shader_parameter("color", c)
	_material.set_shader_parameter("width_mrad", 3.0 * width)
	visible = c.a > 0.01
