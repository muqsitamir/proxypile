@tool
class_name KitchenPiece
extends Node3D
## Base for a piece of kitchen furniture drawn from code: everything it adds to `solid` and
## `glow` is merged into two meshes (two draw calls), built in _ready both in the game and in
## the Godot editor, so you can see the piece and move its node in the 3D view.
## halo() adds soft additive glows (lamps, bulbs) and shadow() soft dark blobs on the floor or
## a shelf (contact shadows; the scene has no real shadows), one more mesh each.
## Coordinates in build() are local to this node.

const CREAM := Color(0.93, 0.89, 0.8)
const OAK := Color(0.66, 0.48, 0.3)
const DARK_OAK := Color(0.44, 0.3, 0.19)
const SAGE := Color(0.5, 0.6, 0.48)
const STEEL := Color(0.72, 0.73, 0.75)
const DARK := Color(0.18, 0.18, 0.2)
const BRASS := Color(0.8, 0.65, 0.35)
const LEAF := [Color(0.3, 0.55, 0.28), Color(0.38, 0.62, 0.3), Color(0.26, 0.48, 0.25)]

var solid: MeshBatch
var glow: MeshBatch
## Local AABBs of every solid piece that could block a sightline (see world_blockers()).
var blockers: Array[AABB] = []
var _built: Array[Node] = []
var _halo: SurfaceTool
var _halo_n := 0
var _shade: SurfaceTool
var _shade_n := 0
var _edge: SurfaceTool
var _edge_n := 0


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	for n in _built:
		if is_instance_valid(n):
			n.queue_free()
	_built.clear()
	solid = MeshBatch.new()
	glow = MeshBatch.new()
	_halo = SurfaceTool.new()
	_halo.begin(Mesh.PRIMITIVE_TRIANGLES)
	_halo_n = 0
	_shade = SurfaceTool.new()
	_shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	_shade_n = 0
	_edge = SurfaceTool.new()
	_edge.begin(Mesh.PRIMITIVE_TRIANGLES)
	_edge_n = 0
	build()
	blockers = solid.blockers.duplicate()
	if not solid.is_empty():
		_built.append(solid.commit(self, MeshBatch.material(), "Solid"))
	if not glow.is_empty():
		_built.append(glow.commit(self, MeshBatch.material(true), "Glow"))
	if _shade_n > 0:
		_built.append(_commit_soft(_shade, soft_material(false), "Shadows"))
	if _edge_n > 0:
		_built.append(_commit_soft(_edge, edge_material(), "EdgeShade"))
	if _halo_n > 0:
		_built.append(_commit_soft(_halo, soft_material(true), "Halos"))


## Override: add geometry to `solid` and `glow`, in this node's local space.
func build() -> void:
	pass


## Adds a generated child that is rebuilt with the piece (not saved into the scene file).
func add_built(n: Node) -> void:
	add_child(n)
	_built.append(n)


## Blocking boxes in world space (for the sightline checks in the self-test).
func world_blockers() -> Array[AABB]:
	var out: Array[AABB] = []
	for b in blockers:
		out.append(global_transform * b)
	return out


## A soft round glow (local `c`, `size` across), facing the seat or along `facing` (local).
func halo(c: Vector3, size: float, col: Color, facing := Vector3.ZERO, height := -1.0) -> void:
	var n := facing
	if n == Vector3.ZERO:
		n = (to_local(Vector3(0, 1.2, 0)) - c).normalized() if is_inside_tree() else Vector3.BACK
	var right := Vector3.UP.cross(n)
	right = right.normalized() if right.length() > 0.1 else Vector3.RIGHT
	var up := n.cross(right).normalized()
	_soft_quad(_halo, c, right * size / 2, up * (height if height > 0 else size) / 2, n, col)
	_halo_n += 1


## A soft dark ellipse lying flat at local `c` (radii rx along X, rz along Z).
func shadow(c: Vector3, rx: float, rz: float, alpha := 0.35) -> void:
	_soft_quad(_shade, c + Vector3.UP * 0.003, Vector3.RIGHT * rx, Vector3.BACK * rz, Vector3.UP, Color(0.1, 0.07, 0.05, alpha))
	_shade_n += 1


## Soft shading in a corner of the room: a strip from the edge a..b (full `alpha`) fading
## to nothing `width` along `inward` (fake ambient occlusion where floor meets wall).
func edge_shade(a: Vector3, b: Vector3, inward: Vector3, width: float, alpha := 0.22) -> void:
	var n := inward.cross(b - a).normalized()
	# Two bands, so the shade falls off quickly near the edge and then fades out softly.
	var bands := [[0.0, alpha], [0.3, alpha * 0.35], [1.0, 0.0]]
	for i in 2:
		var w0: float = bands[i][0] * width
		var w1: float = bands[i + 1][0] * width
		var c0 := Color(0.12, 0.08, 0.05, bands[i][1])
		var c1 := Color(0.12, 0.08, 0.05, bands[i + 1][1])
		var pts := [a + inward * w0, b + inward * w0, b + inward * w1, a + inward * w1]
		var cols := [c0, c0, c1, c1]
		for idx in [0, 1, 2, 0, 2, 3]:
			_edge.set_color(cols[idx])
			_edge.set_normal(n)
			_edge.add_vertex(pts[idx])
	_edge_n += 1


static var _edge_mat: StandardMaterial3D


static func edge_material() -> StandardMaterial3D:
	if _edge_mat == null:
		_edge_mat = StandardMaterial3D.new()
		_edge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_edge_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_edge_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_edge_mat.vertex_color_use_as_albedo = true
		_edge_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_edge_mat.render_priority = -1
	return _edge_mat


func _soft_quad(st: SurfaceTool, c: Vector3, hx: Vector3, hy: Vector3, n: Vector3, col: Color) -> void:
	var pts := [c - hx - hy, c + hx - hy, c + hx + hy, c - hx + hy]
	var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for idx in [0, 2, 1, 0, 3, 2]:
		st.set_color(col)
		st.set_uv(uvs[idx])
		st.set_normal(n)
		st.add_vertex(pts[idx])


func _commit_soft(st: SurfaceTool, mat: Material, node_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Radial-gradient material: additive for glows, alpha-blended for shadows. Shared.
static var _soft_mats := {}


static func soft_material(additive: bool) -> StandardMaterial3D:
	if _soft_mats.has(additive):
		return _soft_mats[additive]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.render_priority = -1 if not additive else 0
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.4 if additive else 0.55, Color(1, 1, 1, 0.35 if additive else 0.7))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	m.albedo_texture = tex
	_soft_mats[additive] = m
	return m
