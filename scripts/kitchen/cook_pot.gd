@tool
class_name CookPot
extends Selectable
## The anchor: a steel stock pot on the stove (a child of the Island node in the scene). What is inside changes colour as ingredients
## go in. Origin at the centre of the pot's base. Bubbles are decoration (not parts), so the
## mini pot shows only the pot and its contents.

const RIM_Y := 0.24
const CONTENT_Y := 0.17
const CONTENT_R := 0.158
const INNER_R := 0.16
const STEEL := Color(0.72, 0.73, 0.75)
const START := Color(0.82, 0.8, 0.72) # simmering water

var pot: MeshInstance3D
var contents: MeshInstance3D
var contents_material: StandardMaterial3D
var contents_color := START
var excitement := 0.0
var _bubbles: Array[MeshInstance3D] = []
var _bubble_t: Array[float] = []
var _bubble_material: StandardMaterial3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	object_id = "pot"
	is_anchor = true
	name = "Pot"
	_rng.seed = 5
	var mb := MeshBatch.new()
	var profile := [Vector2(0, 0), Vector2(0.16, 0.0), Vector2(0.172, 0.01), Vector2(0.172, 0.225),
		Vector2(0.18, 0.232), Vector2(0.18, 0.24), Vector2(0.165, 0.24), Vector2(0.162, 0.2), Vector2(0.162, 0.15),
		Vector2(0.0, 0.15)]
	var colors := []
	for p: Vector2 in profile:
		colors.append(MeshBatch.shade(STEEL, lerpf(0.7, 1.0, p.y / RIM_Y)) if p.x >= 0.165 or p.y == 0.0
			else STEEL.darkened(0.45))
	mb.lathe(Transform3D.IDENTITY, profile, colors, 24, false)
	for s in [-1.0, 1.0]:
		mb.box_at(Vector3(s * 0.2, 0.2, 0), Vector3(0.06, 0.02, 0.05), Color(0.2, 0.2, 0.22), 0.9, false)
		mb.box_at(Vector3(s * 0.176, 0.2, 0), Vector3(0.012, 0.035, 0.035), STEEL.darkened(0.2), 0.9, false)
	var m := MeshBatch.material()
	m.roughness = 0.35
	m.metallic_specular = 0.0 if DebugFlags.off("specular") else 0.6
	pot = add_part(mb.to_mesh(), Transform3D.IDENTITY, m, "Pot")

	var cb := MeshBatch.new()
	cb.lathe(Transform3D.IDENTITY, [Vector2(CONTENT_R, CONTENT_Y), Vector2(0.0, CONTENT_Y + 0.004)],
		[Color.WHITE, Color.WHITE], 24, false)
	contents_material = StandardMaterial3D.new()
	contents_material.roughness = 0.3
	contents_material.emission_enabled = true
	contents_material.emission_energy_multiplier = 0.25
	contents = add_part(cb.to_mesh(), Transform3D.IDENTITY, contents_material, "Contents")
	_bubble_material = StandardMaterial3D.new()
	set_contents(START)
	update_bounds(pot.mesh)

	if DebugFlags.off("bubbles"):
		return
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 8
	sphere.rings = 4
	for i in 7:
		var b := MeshInstance3D.new()
		b.mesh = sphere
		b.material_override = _bubble_material
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
		_bubbles.append(b)
		_bubble_t.append(_rng.randf())


func outline_mesh() -> Mesh:
	return pot.mesh


func set_contents(c: Color) -> void:
	contents_color = c
	contents_material.albedo_color = c
	contents_material.emission = c
	_bubble_material.albedo_color = c.lightened(0.3)


## World point on the surface of the contents below `p`.
func surface_below(p: Vector3) -> Vector3:
	var local := to_local(p)
	return to_global(Vector3(local.x, CONTENT_Y + 0.005, local.z))


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	excitement = maxf(0.0, excitement - delta * 0.6)
	var speed := 0.4 + excitement * 1.5
	for i in _bubbles.size():
		_bubble_t[i] += delta * speed * (0.7 + 0.1 * (i % 4))
		if _bubble_t[i] >= 1.0:
			_bubble_t[i] -= 1.0
			var a := _rng.randf() * TAU
			var r := sqrt(_rng.randf()) * (CONTENT_R - 0.03)
			_bubbles[i].position = Vector3(cos(a) * r, CONTENT_Y, sin(a) * r)
		var t := _bubble_t[i]
		# Never exactly zero: a zero-scale basis cannot be inverted for lighting.
		var s := maxf(0.004, (0.006 + 0.005 * (i % 3)) * sin(t * PI) * (1.0 + excitement))
		_bubbles[i].scale = Vector3(s, s * 0.7, s) * 2.0
		_bubbles[i].position.y = CONTENT_Y + 0.003 + t * 0.008
