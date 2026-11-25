class_name ProxyArc
extends MeshInstance3D
## Curved line (cubic bezier) from a proxy to the far object it stands for.

const SEGMENTS := 24

var color := Color(1, 1, 1, 0.55)
var _imesh := ImmediateMesh.new()
var _material := StandardMaterial3D.new()


func _init() -> void:
	top_level = true
	mesh = _imesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.vertex_color_use_as_albedo = true
	material_override = _material


func update_arc(from: Vector3, to: Vector3) -> void:
	global_transform = Transform3D.IDENTITY
	var span := from.distance_to(to)
	var lift := Vector3.UP * clampf(span * 0.25, 0.05, 0.8)
	var p1 := from + lift
	var p2 := to + lift * 1.5
	_imesh.clear_surfaces()
	_imesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in SEGMENTS + 1:
		var t := float(i) / SEGMENTS
		var u := 1.0 - t
		var p := u * u * u * from + 3.0 * u * u * t * p1 + 3.0 * u * t * t * p2 + t * t * t * to
		var c := color
		c.a *= lerpf(1.0, 0.35, t) # fades toward the far object
		_imesh.surface_set_color(c)
		_imesh.surface_add_vertex(p)
	_imesh.surface_end()
