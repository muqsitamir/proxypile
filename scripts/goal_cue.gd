class_name GoalCue
extends Node3D
## Closeness cues for the current step: a thin line from the real brick to the ghost that
## fades from grey to blue as the brick gets close, and (tutorial and practice only) a live
## readout of the distance and angle errors next to the baseplate.

const FAR := Color(0.6, 0.6, 0.6, 0.35)

var line: ProxyArc
var readout: Label3D
var _imesh := ImmediateMesh.new()
var _line: MeshInstance3D


func _ready() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	_line = MeshInstance3D.new()
	_line.mesh = _imesh
	_line.material_override = m
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)
	readout = Label3D.new()
	readout.font_size = 64
	readout.pixel_size = 0.0011
	readout.outline_size = 10
	readout.outline_modulate = Color(0, 0, 0, 0.9)
	readout.shaded = false
	readout.double_sided = true
	readout.no_depth_test = true
	readout.render_priority = 10
	readout.outline_render_priority = 9
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(readout)
	hide_cue()


func hide_cue() -> void:
	_line.visible = false
	readout.visible = false


## errors: x = mm, y = deg (symmetric). tol: acceptance in mm and deg.
func update_cue(from: Vector3, to: Vector3, errors: Vector3, tol: float, in_zone: bool,
		show_readout: bool, house: Node3D) -> void:
	# 0 when within tolerance, 1 at 5x tolerance or more.
	var far := clampf((maxf(errors.x, errors.y) / tol - 1.0) / 4.0, 0.0, 1.0)
	var c := PPConfig.HALO_IN_ZONE.lerp(FAR, far)
	c.a = lerpf(0.95, 0.35, far)
	_imesh.clear_surfaces()
	_imesh.surface_begin(Mesh.PRIMITIVE_LINES)
	_imesh.surface_set_color(c)
	_imesh.surface_add_vertex(from)
	_imesh.surface_set_color(c)
	_imesh.surface_add_vertex(to)
	_imesh.surface_end()
	_line.visible = true
	readout.visible = show_readout
	if show_readout:
		readout.text = "%d mm   %d°%s" % [roundi(errors.x), roundi(errors.y), "   ✓" if in_zone else ""]
		readout.modulate = PPConfig.HALO_IN_ZONE.lightened(0.4) if in_zone else Color(1, 1, 1)
		# Above the baseplate (below the status panel), facing the seat.
		var p := house.global_position + Vector3(0, 0.27, 0)
		readout.global_transform = Transform3D(Basis.looking_at(Vector3(0, 1.2, 0) - p, Vector3.UP, true), p)
