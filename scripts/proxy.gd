class_name Proxy
extends Node3D
## A small (0.6x), semi-transparent, haloed copy of a far object, held in a hand.
## Its pose relative to other proxies drives the far objects (see ProxyManager).

enum State { HELD, PARKED, FLYING, FADING }

var source: Selectable
var state := State.HELD
## Hand currently holding it ("" when parked).
var hand := ""
## Hand pose -> proxy pose while held.
var grab_offset := Transform3D.IDENTITY
## Held, but no longer moves its real object (the world let the object go, e.g. after it was
## used). Cleared when the proxy is grabbed again.
var spent := false
var halo: Halo
var arc: ProxyArc
var ghost: Ghost # anchor proxy only: mirrors the current world ghost
var _materials: Array[StandardMaterial3D] = []
var _material_sources: Array[MeshInstance3D] = []
var _opacity := 1.0
var _fly_from := Transform3D.IDENTITY
var _fly_t := 0.0


func _init() -> void:
	top_level = true


func build(p_source: Selectable) -> void:
	source = p_source
	name = "Proxy_" + source.object_id
	for p in source.proxy_parts():
		mirror_part(p)
	halo = Halo.new()
	add_child(halo)
	halo.fit(source.halo_bounds(), source.outline_mesh())
	arc = ProxyArc.new()
	add_child(arc)
	if source.is_anchor:
		ghost = Ghost.new()
		add_child(ghost)
	set_opacity(1.0)


func mirror_part(part: MeshInstance3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = part.mesh
	mi.transform = part.transform
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := (part.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	material.albedo_color.a = source.proxy_alpha() * _opacity
	material.next_pass = null
	mi.material_override = material
	_materials.append(material)
	_material_sources.append(part)
	add_child(mi)


## Copy colour changes of the source (such as a cauldron's brew) onto this copy.
func sync_colors() -> void:
	for i in _materials.size():
		var src := _material_sources[i].material_override as StandardMaterial3D
		if src == null:
			continue
		_materials[i].albedo_color = Color(src.albedo_color, _materials[i].albedo_color.a)
		_materials[i].emission = src.emission


## Local point that is placed at the hold position (see Selectable.hold_anchor).
func hold_anchor() -> Vector3:
	return source.hold_anchor()


## Scaled copy of the source's world orientation (the house is level), with hold_anchor() at `point`.
func place_at(point: Vector3) -> void:
	var b := source.global_transform.basis.orthonormalized().scaled_local(Vector3.ONE * PPConfig.PROXY_SCALE)
	global_transform = Transform3D(b, point - b * hold_anchor())


func world_bounds_center() -> Vector3:
	return global_transform * source.bounds_center


func world_bounds_radius() -> float:
	return source.bounds_radius * PPConfig.PROXY_SCALE


## Ray hover on a parked proxy (permanent mode).
func set_hovered(h: bool) -> void:
	halo.set_color(halo.color, 1.8 if h else 1.0)


func set_halo(c: Color) -> void:
	if c != halo.color:
		halo.set_color(c, halo.width)


func set_opacity(a: float) -> void:
	_opacity = a
	for m in _materials:
		m.albedo_color.a = source.proxy_alpha() * a
	halo.set_opacity(a)
	arc.color.a = (0.55 if state != State.PARKED else 0.2) * a


func start_fly(from: Transform3D) -> void:
	state = State.FLYING
	_fly_from = from
	_fly_t = 0.0


## Advances the fly-to-hand tween; returns true when it has arrived.
func step_fly(delta: float, target: Transform3D) -> bool:
	_fly_t = minf(_fly_t + delta / PPConfig.PROXY_FLY_S, 1.0)
	var t := smoothstep(0.0, 1.0, _fly_t)
	var q := _fly_from.basis.orthonormalized().get_rotation_quaternion().slerp(
		target.basis.orthonormalized().get_rotation_quaternion(), t)
	var b := Basis(q).scaled_local(Vector3.ONE * PPConfig.PROXY_SCALE)
	global_transform = Transform3D(b, _fly_from.origin.lerp(target.origin, t))
	return _fly_t >= 1.0


func update_arc() -> void:
	arc.update_arc(world_bounds_center(), source.world_bounds_center())


## Mirror the world ghost (child of the anchor) onto the anchor proxy.
func sync_ghost(world_ghost: Ghost) -> void:
	if ghost == null or world_ghost == null:
		return
	if world_ghost.visible:
		ghost.show_mesh(world_ghost.body.mesh, world_ghost.transform)
	else:
		ghost.hide_ghost()
