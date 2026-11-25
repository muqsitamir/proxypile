class_name BlockMesh
extends RefCounted
## Procedural studded blocks: a box with cylinder studs on top.
## Origin at the bottom centre; X = width, Z = length, Y = up.

const STUD_SEGMENTS := 12
static var _cache := {}


## Mesh for a brick of `studs` (x, z) and `height`, cached by size.
static func get_block(studs: Vector2i, height: float, with_studs := true) -> ArrayMesh:
	var key := "%d_%d_%.4f_%s" % [studs.x, studs.y, height, with_studs]
	if _cache.has(key):
		return _cache[key]
	var mesh := build_block(studs, height, with_studs)
	_cache[key] = mesh
	return mesh


static func build_block(studs: Vector2i, height: float, with_studs := true) -> ArrayMesh:
	var p := PPConfig.STUD_PITCH
	var size := Vector3(studs.x * p, height, studs.y * p)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	add_box(st, Vector3(-size.x / 2, 0, -size.z / 2), Vector3(size.x / 2, height, size.z / 2))
	if with_studs:
		for ix in studs.x:
			for iz in studs.y:
				var c := Vector3((ix - (studs.x - 1) / 2.0) * p, height, (iz - (studs.y - 1) / 2.0) * p)
				add_cylinder(st, c, PPConfig.STUD_DIAMETER / 2, PPConfig.STUD_HEIGHT)
	return st.commit()


## Adds a triangle facing `n`. Godot treats clockwise triangles as front faces,
## so the winding is fixed up here from the intended normal.
static func _tri(st: SurfaceTool, p: Vector3, q: Vector3, r: Vector3, n: Vector3, nq := Vector3.ZERO, nr := Vector3.ZERO) -> void:
	if nq == Vector3.ZERO:
		nq = n
	if nr == Vector3.ZERO:
		nr = n
	var face := (q - p).cross(r - p)
	if face.dot(n) > 0.0:
		# Counter-clockwise from the outside: swap q and r.
		var t := q; q = r; r = t
		var tn := nq; nq = nr; nr = tn
	st.set_normal(n); st.add_vertex(p)
	st.set_normal(nq); st.add_vertex(q)
	st.set_normal(nr); st.add_vertex(r)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	_tri(st, a, b, c, n)
	_tri(st, a, c, d, n)


static func add_box(st: SurfaceTool, lo: Vector3, hi: Vector3) -> void:
	var x0 := lo.x; var y0 := lo.y; var z0 := lo.z
	var x1 := hi.x; var y1 := hi.y; var z1 := hi.z
	_quad(st, Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.UP)
	_quad(st, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3.DOWN)
	_quad(st, Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3.BACK)
	_quad(st, Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3.FORWARD)
	_quad(st, Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3.RIGHT)
	_quad(st, Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3.LEFT)


static func add_cylinder(st: SurfaceTool, base: Vector3, r: float, h: float) -> void:
	var top := base + Vector3(0, h, 0)
	for i in STUD_SEGMENTS:
		var a0 := TAU * i / STUD_SEGMENTS
		var a1 := TAU * (i + 1) / STUD_SEGMENTS
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		# Side (smooth normals).
		_tri(st, base + d0 * r, top + d1 * r, base + d1 * r, d0, d1, d1)
		_tri(st, base + d0 * r, top + d0 * r, top + d1 * r, d0, d0, d1)
		# Top cap.
		_tri(st, top, top + d1 * r, top + d0 * r, Vector3.UP)
