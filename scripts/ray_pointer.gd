class_name RayPointer
extends Node3D
## Direct hits take priority. Aim assistance for far objects scales with ray distance.

signal hover_changed(target: Node3D)

var input: HandInput
var candidates: Callable
var hovered: Node3D = null
## Distance from the ray origin to where the last pick() hit its result (-1 for an assisted
## pick, which hit nothing directly).
var hit_distance := -1.0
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
		# Exact-shape targets: the dot sits where the ray really meets the object.
		if hit_distance > 0.0 and target.has_method("shape_hit_local"):
			length = hit_distance
	global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.BACK), o)
	_beam.visible = true
	_beam.scale = Vector3(1, 1, length)
	_beam.position = Vector3(0, 0, -length / 2)
	_dot.visible = target != null
	_dot.position = Vector3(0, 0, -length)
	var d := clampf(length * 0.006, 0.002, 0.009)
	_dot.scale = Vector3.ONE * d


static func source_of(candidate: Node3D) -> Selectable:
	if candidate is Selectable:
		return candidate
	return (candidate as Proxy).source


## Parked brick proxies are direct hits only. Shelf assistance uses a fixed
## physical radius around each brick centre to keep adjacent slots distinct.
func pick(o: Vector3, dir: Vector3) -> Node3D:
	if not candidates.is_valid():
		return null
	var best: Node3D = null
	var nearest := INF
	var assisted: Node3D = null
	var best_angle := INF
	var end := o + dir * PPConfig.RAY_LENGTH
	hit_distance = -1.0
	for c: Node3D in candidates.call():
		if not c.is_visible_in_tree():
			continue
		var source := source_of(c)
		var inv := c.global_transform.affine_inverse()
		var local_origin := inv * o
		var box := source.local_bounds
		var hit = local_origin if box.has_point(local_origin) else box.intersects_segment(local_origin, inv * end)
		# Objects that know their exact shape refine the box hit (e.g. kitchen pantry items).
		if hit != null and c.has_method("shape_hit_local"):
			hit = c.call("shape_hit_local", local_origin, inv * end)
		if hit != null:
			var depth := o.distance_to(c.global_transform * Vector3(hit))
			if depth < nearest:
				best = c
				nearest = depth
				hit_distance = depth
		elif c is Selectable or source.is_anchor:
			var v: Vector3 = c.call("world_bounds_center") - o
			var distance := v.length()
			if v.dot(dir) <= 0.0 or distance > PPConfig.RAY_LENGTH:
				continue
			var angle := v.angle_to(dir)
			var allowance := atan(source.assist_radius / distance)
			if source.is_anchor:
				angle = maxf(0.0, angle - atan(float(c.call("world_bounds_radius")) / distance))
				allowance = deg_to_rad(PPConfig.ANCHOR_CONE_DEG)
			if angle <= allowance and angle < best_angle:
				assisted = c
				best_angle = angle
	if best == null:
		hit_distance = -1.0
	return best if best != null else assisted


func _set_hover(t: Node3D) -> void:
	if t == hovered:
		return
	if is_instance_valid(hovered):
		hovered.call("set_hovered", false)
	hovered = t
	if t != null:
		t.call("set_hovered", true)
	hover_changed.emit(t)
