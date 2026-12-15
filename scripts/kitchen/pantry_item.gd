@tool
class_name PantryItem
extends Selectable
## One pantry item (spaghetti box, salt shaker, chicken drumstick ...). Origin at the centre
## of its base; +Y runs from the base to the opening (`mouth_local`). Place these as children
## of the Pantry node in scenes/kitchen.tscn and pick `item_id` in the Inspector; where the
## node stands is the item's home. In the game it leaves the pantry only while its mini copy
## is held (ProxyManager drives it); otherwise KitchenLab floats it home.

## Which item this is (a key of KitchenData.ITEMS).
@export_enum("pasta", "lemon", "onion", "basil", "salt", "cheese", "olive_oil", "pepper", "tomato", "chicken")
var item_id := "salt":
	set(v):
		item_id = v
		if is_node_ready():
			_rebuild()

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
static var _faces := {}
static var _material: StandardMaterial3D


func _ready() -> void:
	setup(item_id)


func _rebuild() -> void:
	for p in parts:
		p.queue_free()
	parts.clear()
	setup(item_id)


func setup(id: String) -> void:
	var def: Dictionary = KitchenData.ITEMS[id]
	object_id = id
	if not Engine.is_editor_hint():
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
	# Only the item itself selects (no near-miss margin), so pointing takes real aim.
	assist_radius = KitchenLab.ASSIST_RADIUS_M


## Exact-shape picking (RayPointer.pick asks after its box test): the segment a..b (local
## space) must hit one of the item's own triangles, not just its bounding box, so the empty
## corners round a lemon, an onion or a drumstick do not select it. Nearest hit or null.
func shape_hit_local(a: Vector3, b: Vector3) -> Variant:
	if not KitchenLab.EXACT_SHAPE_HIT:
		return a
	if not _faces.has(object_id):
		_faces[object_id] = body.mesh.get_faces()
	var f: PackedVector3Array = _faces[object_id]
	var best: Variant = null
	var best_d := INF
	for i in range(0, f.size(), 3):
		var h: Variant = Geometry3D.segment_intersects_triangle(a, b, f[i], f[i + 1], f[i + 2])
		if h == null:
			h = Geometry3D.segment_intersects_triangle(a, b, f[i], f[i + 2], f[i + 1])
		if h != null:
			var d := a.distance_squared_to(h)
			if d < best_d:
				best = h
				best_d = d
	return best


func mouth_local() -> Vector3:
	return Vector3(0.0, height, 0.0)


func mouth_world() -> Vector3:
	return global_transform * mouth_local()


func axis_world() -> Vector3:
	return global_transform.basis.y.normalized()


func outline_mesh() -> Mesh:
	return body.mesh


## Nearly solid mini copies: a see-through copy loses the colours that tell items apart.
func proxy_alpha() -> float:
	return 0.95


static func mesh_for(id: String) -> ArrayMesh:
	if _meshes.has(id):
		return _meshes[id]
	var d: Dictionary = KitchenData.ITEMS[id]
	var body_c: Color = d["body"]
	var trim: Color = d["trim"]
	var food_c: Color = d["food"]
	var mb := MeshBatch.new()
	var white := Color(0.97, 0.97, 0.95)
	var silver := Color(0.75, 0.76, 0.8)
	match d["kind"]:
		"pasta": # blue carton, white band, window showing the pasta, spaghetti poking out the top
			mb.box_at(Vector3(0, 0.125, 0), Vector3(0.13, 0.25, 0.07), body_c, 0.8, false)
			mb.box_at(Vector3(0, 0.19, 0.0005), Vector3(0.132, 0.035, 0.071), white, 1.0, false)
			mb.box_at(Vector3(0, 0.1, 0.036), Vector3(0.08, 0.09, 0.002), food_c, 1.0, false)
			mb.box_at(Vector3(0, 0.1, -0.036), Vector3(0.08, 0.09, 0.002), food_c, 1.0, false)
			var rng := RandomNumberGenerator.new()
			rng.seed = 3
			for k in 14:
				var x := rng.randf_range(-0.035, 0.035)
				var z := rng.randf_range(-0.02, 0.02)
				var tilt := Basis(Vector3.FORWARD, rng.randf_range(-0.12, 0.12)) * Basis(Vector3.RIGHT, rng.randf_range(-0.1, 0.1))
				mb.box(Transform3D(tilt, Vector3(x, 0.25 + 0.03, z)), Vector3(0.006, 0.08, 0.006), trim, 0.9, false)
		"lemon": # a big lemon on a little white saucer, with a leaf
			_lathe(mb, [[0.0, 0.0, white], [0.05, 0.0, white], [0.072, 0.012, white], [0.0, 0.012, white]], 18)
			mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.085, 0)), Vector3(0.058, 0.075, 0.058), body_c, 14, 9, 0.8, false)
			mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.162, 0)), Vector3(0.012, 0.014, 0.012), body_c.darkened(0.1), 6, 4, 0.9, false)
			mb.sphere(Transform3D(Basis(Vector3.FORWARD, 0.5), Vector3(0.022, 0.165, 0)), Vector3(0.03, 0.004, 0.014), trim, 8, 4, 0.9, false)
		"onion": # red onion: striped teardrop bulb, twisted papery neck, a tuft of roots
			_onion(mb, body_c, trim)
		"basil": # fresh basil plant in a terracotta pot
			_lathe(mb, [[0.0, 0.0, trim], [0.045, 0.0, trim], [0.058, 0.065, trim], [0.066, 0.068, trim],
				[0.066, 0.085, trim], [0.058, 0.085, trim], [0.058, 0.078, Color(0.3, 0.2, 0.12)], [0.0, 0.08, Color(0.3, 0.2, 0.12)]], 16)
			var rng := RandomNumberGenerator.new()
			rng.seed = 9
			mb.cylinder(Transform3D(Basis.IDENTITY, Vector3(0, 0.08, 0)), 0.005, 0.004, 0.11, body_c.darkened(0.3), 6, 1.0, true, false)
			for k in 13:
				var a := k * 2.4
				var y := 0.1 + float(k) / 13.0 * 0.11
				var r := 0.05 - float(k) / 13.0 * 0.03
				var leaf := Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, 0.35)
				var c := body_c.lightened(rng.randf_range(0.0, 0.2)) if k % 3 else body_c.darkened(0.1)
				mb.sphere(Transform3D(leaf, Vector3(cos(a) * r, y, sin(a) * r)), Vector3(0.038, 0.012, 0.026), c, 8, 4, 0.75, false)
			mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.215, 0)), Vector3(0.025, 0.018, 0.025), body_c.lightened(0.15), 8, 4, 0.8, false)
		"shaker": # white faceted salt shaker with a domed silver cap and holes
			_lathe(mb, [[0.0, 0.0, body_c], [0.04, 0.0, body_c], [0.045, 0.012, body_c], [0.042, 0.11, body_c],
				[0.036, 0.118, silver], [0.038, 0.13, silver], [0.03, 0.15, silver], [0.0, 0.158, silver]], 8)
			for k in 5:
				var a := TAU * k / 5.0
				mb.sphere(Transform3D(Basis.IDENTITY, Vector3(cos(a) * 0.014, 0.153, sin(a) * 0.014)), Vector3(0.004, 0.003, 0.004),
					Color(0.15, 0.15, 0.17), 5, 3, 1.0, false)
			mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.158, 0)), Vector3(0.004, 0.003, 0.004), Color(0.15, 0.15, 0.17), 5, 3, 1.0, false)
		"wedge": # orange cheese wedge standing on its rind, with holes on both faces
			_wedge(mb, 0.2, 0.17, 0.08, body_c, trim)
		"bottle": # tall dark-green olive oil bottle with a gold label and a cork
			_lathe(mb, [[0.0, 0.0, body_c], [0.04, 0.0, body_c], [0.042, 0.01, body_c], [0.042, 0.07, body_c],
				[0.042, 0.07, trim], [0.042, 0.15, trim], [0.042, 0.15, body_c], [0.042, 0.19, body_c], [0.03, 0.23, body_c],
				[0.015, 0.25, body_c], [0.014, 0.28, body_c], [0.016, 0.28, trim], [0.016, 0.288, trim],
				[0.013, 0.288, Color(0.7, 0.52, 0.32)], [0.013, 0.31, Color(0.7, 0.52, 0.32)], [0.0, 0.31, Color(0.7, 0.52, 0.32)]], 14)
			# An olive on the label.
			mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.11, 0.043)), Vector3(0.012, 0.016, 0.004), Color(0.3, 0.45, 0.12), 6, 4, 1.0, false)
		"mill": # tall black pepper mill with silver bands and knob
			_lathe(mb, [[0.0, 0.0, body_c], [0.04, 0.0, body_c], [0.04, 0.015, silver], [0.04, 0.028, silver],
				[0.04, 0.028, body_c], [0.026, 0.1, body_c], [0.03, 0.15, body_c], [0.041, 0.2, body_c], [0.035, 0.23, body_c],
				[0.035, 0.23, silver], [0.012, 0.24, silver], [0.015, 0.26, silver], [0.0, 0.262, silver]], 14)
		"jar": # red sauce jar with a white label, gold lid and a little tomato on top
			var gold := Color(0.85, 0.68, 0.3)
			_lathe(mb, [[0.0, 0.0, body_c], [0.06, 0.0, body_c], [0.066, 0.015, body_c], [0.066, 0.035, body_c],
				[0.066, 0.035, white], [0.066, 0.09, white], [0.066, 0.09, body_c], [0.062, 0.115, body_c], [0.05, 0.125, body_c],
				[0.054, 0.125, gold], [0.054, 0.145, gold], [0.0, 0.147, gold]], 16)
			mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.062, 0.062)), Vector3(0.022, 0.02, 0.006), body_c, 8, 4, 1.0, false)
			mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.178, 0)), Vector3(0.042, 0.033, 0.042), body_c, 12, 7, 0.75, false)
			for k in 5:
				var a := TAU * k / 5.0
				mb.sphere(Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 0.014, 0.21, sin(a) * 0.014)),
					Vector3(0.016, 0.003, 0.006), trim, 6, 3, 1.0, false)
			mb.cylinder(Transform3D(Basis.IDENTITY, Vector3(0, 0.208, 0)), 0.004, 0.003, 0.014, trim.darkened(0.2), 5, 1.0, true, false)
		"drumstick": # raw chicken drumstick standing on its bone
			for s in [-1.0, 1.0]:
				mb.sphere(Transform3D(Basis.IDENTITY, Vector3(s * 0.011, 0.016, 0)), Vector3(0.017, 0.016, 0.017), trim, 8, 5, 0.85, false)
			mb.cylinder(Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0)), 0.011, 0.013, 0.09, trim, 8, 0.85, false, false)
			mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.115, 0)), Vector3(0.035, 0.04, 0.034), body_c.darkened(0.05), 10, 6, 0.8, false)
			mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.17, 0)), Vector3(0.058, 0.07, 0.054), body_c, 12, 8, 0.75, false)
			mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0.015, 0.19, 0.03)), Vector3(0.03, 0.04, 0.02), body_c.lightened(0.15), 8, 5, 0.9, false)
	var mesh := mb.to_mesh()
	_meshes[id] = mesh
	return mesh


## Upright cheese wedge: triangle `w` wide and `h` tall, `t` thick, rind on the bottom face.
static func _wedge(mb: MeshBatch, w: float, h: float, t: float, c: Color, rind: Color) -> void:
	var z := t / 2.0
	var l := Vector3(-w / 2, 0, 0)
	var r := Vector3(w / 2, 0, 0)
	var top := Vector3(0, h, 0)
	var lo := MeshBatch.shade(c, 0.82)
	for s in [-1.0, 1.0]:
		var o := Vector3(0, 0, s * z)
		mb.tri(l + o, r + o, top + o, Vector3(0, 0, s), lo, lo, c)
		# Holes: darker discs just in front of each face.
		for hole: Vector3 in [Vector3(-0.035, 0.045, 0), Vector3(0.03, 0.03, 0), Vector3(0.005, 0.095, 0)]:
			var rad := 0.016 if hole.y < 0.08 else 0.012
			var n := Basis.IDENTITY if s > 0 else Basis(Vector3.UP, PI)
			mb.disc(Transform3D(n, hole + Vector3(0, 0, s * (z + 0.001))), rad, rind, 10)
	for side in [[l, top], [top, r]]:
		var a: Vector3 = side[0]
		var b: Vector3 = side[1]
		var n := (b - a).cross(Vector3.BACK).normalized()
		if n.y < 0.0:
			n = -n
		mb.quad(a + Vector3(0, 0, -z), b + Vector3(0, 0, -z), b + Vector3(0, 0, z), a + Vector3(0, 0, z), n,
			lo if a.y == 0.0 else c, c if b.y > 0.0 else lo, c if b.y > 0.0 else lo, lo if a.y == 0.0 else c)
	# Rind on the bottom, a little proud of the cheese.
	mb.box_at(Vector3(0, 0.006, 0), Vector3(w + 0.006, 0.012, t + 0.006), rind, 0.8, false)
	mb.disc(Transform3D(Basis.IDENTITY, Vector3(0.05, 0.05, z + 0.0015)), 0.006, rind, 6)


## Lathe from [radius, height, colour] triples, slightly darker toward the base.
static func _lathe(mb: MeshBatch, pts: Array, seg: int) -> void:
	var profile := []
	var colors := []
	var top: float = pts[pts.size() - 1][1]
	for p in pts:
		profile.append(Vector2(p[0], p[1]))
		colors.append(MeshBatch.shade(p[2], lerpf(0.78, 1.0, clampf(float(p[1]) / top * 1.5, 0.0, 1.0))))
	mb.lathe(Transform3D.IDENTITY, profile, colors, seg, false)


## Red onion. The bulb is a surface of revolution with a slight wobble, painted in purple
## bands that meet at the top and bottom (the look of the onion's layers), lighter round the
## middle where it catches the light. Origin at the bottom; about 0.2 m tall.
static func _onion(mb: MeshBatch, body_c: Color, trim: Color) -> void:
	# (radius, height) from the root plate up to the neck.
	var prof := [Vector2(0.01, 0.006), Vector2(0.034, 0.012), Vector2(0.058, 0.03), Vector2(0.074, 0.056),
		Vector2(0.079, 0.08), Vector2(0.074, 0.104), Vector2(0.058, 0.128), Vector2(0.036, 0.146),
		Vector2(0.017, 0.16), Vector2(0.007, 0.17)]
	var seg := 24
	var rows := prof.size()
	var pts := []
	for i in rows:
		var row := []
		var t := float(i) / (rows - 1)
		for k in seg + 1:
			var a := TAU * k / seg
			var p: Vector2 = prof[i]
			var r := p.x * (1.0 + 0.04 * sin(a * 3.0 + 0.7) * sin(PI * t))
			row.append(Vector3(cos(a) * r, p.y, sin(a) * r))
		pts.append(row)
	var dark := body_c.darkened(0.15)
	var light := body_c.lightened(0.22)
	for i in rows - 1:
		var t := (i + 0.5) / (rows - 1)
		var mid := sin(PI * t) # 0 at the ends, 1 round the middle
		for k in seg:
			var band := light if k % 2 == 0 else body_c
			var c := dark.lerp(band, 0.35 + 0.65 * mid)
			if k % 6 == 3:
				c = c.lerp(Color(0.92, 0.85, 0.9), 0.25 * mid) # a few pale streaks
			var v := [pts[i][k], pts[i][k + 1], pts[i + 1][k + 1], pts[i + 1][k]]
			var n := []
			for m in 4:
				var q: Vector3 = v[m]
				n.append(Vector3(q.x, (q.y - 0.085) * 0.9, q.z).normalized())
			mb._tri_n(v[0], v[1], v[2], n[0], n[1], n[2], c, c, c)
			mb._tri_n(v[0], v[2], v[3], n[0], n[2], n[3], c, c, c)
	# Root plate and a tuft of short roots splayed out at the bottom.
	mb.disc(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.006, 0)), 0.012, trim.darkened(0.2), 10)
	for k in 9:
		var a := TAU * k / 9.0 + 0.2
		var out := Vector3(cos(a), 0, sin(a))
		var tilt := Basis(out.cross(Vector3.UP).normalized(), deg_to_rad(70.0 + (k % 3) * 8.0))
		mb.cylinder(Transform3D(tilt, Vector3(0, 0.004, 0) + out * 0.006), 0.0016, 0.0008, 0.022 + (k % 2) * 0.008,
			trim.darkened(0.1), 4, 1.0, true, false)
	# Dry neck: a short purple stem fading into a twisted papery tip.
	mb.cylinder(Transform3D(Basis.IDENTITY, Vector3(0, 0.165, 0)), 0.009, 0.006, 0.02, body_c.darkened(0.25), 8, 0.9, true, false)
	for k in 2:
		var twist := Basis(Vector3.UP, k * 1.4) * Basis(Vector3.FORWARD, 0.18 + k * 0.12)
		mb.box(Transform3D(twist, Vector3(0, 0.198, 0) + twist * Vector3(0, 0.0, 0)), Vector3(0.008, 0.04, 0.002), trim, 0.9, false)
