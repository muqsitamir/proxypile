@tool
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


## Surface of revolution around xf's Y axis. `profile` holds Vector2(radius, height) points,
## `colors` one colour per point. Normals are smoothed along the profile and around the axis;
## repeat a point with a new colour to get a crisp colour band.
func lathe(xf: Transform3D, profile: Array, colors: Array, seg := 12, block := true, phase := 0.0) -> void:
	var n := profile.size()
	var pn: Array[Vector2] = [] # outward normal in (r, y) at each point
	for i in n:
		var a: Vector2 = profile[maxi(i - 1, 0)]
		var b: Vector2 = profile[mini(i + 1, n - 1)]
		var t := b - a
		if t.length() < 1e-6:
			t = (profile[mini(i + 2, n - 1)] as Vector2) - (profile[maxi(i - 2, 0)] as Vector2)
		pn.append(Vector2(t.y, -t.x).normalized() if t.length() > 1e-6 else Vector2(0, 1))
	var rmax := 0.0
	var ymax := 0.0
	for i in n - 1:
		var p0: Vector2 = profile[i]
		var p1: Vector2 = profile[i + 1]
		rmax = maxf(rmax, maxf(p0.x, p1.x))
		ymax = maxf(ymax, maxf(p0.y, p1.y))
		if p0.is_equal_approx(p1):
			continue
		for k in seg:
			var a0 := phase + TAU * k / seg
			var a1 := phase + TAU * (k + 1) / seg
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var v := [xf * (d0 * p0.x + Vector3.UP * p0.y), xf * (d1 * p0.x + Vector3.UP * p0.y),
				xf * (d1 * p1.x + Vector3.UP * p1.y), xf * (d0 * p1.x + Vector3.UP * p1.y)]
			var nn := [d0 * pn[i].x + Vector3.UP * pn[i].y, d1 * pn[i].x + Vector3.UP * pn[i].y,
				d1 * pn[i + 1].x + Vector3.UP * pn[i + 1].y, d0 * pn[i + 1].x + Vector3.UP * pn[i + 1].y]
			for m in 4:
				nn[m] = (xf.basis * (nn[m] as Vector3)).normalized()
			var c := [colors[i], colors[i], colors[i + 1], colors[i + 1]]
			_tri_n(v[0], v[1], v[2], nn[0], nn[1], nn[2], c[0], c[1], c[2])
			_tri_n(v[0], v[2], v[3], nn[0], nn[2], nn[3], c[0], c[2], c[3])
	if block:
		blockers.append(xf * AABB(Vector3(-rmax, 0, -rmax), Vector3(2 * rmax, ymax, 2 * rmax)))


## Triangle with per-vertex normals; winding follows their average.
func _tri_n(p: Vector3, q: Vector3, r: Vector3, np: Vector3, nq: Vector3, nr: Vector3,
		cp: Color, cq: Color, cr: Color) -> void:
	var face := (q - p).cross(r - p)
	if face.length_squared() < 1e-14:
		return
	if face.dot(np + nq + nr) > 0.0:
		var t := q; q = r; r = t
		var tn := nq; nq = nr; nr = tn
		var tc := cq; cq = cr; cr = tc
	st.set_normal(np); st.set_color(cp); st.add_vertex(p)
	st.set_normal(nq); st.set_color(cq); st.add_vertex(q)
	st.set_normal(nr); st.set_color(cr); st.add_vertex(r)
	_count += 1


## The batch as a standalone mesh (for objects that move, such as bottles).
func to_mesh() -> ArrayMesh:
	return st.commit()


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
