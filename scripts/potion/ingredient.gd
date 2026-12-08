class_name Ingredient
extends Selectable
## One ingredient bottle in the cabinet. Its origin is the centre of its base; +Y runs
## from the base to the mouth. It leaves the cabinet only while its mini copy is held
## (ProxyManager drives it); otherwise PotionLab floats it back to `home`.

var display_name := ""
var kind := ""
var liquid := Color.WHITE
var height := 0.2
var home := Transform3D.IDENTITY
var body: MeshInstance3D

static var _meshes := {}
static var _material: StandardMaterial3D


func setup(def: Dictionary) -> void:
	object_id = def["id"]
	name = "Ingredient_" + object_id
	display_name = def["name"]
	kind = def["kind"]
	liquid = def["liquid"]
	var outline: Array = PotionData.KINDS[kind]["outline"]
	height = (outline[outline.size() - 1] as Vector2).y
	if _material == null:
		_material = MeshBatch.material()
		_material.roughness = 0.28
		_material.metallic_specular = 0.0 if DebugFlags.off("specular") else 0.75
	body = add_part(mesh_for(def), Transform3D.IDENTITY, _material, "Bottle")
	update_bounds(body.mesh)
	# Bottles stand 0.3 m apart: a near miss within a third of that still selects.
	assist_radius = 0.1


func mouth_local() -> Vector3:
	return Vector3(0.0, height, 0.0)


func mouth_world() -> Vector3:
	return global_transform * mouth_local()


func axis_world() -> Vector3:
	return global_transform.basis.y.normalized()


func outline_mesh() -> Mesh:
	return body.mesh


## Lathed bottle with liquid, glass, an optional paper label and a cork, in one mesh.
static func mesh_for(def: Dictionary) -> ArrayMesh:
	var id: String = def["id"]
	if _meshes.has(id):
		return _meshes[id]
	var k: Dictionary = PotionData.KINDS[def["kind"]]
	var liq: Color = def["liquid"]
	var glass := PotionData.GLASS.lerp(liq, 0.18)
	# Colour bands from the base up: [start height, colour].
	var bands := [[0.0, liq], [float(k["fill"]), glass], [float(k["cork"]), PotionData.CORK]]
	var label: Array = k["label"]
	if not label.is_empty():
		var lc := liq if float(label[1]) <= float(k["fill"]) else glass
		bands.append([float(label[0]), PotionData.PAPER])
		bands.append([float(label[1]), lc])
	bands.sort_custom(func(a, b): return a[0] < b[0])
	var outline: Array = k["outline"]
	var h: float = (outline[outline.size() - 1] as Vector2).y
	# Split the outline at every band edge, then give each piece its band's colour.
	var pts: Array[Vector2] = []
	for i in outline.size() - 1:
		var a: Vector2 = outline[i]
		var b: Vector2 = outline[i + 1]
		pts.append(a)
		for band in bands:
			var y: float = band[0]
			if y > minf(a.y, b.y) + 1e-5 and y < maxf(a.y, b.y) - 1e-5:
				pts.append(a.lerp(b, (y - a.y) / (b.y - a.y)))
	pts.append(outline[outline.size() - 1])
	var profile := []
	var colors := []
	for i in pts.size() - 1:
		var mid := (pts[i].y + pts[i + 1].y) * 0.5
		var c: Color = bands[0][1]
		for band in bands:
			if mid >= band[0]:
				c = band[1]
		for p in [pts[i], pts[i + 1]]:
			profile.append(p)
			colors.append(MeshBatch.shade(c, lerpf(0.72, 1.0, clampf((p as Vector2).y / h * 1.6, 0.0, 1.0))))
	var mb := MeshBatch.new()
	var seg: int = k["seg"]
	mb.lathe(Transform3D.IDENTITY, profile, colors, seg, false, PI / 4.0 if seg == 4 else 0.0)
	var mesh := mb.to_mesh()
	_meshes[id] = mesh
	return mesh
