class_name House
extends Selectable
## The 16 x 16 stud baseplate and the snapped bricks attached to it.
## Its origin is the centre of the baseplate's top surface.

var placed_parts: Array[MeshInstance3D] = []


func _ready() -> void:
	object_id = "baseplate"
	is_anchor = true
	var n := PPConfig.BASEPLATE_STUDS
	add_part(BlockMesh.get_block(Vector2i(n, n), PPConfig.PLATE_HEIGHT),
		Transform3D(Basis.IDENTITY, Vector3(0, -PPConfig.PLATE_HEIGHT, 0)),
		MeshUtil.flat_material(Color(0.55, 0.57, 0.55)), "Baseplate")
	update_bounds()


## Placement coordinates are relative to the centre of the plate, in studs;
## `layer` stacks the brick that many brick heights above the plate (0 = on the plate).
static func goal_transform(step: Dictionary) -> Transform3D:
	var position_studs := Vector3(float(step["x"]), 0.0, float(step["z"]))
	var height := float(step.get("layer", 0)) * PPConfig.BRICK_HEIGHT
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(step["yaw"]))),
		position_studs * PPConfig.STUD_PITCH + Vector3(0.0, height, 0.0))


func proxy_parts() -> Array[MeshInstance3D]:
	var out := parts.duplicate()
	out.append_array(placed_parts)
	return out


## Held like a tray by the baseplate's centre.
func hold_anchor() -> Vector3:
	return halo_bounds().get_center()


func place_brick(brick: Brick, pose: Transform3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = brick.mesh_instance.mesh
	part.material_override = brick.material
	part.transform = pose
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	placed_parts.append(part)
	return part


func clear_assembly() -> void:
	for part in placed_parts:
		remove_child(part)
		part.queue_free()
	placed_parts.clear()


## The table can obscure the outline, so the baseplate also glows in the task colour.
func _apply_halo() -> void:
	super._apply_halo()
	var m := parts[0].material_override as StandardMaterial3D
	m.emission_enabled = task_halo.a > 0.0
	m.emission = task_halo
	m.emission_energy_multiplier = 0.35
