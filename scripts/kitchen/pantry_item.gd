class_name PantryItem
extends Selectable
## One pantry item (pasta box, salt shaker, chicken tray ...). Origin at the centre of its
## base; +Y runs from the base to the opening (`mouth_local`). It leaves the pantry only
## while its mini copy is held (ProxyManager drives it); otherwise KitchenLab floats it home.

var display_name := ""
var verb := ""
var food := Color.WHITE
var solid := true
var height := 0.2
## Half of the widest horizontal extent, used to lift wide items over the rim when tipped.
var half_width := 0.05
var home := Transform3D.IDENTITY
var body: MeshInstance3D

static var _meshes := {}
static var _material: StandardMaterial3D


func setup(id: String) -> void:
	var def: Dictionary = KitchenData.ITEMS[id]
	object_id = id
	name = "Item_" + id
	display_name = def["name"]
	verb = def["verb"]
	food = def["food"]
	solid = def["solid"]
	if _material == null:
		_material = MeshBatch.material()
		_material.roughness = 0.45
		_material.metallic_specular = 0.0 if DebugFlags.off("specular") else 0.4
	body = add_part(mesh_for(id), Transform3D.IDENTITY, _material, "Body")
	update_bounds(body.mesh)
	height = local_bounds.end.y
	half_width = maxf(local_bounds.size.x, local_bounds.size.z) * 0.5
	# Items stand 0.4 m apart: a near miss within a third of that still selects.
	assist_radius = 0.13


func mouth_local() -> Vector3:
	return Vector3(0.0, height, 0.0)


func mouth_world() -> Vector3:
	return global_transform * mouth_local()


func axis_world() -> Vector3:
	return global_transform.basis.y.normalized()


func outline_mesh() -> Mesh:
	return body.mesh


static func mesh_for(id: String) -> ArrayMesh:
	if _meshes.has(id):
		return _meshes[id]
	var d: Dictionary = KitchenData.ITEMS[id]
	var body_c: Color = d["body"]
	var trim: Color = d["trim"]
	var food_c: Color = d["food"]
	var mb := MeshBatch.new()
	var I := Transform3D.IDENTITY
	match d["kind"]:
		"box": # pasta box: tall carton with a cream band and a window showing the pasta
			mb.box_at(Vector3(0, 0.11, 0), Vector3(0.1, 0.22, 0.055), body_c, 0.8, false)
			mb.box_at(Vector3(0, 0.15, 0.0005), Vector3(0.102, 0.05, 0.056), trim, 1.0, false)
			mb.box_at(Vector3(0, 0.075, 0.028), Vector3(0.06, 0.07, 0.002), food_c, 1.0, false)
			mb.box_at(Vector3(0, 0.155, 0.0285), Vector3(0.07, 0.012, 0.002), body_c.darkened(0.3), 1.0, false)
		"tin": # paprika tin: squat cylinder, paper label, metal lid
			_lathe(mb, [[0.0, 0.0, body_c], [0.045, 0.0, body_c], [0.045, 0.03, body_c], [0.045, 0.03, trim],
				[0.045, 0.08, trim], [0.045, 0.08, body_c], [0.045, 0.1, body_c], [0.047, 0.1, Color(0.75, 0.75, 0.77)],
				[0.047, 0.115, Color(0.75, 0.75, 0.77)], [0.0, 0.117, Color(0.8, 0.8, 0.82)]], 16)
		"crock": # garlic crock with three bulbs peeking out
			_lathe(mb, [[0.0, 0.0, body_c], [0.05, 0.0, body_c], [0.058, 0.04, body_c], [0.055, 0.08, body_c],
				[0.05, 0.085, trim], [0.05, 0.09, trim], [0.0, 0.09, body_c.darkened(0.15)]], 16)
			for k in 3:
				var a := TAU * k / 3.0
				var p := Vector3(cos(a) * 0.022, 0.1, sin(a) * 0.022)
				mb.sphere(Transform3D(Basis.IDENTITY, p), Vector3(0.024, 0.026, 0.024), Color(0.95, 0.9, 0.86), 8, 5, 0.85, false)
				mb.cylinder(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.02, 0)), 0.005, 0.002, 0.018, Color(0.75, 0.62, 0.5), 5, 1.0, true, false)
		"mill": # pepper mill: turned dark wood with a steel knob
			_lathe(mb, [[0.0, 0.0, body_c], [0.032, 0.0, body_c], [0.034, 0.02, body_c], [0.022, 0.07, body_c],
				[0.026, 0.12, body_c], [0.034, 0.16, body_c], [0.03, 0.18, body_c], [0.012, 0.19, trim],
				[0.014, 0.205, trim], [0.0, 0.208, trim]], 14)
		"shaker": # salt: clear-ish white glass with a domed steel cap
			_lathe(mb, [[0.0, 0.0, body_c], [0.034, 0.0, body_c], [0.036, 0.01, body_c], [0.034, 0.1, body_c],
				[0.03, 0.105, trim], [0.032, 0.115, trim], [0.026, 0.13, trim], [0.0, 0.138, trim]], 14)
		"canister": # parmesan shaker can: green with a cream band and a cream lid
			_lathe(mb, [[0.0, 0.0, body_c], [0.04, 0.0, body_c], [0.04, 0.05, body_c], [0.04, 0.05, trim],
				[0.04, 0.1, trim], [0.04, 0.1, body_c], [0.04, 0.15, body_c], [0.041, 0.15, trim],
				[0.041, 0.172, trim], [0.0, 0.174, trim]], 16)
		"jar": # tomato sauce: red glass jar, gold lid, paper label
			_lathe(mb, [[0.0, 0.0, body_c], [0.048, 0.0, body_c], [0.052, 0.015, body_c], [0.052, 0.04, body_c],
				[0.052, 0.04, Color(0.95, 0.9, 0.78)], [0.052, 0.085, Color(0.95, 0.9, 0.78)], [0.052, 0.085, body_c],
				[0.05, 0.105, body_c], [0.04, 0.115, body_c], [0.042, 0.118, trim], [0.042, 0.135, trim], [0.0, 0.137, trim]], 16)
		"spice": # basil: small glass spice jar, green flakes, green cap
			_lathe(mb, [[0.0, 0.0, body_c], [0.03, 0.0, body_c], [0.031, 0.07, body_c], [0.026, 0.078, body_c],
				[0.028, 0.08, trim], [0.028, 0.1, trim], [0.0, 0.101, trim]], 12)
		"bottle": # olive oil: tall dark-green bottle with a cork
			_lathe(mb, [[0.0, 0.0, body_c], [0.036, 0.0, body_c], [0.038, 0.01, body_c], [0.038, 0.06, body_c],
				[0.038, 0.06, Color(0.95, 0.88, 0.62)], [0.038, 0.12, Color(0.95, 0.88, 0.62)], [0.038, 0.12, body_c],
				[0.038, 0.17, body_c], [0.03, 0.2, body_c], [0.014, 0.225, body_c], [0.013, 0.25, body_c],
				[0.015, 0.25, trim], [0.015, 0.272, trim], [0.0, 0.272, trim]], 14)
		"tray": # chicken: foam tray with pink pieces under film
			mb.box_at(Vector3(0, 0.0125, 0), Vector3(0.2, 0.025, 0.14), body_c, 0.85, false)
			for k in 5:
				var p := Vector3((k % 3 - 1) * 0.055 + (0.02 if k >= 3 else 0.0), 0.03, (-0.03 if k < 3 else 0.03))
				mb.sphere(Transform3D(Basis(Vector3.UP, k * 0.7), p), Vector3(0.04, 0.018, 0.028), trim, 8, 4, 0.8, false)
			mb.box_at(Vector3(0, 0.049, 0), Vector3(0.2, 0.002, 0.14), Color(0.92, 0.95, 0.95), 1.0, false)
	var mesh := mb.to_mesh()
	_meshes[id] = mesh
	return mesh


## Lathe from [radius, height, colour] triples, slightly darker toward the base.
static func _lathe(mb: MeshBatch, pts: Array, seg: int) -> void:
	var profile := []
	var colors := []
	var top: float = pts[pts.size() - 1][1]
	for p in pts:
		profile.append(Vector2(p[0], p[1]))
		colors.append(MeshBatch.shade(p[2], lerpf(0.78, 1.0, clampf(float(p[1]) / top * 1.5, 0.0, 1.0))))
	mb.lathe(Transform3D.IDENTITY, profile, colors, seg, false)
