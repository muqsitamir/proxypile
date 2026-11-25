class_name RayPointer
extends Node3D
## Thin selection ray for one hand. Hovers the selectable nearest to the ray,
## snapping to the closest one within a small cone (PPConfig.SELECT_CONE_DEG).
## Candidates come from a Callable returning Array of Node3D that provide
## world_bounds_center() / world_bounds_radius() and set_hovered(bool).

signal hover_changed(target: Node3D)

var input: HandInput
var candidates: Callable
var hovered: Node3D = null
var enabled := true:
	set(v):
		enabled = v
		if not v:
			_set_hover(null)
		visible = v

var _beam: MeshInstance3D
var _dot: MeshInstance3D
var _material: StandardMaterial3D


func _init() -> void:
	top_level = true


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = Color(1, 1, 1, 0.55)
	_material.no_depth_test = false
	var box := BoxMesh.new()
	box.size = Vector3(0.0025, 0.0025, 1.0)
	_beam = MeshInstance3D.new()
	_beam.mesh = box
	_beam.material_override = _material
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 8
	sphere.rings = 4
	_dot = MeshInstance3D.new()
	_dot.mesh = sphere
	_dot.material_override = _material
	_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dot)


func _process(_delta: float) -> void:
	if not enabled or input == null or not input.is_tracking():
		_beam.visible = false
		_dot.visible = false
		_set_hover(null)
		return
	var aim := input.aim_transform()
	var o := aim.origin
	var dir := -aim.basis.z.normalized()
	var target := pick(o, dir)
	_set_hover(target)
	var length := PPConfig.RAY_LENGTH
	if target != null:
		length = (target.call("world_bounds_center") - o).dot(dir)
	global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.BACK), o)
	_beam.visible = true
	_beam.scale = Vector3(1, 1, length)
	_beam.position = Vector3(0, 0, -length / 2)
	_dot.visible = target != null
	_dot.position = Vector3(0, 0, -length)
	var d := maxf(length, 0.3) * 0.006
	_dot.scale = Vector3.ONE * d


## The best candidate for a ray, or null. Exact hits (ray through the bounding sphere)
## win; otherwise the nearest within the snap cone.
func pick(o: Vector3, dir: Vector3) -> Node3D:
	if not candidates.is_valid():
		return null
	var best: Node3D = null
	var best_score := INF
	var best_center := INF
	var cone := deg_to_rad(PPConfig.SELECT_CONE_DEG)
	for c: Node3D in candidates.call():
		if not c.is_visible_in_tree():
			continue
		var v: Vector3 = c.call("world_bounds_center") - o
		var dist := v.length()
		if dist < 0.02 or v.dot(dir) <= 0.0:
			continue
		var r: float = c.call("world_bounds_radius")
		var ang_center := v.angle_to(dir)
		var score := maxf(0.0, ang_center - atan(r / dist))
		if score > cone:
			continue
		if score < best_score - 1e-6 or (absf(score - best_score) <= 1e-6 and ang_center < best_center):
			best = c
			best_score = score
			best_center = ang_center
	return best


func _set_hover(t: Node3D) -> void:
	if t == hovered:
		return
	if is_instance_valid(hovered):
		hovered.call("set_hovered", false)
	hovered = t
	if t != null:
		t.call("set_hovered", true)
	hover_changed.emit(t)
