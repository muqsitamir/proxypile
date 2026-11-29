class_name Selectable
extends Node3D
## Something the participant can select from afar with the ray and manipulate through a proxy.

## Stable id used in the logs ("baseplate", "B01" ...).
var object_id := ""
## Meshes that make up the object, in this node's local space. Proxies copy these.
var parts: Array[MeshInstance3D] = []
## Local-space bounding sphere, used by ray selection.
var bounds_center := Vector3.ZERO
var bounds_radius := 0.05
## Task halo (anchor / target / in zone). Hover is layered on top.
var halo: Halo
## Local AABB of all parts.
var local_bounds := AABB()
var task_halo := Color(0, 0, 0, 0)
var hovered := false


func add_part(mesh: Mesh, xform: Transform3D, material: Material, part_name := "Part") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.transform = xform
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	parts.append(mi)
	return mi


## Recompute the bounding sphere from the parts' AABBs.
func update_bounds(outline: Mesh = null) -> void:
	var box := AABB()
	var first := true
	for p in parts:
		var b: AABB = p.transform * p.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	local_bounds = box
	bounds_center = box.get_center()
	bounds_radius = box.size.length() / 2.0
	if halo == null:
		halo = Halo.new()
		add_child(halo)
	halo.fit(halo_bounds(), outline)


## Box the halo is drawn around. Defaults to the whole object.
func halo_bounds() -> AABB:
	return local_bounds


func world_bounds_center() -> Vector3:
	return global_transform * bounds_center


func world_bounds_radius() -> float:
	return bounds_radius * global_transform.basis.get_scale().x


func set_task_halo(c: Color) -> void:
	task_halo = c
	_apply_halo()


func set_hovered(h: bool) -> void:
	if h == hovered:
		return
	hovered = h
	_apply_halo()


func _apply_halo() -> void:
	if hovered and task_halo.a == 0.0:
		halo.set_color(PPConfig.HALO_HOVER, 1.0)
	elif hovered:
		halo.set_color(task_halo, 1.8)
	else:
		halo.set_color(task_halo, 1.0)
