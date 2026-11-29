class_name Panel3D
extends Node3D
## A world-space text panel: Label3D on a dark rounded backing, drawn on top of the scene.

var label: Label3D
var backing: MeshInstance3D
var size := Vector2(0.9, 0.5)


func _init(p_size := Vector2(0.9, 0.5), font_size := 40) -> void:
	size = p_size
	backing = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	backing.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.08, 0.09, 0.11, 0.85)
	m.no_depth_test = true
	m.render_priority = 8
	backing.material_override = m
	backing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(backing)
	label = Label3D.new()
	label.font_size = font_size
	label.pixel_size = 0.001
	label.outline_size = 0
	label.width = size.x / label.pixel_size * 0.92
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.shaded = false
	label.double_sided = true
	label.no_depth_test = true
	label.render_priority = 10
	label.position = Vector3(0, 0, 0.002)
	add_child(label)


func set_text(t: String) -> void:
	label.text = t
	visible = t != ""


## Place the panel `dist` metres in front of a head transform, facing it, kept level.
func place_in_front(head: Transform3D, dist: float, drop := 0.0) -> void:
	var fwd := -head.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	var pos := head.origin + fwd * dist + Vector3(0, -drop, 0)
	# Label3D and QuadMesh face +Z, so point that axis toward the viewer.
	global_transform = Transform3D(Basis.looking_at(-fwd, Vector3.UP, true), pos)
