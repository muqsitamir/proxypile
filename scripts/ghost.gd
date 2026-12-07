class_name Ghost
extends Node3D
## Goal marker: bright see-through copy of the target brick at the goal slot, with its own
## white outline and a thin vertical guide beam. One visible at a time. The baseplate proxy
## carries its own Ghost that mirrors this one.

const GHOST_SHADER := preload("res://shaders/ghost.gdshader")
const BEAM_HEIGHT := 0.35

var shape := ""
var body: MeshInstance3D
var halo: Halo
var beam: MeshInstance3D
static var _material: ShaderMaterial
static var _beam_material: StandardMaterial3D


func _init() -> void:
	name = "Ghost"
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = GHOST_SHADER
		_beam_material = StandardMaterial3D.new()
		_beam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_beam_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_beam_material.albedo_color = Color(1, 1, 1, 0.55)
	body = MeshInstance3D.new()
	body.material_override = _material
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(body)
	halo = Halo.new()
	add_child(halo)
	halo.set_color(Color(1, 1, 1, 0.95), 0.8)
	beam = MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.0012
	c.bottom_radius = 0.0012
	c.height = BEAM_HEIGHT
	c.radial_segments = 6
	c.rings = 1
	beam.mesh = c
	beam.material_override = _beam_material
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.top_level = true
	add_child(beam)
	visible = false


## Show a ghost of brick shape `p_shape` at `xform` (in the parent's space).
func show_at(p_shape: String, xform: Transform3D) -> void:
	if p_shape != shape:
		shape = p_shape
		show_mesh(Brick.mesh_for(shape), xform)
		return
	show_mesh(body.mesh, xform)


## Show a ghost of any mesh at `xform` (in the parent's space).
func show_mesh(mesh: Mesh, xform: Transform3D) -> void:
	if mesh != body.mesh:
		body.mesh = mesh
		halo.fit(mesh.get_aabb(), mesh)
	transform = xform
	visible = true
	_place_beam()


func hide_ghost() -> void:
	visible = false


## World-space centre of the ghost.
func center() -> Vector3:
	return global_transform * body.mesh.get_aabb().get_center() if body.mesh != null else global_position


func _place_beam() -> void:
	# Straight up (world) from the ghost, scaled with the parent (so it shrinks on the proxy).
	var s := global_transform.basis.get_scale().x
	var c := center()
	beam.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), c + Vector3.UP * (BEAM_HEIGHT * s / 2.0))


func _process(_delta: float) -> void:
	if visible:
		_place_beam()
