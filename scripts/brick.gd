@tool
class_name Brick
extends Selectable
## A procedurally generated toy brick: box plus cylinder studs, flat colour.

@export_enum("1x1", "1x2", "1x3", "1x4", "2x2", "2x3", "2x4", "T", "L", "Corner", "Z", "U") var shape: String = "2x4":
	set(v):
		shape = v
		_rebuild()
@export_enum("green", "orange", "purple", "white", "charcoal", "tan") var color_name: String = "green":
	set(v):
		color_name = v
		_rebuild()

## Where the supply brick rests on the shelf after a placement or a trial reset.
var home_transform := Transform3D.IDENTITY
var material: StandardMaterial3D
var mesh_instance: MeshInstance3D


func _ready() -> void:
	_rebuild()


func setup(id: String, p_shape: String, p_color: String) -> void:
	object_id = id
	name = id
	shape = p_shape
	color_name = p_color


func studs() -> Vector2i:
	return PPConfig.shape_size(shape)


## Footprint size in metres (x, height, z), studs excluded.
func size() -> Vector3:
	var s := studs()
	return Vector3(s.x * PPConfig.STUD_PITCH, PPConfig.BRICK_HEIGHT, s.y * PPConfig.STUD_PITCH)


## Rotations about the brick's own up axis that leave it looking the same.
func yaw_symmetry() -> int:
	match shape:
		"1x1", "2x2": return 4
		"T", "L", "Corner", "U": return 1
		_: return 2


static func mesh_for(p_shape: String) -> ArrayMesh:
	return BlockMesh.get_brick(p_shape)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if material == null:
		material = MeshUtil.flat_material(PPConfig.BRICK_COLORS[color_name])
	material.albedo_color = PPConfig.BRICK_COLORS[color_name]
	if mesh_instance == null:
		mesh_instance = add_part(mesh_for(shape), Transform3D.IDENTITY, material, "Mesh")
	mesh_instance.mesh = mesh_for(shape)
	update_bounds(mesh_instance.mesh)


## Distance to the shelf target centre and angular diameter of its oriented pick box,
## as seen from the headset at the start of a step (including repeat uses).
func shelf_geometry_from(eye: Vector3) -> Vector2:
	var directions := PackedVector3Array()
	var span := 0.0
	for i in 8:
		var direction := (home_transform * local_bounds.get_endpoint(i) - eye).normalized()
		for other in directions:
			span = maxf(span, direction.angle_to(other))
		directions.append(direction)
	return Vector2(eye.distance_to(home_transform * bounds_center), rad_to_deg(span))


func outline_mesh() -> Mesh:
	return mesh_instance.mesh


func reset_home() -> void:
	global_transform = home_transform
