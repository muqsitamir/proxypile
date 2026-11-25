class_name House
extends Selectable
## The 16 x 16 stud baseplate with a half-built house on it, plus the pool of goal slots.
## Origin: centre of the baseplate's top surface. +Z points toward the participant.
## The baseplate (with the house) is the anchor object the participant selects.

const S := PPConfig.STUD_PITCH
const H := PPConfig.BRICK_HEIGHT
const ROOF_TILT_DEG := 45.0

## Goal slots: {id, category ("top" | "wall" | "roof"), xform (local Transform3D)}.
## xform is the pose of a brick's origin (bottom centre) when correctly placed.
var slots: Array[Dictionary] = []
var roof_frame := Transform3D.IDENTITY # local frame on the roof's top surface


func _ready() -> void:
	object_id = "baseplate"
	_build()
	_define_slots()
	update_bounds()


func _block(studs: Vector2i, layers: float, pos_studs: Vector2, material: Material, part_name: String, y := 0.0) -> void:
	# pos_studs = the block's centre in stud units on the baseplate.
	var mesh := BlockMesh.get_block(studs, layers * H)
	add_part(mesh, Transform3D(Basis.IDENTITY, Vector3(pos_studs.x * S, y, pos_studs.y * S)), material, part_name)


func _build() -> void:
	var plate_mat := MeshUtil.flat_material(Color(0.55, 0.57, 0.55))
	var wall_mat := MeshUtil.flat_material(Color(0.82, 0.78, 0.7))
	var back_mat := MeshUtil.flat_material(Color(0.68, 0.62, 0.55))
	var roof_mat := MeshUtil.flat_material(Color(0.45, 0.3, 0.25))
	var n := PPConfig.BASEPLATE_STUDS
	# Baseplate: top surface at y = 0.
	add_part(BlockMesh.get_block(Vector2i(n, n), PPConfig.PLATE_HEIGHT),
		Transform3D(Basis.IDENTITY, Vector3(0, -PPConfig.PLATE_HEIGHT, 0)), plate_mat, "Baseplate")
	# Low left wall, x -8..-6, z -8..4, 2 bricks high.
	_block(Vector2i(2, 12), 2, Vector2(-7, -2), wall_mat, "WallLeft")
	# Tall back wall, x -6..2, z -8..-6, 4 bricks high. Its front face (z = -6 studs) holds side-mounted bricks.
	_block(Vector2i(8, 2), 4, Vector2(-2, -7), back_mat, "WallBack")
	# Low right wall, x 6..8, z 0..8, 1 brick high.
	_block(Vector2i(2, 8), 1, Vector2(7, 4), wall_mat, "WallRight")
	# Roof supports: tall at the back, low at the front.
	_block(Vector2i(6, 2), 4, Vector2(5, -7), wall_mat, "RoofBackSupport")
	_block(Vector2i(6, 1), 1, Vector2(5, -1.5), wall_mat, "RoofFrontSupport")
	# Roof panel: 6 x 6 stud plate tilted 45 deg, top facing up and toward the participant.
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(ROOF_TILT_DEG))
	var centre := Vector3(5 * S, 0.083, -0.088)
	var plate := BlockMesh.get_block(Vector2i(6, 6), PPConfig.PLATE_HEIGHT)
	var plate_xform := Transform3D(tilt, centre - tilt.y * PPConfig.PLATE_HEIGHT)
	add_part(plate, plate_xform, roof_mat, "Roof")
	roof_frame = Transform3D(tilt, centre)


## The anchor halo outlines the baseplate only: a box around the whole
## (non-convex) house would show its inside faces.
func halo_bounds() -> AABB:
	var plate := parts[0]
	return plate.transform * plate.mesh.get_aabb()


## The baseplate itself also glows in the halo colour, since the table hides most of its outline.
func _apply_halo() -> void:
	super._apply_halo()
	var m := parts[0].material_override as StandardMaterial3D
	m.emission_enabled = task_halo.a > 0.0
	m.emission = task_halo
	m.emission_energy_multiplier = 0.35


func _slot(id: String, category: String, xform: Transform3D) -> void:
	slots.append({"id": id, "category": category, "xform": xform})


func _yaw(deg: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(deg))


func _define_slots() -> void:
	# --- Top of walls (and two on the open baseplate), yaw 0/90/180/270 ---
	_slot("T01", "top", Transform3D(_yaw(0), Vector3(-7 * S, 2 * H, -5 * S)))
	_slot("T02", "top", Transform3D(_yaw(90), Vector3(-7 * S, 2 * H, -1 * S)))
	_slot("T03", "top", Transform3D(_yaw(180), Vector3(-7 * S, 2 * H, 2 * S)))
	_slot("T04", "top", Transform3D(_yaw(90), Vector3(-4 * S, 4 * H, -7 * S)))
	_slot("T05", "top", Transform3D(_yaw(270), Vector3(-1 * S, 4 * H, -7 * S)))
	_slot("T06", "top", Transform3D(_yaw(0), Vector3(1 * S, 4 * H, -7 * S)))
	_slot("T07", "top", Transform3D(_yaw(270), Vector3(7 * S, 1 * H, 2 * S)))
	_slot("T08", "top", Transform3D(_yaw(0), Vector3(7 * S, 1 * H, 6 * S)))
	_slot("T09", "top", Transform3D(_yaw(90), Vector3(0, 0, 3 * S)))
	_slot("T10", "top", Transform3D(_yaw(180), Vector3(-3 * S, 0, 6 * S)))
	# --- Front face of the back wall: brick up = +Z, rolled about the wall normal ---
	var face_z := -6 * S
	var wall := Basis(Vector3.RIGHT, PI / 2) # brick up (Y) -> +Z
	var face := [
		["W01", -5.0, 1.5, 0.0], ["W02", -3.0, 3.0, 90.0], ["W03", -1.0, 1.5, 180.0],
		["W04", 1.0, 3.0, 270.0], ["W05", -4.5, 3.0, 90.0], ["W06", -2.0, 1.0, 0.0],
		["W07", 0.5, 1.0, 180.0],
	]
	for f in face:
		var b: Basis = wall * _yaw(f[3])
		_slot(f[0], "wall", Transform3D(b, Vector3(f[1] * S, f[2] * H, face_z)))
	# --- Roof panel: brick up = roof normal, yaw about that normal ---
	var roof := [
		["R01", -1.5, -1.5, 0.0], ["R02", 1.5, -1.5, 90.0], ["R03", -1.5, 1.5, 180.0],
		["R04", 1.5, 1.5, 270.0], ["R05", 0.0, 0.0, 90.0], ["R06", 0.0, -1.5, 0.0],
		["R07", 0.0, 1.5, 180.0],
	]
	for r in roof:
		var local := Transform3D(_yaw(r[3]), Vector3(r[1] * S, 0, r[2] * S))
		_slot(r[0], "roof", roof_frame * local)


func slot_by_id(id: String) -> Dictionary:
	for s in slots:
		if s["id"] == id:
			return s
	return {}


## World transform of a slot.
func slot_world(id: String) -> Transform3D:
	return global_transform * (slot_by_id(id)["xform"] as Transform3D)
