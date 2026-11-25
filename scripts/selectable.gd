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
func update_bounds() -> void:
	var box := AABB()
	var first := true
	for p in parts:
		var b: AABB = p.transform * p.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	bounds_center = box.get_center()
	bounds_radius = box.size.length() / 2.0


func world_bounds_center() -> Vector3:
	return global_transform * bounds_center


func world_bounds_radius() -> float:
	return bounds_radius * global_transform.basis.get_scale().x
