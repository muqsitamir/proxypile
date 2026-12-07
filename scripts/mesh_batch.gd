class_name MeshBatch
extends RefCounted
## Collects coloured boxes, cylinders, spheres and quads into a single mesh, so a whole
## decorated room costs one draw call on the Quest. Colours are per vertex; boxes and
## cylinders darken toward their base (cheap fake ambient occlusion).
## Every solid piece added with `block = true` records its world AABB in `blockers`,
## which the self-test uses to keep the participant's sightlines clear.

var st := SurfaceTool.new()
var blockers: Array[AABB] = []
var _count := 0


func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)


static func material(unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	m.metallic_specular = 0.0
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func shade(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)


## One triangle facing `n` (Godot's front faces are clockwise; the winding is fixed here).
func tri(p: Vector3, q: Vector3, r: Vector3, n: Vector3, cp: Color, cq: Color, cr: Color) -> void:
	if (q - p).cross(r - p).dot(n) > 0.0:
		var t := q; q = r; r = t
		var tc := cq; cq = cr; cr = tc
	st.set_normal(n); st.set_color(cp); st.add_vertex(p)
	st.set_normal(n); st.set_color(cq); st.add_vertex(q)
	st.set_normal(n); st.set_color(cr); st.add_vertex(r)
	_count += 1


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3,
		ca: Color, cb := Color(-1, 0, 0), cc := Color(-1, 0, 0), cd := Color(-1, 0, 0)) -> void:
	if cb.r < 0.0:
		cb = ca; cc = ca; cd = ca
	tri(a, b, c, n, ca, cb, cc)
	tri(a, c, d, n, ca, cc, cd)


## Box of `size` centred on xf.origin. `ao` is the brightness at the bottom edge.
func box(xf: Transform3D, size: Vector3, color: Color, ao := 0.82, block := true) -> void:
	var h := size / 2.0
	var lo := shade(color, ao)
	var p := func(x: float, y: float, z: float) -> Vector3: return xf * Vector3(x * h.x, y * h.y, z * h.z)
	var c := func(y: float) -> Color: return color if y > 0.0 else lo
	var faces := [
		[Vector3.UP, [[-1, 1, -1], [1, 1, -1], [1, 1, 1], [-1, 1, 1]]],
		[Vector3.DOWN, [[-1, -1, 1], [1, -1, 1], [1, -1, -1], [-1, -1, -1]]],
		[Vector3.BACK, [[-1, -1, 1], [-1, 1, 1], [1, 1, 1], [1, -1, 1]]],
		[Vector3.FORWARD, [[1, -1, -1], [1, 1, -1], [-1, 1, -1], [-1, -1, -1]]],
		[Vector3.RIGHT, [[1, -1, 1], [1, 1, 1], [1, 1, -1], [1, -1, -1]]],
		[Vector3.LEFT, [[-1, -1, -1], [-1, 1, -1], [-1, 1, 1], [-1, -1, 1]]],
	]
	for f in faces:
		var n: Vector3 = (xf.basis * (f[0] as Vector3)).normalized()
		var v: Array = f[1]
		var pts: Array[Vector3] = []
		var cols: Array[Color] = []
		for k in 4:
			pts.append(p.call(v[k][0], v[k][1], v[k][2]))
			cols.append(c.call(v[k][1]))
		quad(pts[0], pts[1], pts[2], pts[3], n, cols[0], cols[1], cols[2], cols[3])
	if block:
		blockers.append(xf * AABB(-h, size))


func box_at(pos: Vector3, size: Vector3, color: Color, ao := 0.82, block := true) -> void:
	box(Transform3D(Basis.IDENTITY, pos), size, color, ao, block)


## Upright frustum from y = 0 (radius r0) to y = h (radius r1) in xf's frame.
func cylinder(xf: Transform3D, r0: float, r1: float, h: float, color: Color, seg := 12,
		ao := 0.82, caps := true, block := true) -> void:
	var lo := shade(color, ao)
	var top := xf * Vector3(0, h, 0)
	var bot := xf.origin
	var slope := (r0 - r1) / h
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var dm := (d0 + d1).normalized()
		var n := (xf.basis * (dm + Vector3(0, slope, 0))).normalized()
		quad(xf * (d0 * r0), xf * (d1 * r0), xf * (d1 * r1 + Vector3(0, h, 0)), xf * (d0 * r1 + Vector3(0, h, 0)),
			n, lo, lo, color, color)
		if caps:
			var up := (xf.basis * Vector3.UP).normalized()
			if r1 > 0.0:
				tri(top, xf * (d0 * r1 + Vector3(0, h, 0)), xf * (d1 * r1 + Vector3(0, h, 0)), up, color, color, color)
			if r0 > 0.0:
				tri(bot, xf * (d1 * r0), xf * (d0 * r0), -up, lo, lo, lo)
	if block:
		var r := maxf(r0, r1)
		blockers.append(xf * AABB(Vector3(-r, 0, -r), Vector3(2 * r, h, 2 * r)))


## Low-poly ellipsoid: radii `r` in xf's frame, smooth normals, darker underneath.
func sphere(xf: Transform3D, r: Vector3, color: Color, seg := 8, rings := 5, ao := 0.75, block := true) -> void:
	var pt := func(i: int, j: int) -> Vector3:
		var th := PI * j / rings
		var ph := TAU * i / seg
		return Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
	for j in rings:
		for i in seg:
			var u: Array[Vector3] = [pt.call(i, j), pt.call(i + 1, j), pt.call(i + 1, j + 1), pt.call(i, j + 1)]
			var w: Array[Vector3] = []
			var cs: Array[Color] = []
			for k in 4:
				w.append(xf * (u[k] * r))
				cs.append(shade(color, lerpf(ao, 1.0, (u[k].y + 1.0) * 0.5)))
			var n := (xf.basis * ((u[0] + u[1] + u[2] + u[3]) / r)).normalized()
			quad(w[0], w[1], w[2], w[3], n, cs[0], cs[1], cs[2], cs[3])
	if block:
		blockers.append(xf * AABB(-r, r * 2.0))


## Flat disc in xf's XY plane, facing xf's +Z.
func disc(xf: Transform3D, r: float, color: Color, seg := 10) -> void:
	var n := (xf.basis * Vector3.BACK).normalized()
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		tri(xf.origin, xf * Vector3(cos(a0) * r, sin(a0) * r, 0), xf * Vector3(cos(a1) * r, sin(a1) * r, 0),
			n, color, color, color)


func is_empty() -> bool:
	return _count == 0


func commit(parent: Node3D, mat: Material, node_name: String) -> MeshInstance3D:
	if is_empty():
		return null
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
