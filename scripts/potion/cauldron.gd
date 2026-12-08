class_name Cauldron
extends Selectable
## The anchor: an iron cauldron whose brew changes colour with every ingredient poured in.
## Its origin is the centre of the pot's base. Bubbles and steam are decoration
## (not parts), so the mini cauldron shows only the pot and the brew.

const RIM_Y := 0.36
const LIQUID_Y := 0.3
const LIQUID_R := 0.178
const IRON := Color(0.17, 0.17, 0.19)
const LIP := Color(0.3, 0.28, 0.27)
const INSIDE := Color(0.08, 0.08, 0.09)
const START_BREW := Color(0.6, 0.55, 0.72)

var pot: MeshInstance3D
var brew: MeshInstance3D
var brew_material: StandardMaterial3D
var brew_color := START_BREW
var _bubbles: Array[MeshInstance3D] = []
var _bubble_t: Array[float] = []
var _bubble_material: StandardMaterial3D
var _rng := RandomNumberGenerator.new()
## Extra bubbling after a pour, decays to 0.
var excitement := 0.0


func _ready() -> void:
	object_id = "cauldron"
	is_anchor = true
	name = "Cauldron"
	_rng.seed = 11
	var mb := MeshBatch.new()
	var outer := [Vector2(0, 0), Vector2(0.1, 0.0), Vector2(0.17, 0.04), Vector2(0.205, 0.11), Vector2(0.212, 0.18),
		Vector2(0.2, 0.26), Vector2(0.182, 0.31), Vector2(0.178, 0.328)]
	var lip := [Vector2(0.178, 0.328), Vector2(0.2, 0.342), Vector2(0.2, 0.36), Vector2(0.168, 0.36), Vector2(0.163, 0.345)]
	var inner := [Vector2(0.163, 0.345), Vector2(0.172, 0.3), Vector2(0.19, 0.24), Vector2(0.0, 0.24)]
	var profile := []
	var colors := []
	for p in outer:
		profile.append(p)
		colors.append(MeshBatch.shade(IRON, lerpf(0.6, 1.0, (p as Vector2).y / RIM_Y)))
	for p in lip:
		profile.append(p)
		colors.append(LIP)
	for p in inner:
		profile.append(p)
		colors.append(INSIDE)
	mb.lathe(Transform3D.IDENTITY, profile, colors, 20, false)
	# Two ring handles and three stubby feet.
	for s in [-1.0, 1.0]:
		mb.box(Transform3D(Basis.IDENTITY, Vector3(s * 0.235, 0.29, 0)), Vector3(0.012, 0.05, 0.05), IRON, 0.8, false)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		mb.cylinder(Transform3D(Basis.IDENTITY, Vector3(cos(a) * 0.12, -0.03, sin(a) * 0.12)), 0.022, 0.03, 0.05, IRON, 8, 0.7, true, false)
	var pot_material := MeshBatch.material()
	pot_material.roughness = 0.55
	pot_material.metallic_specular = 0.5
	pot = add_part(mb.to_mesh(), Transform3D.IDENTITY, pot_material, "Pot")

	var lb := MeshBatch.new()
	lb.lathe(Transform3D.IDENTITY, [Vector2(LIQUID_R, LIQUID_Y), Vector2(0.0, LIQUID_Y + 0.004)],
		[Color.WHITE, Color.WHITE], 20, false)
	brew_material = StandardMaterial3D.new()
	brew_material.roughness = 0.2
	brew_material.emission_enabled = true
	brew_material.emission_energy_multiplier = 0.9
	brew = add_part(lb.to_mesh(), Transform3D.IDENTITY, brew_material, "Brew")
	set_brew(START_BREW)
	update_bounds(pot.mesh)

	_bubble_material = StandardMaterial3D.new()
	_bubble_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 8
	sphere.rings = 4
	for i in (0 if DebugFlags.off("bubbles") else 9):
		var b := MeshInstance3D.new()
		b.mesh = sphere
		b.material_override = _bubble_material
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
		_bubbles.append(b)
		_bubble_t.append(_rng.randf())


func outline_mesh() -> Mesh:
	return pot.mesh


func set_brew(c: Color) -> void:
	brew_color = c
	brew_material.albedo_color = c
	brew_material.emission = c
	if _bubble_material != null:
		_bubble_material.albedo_color = c.lightened(0.35)


## World point at the brew surface below `p`.
func surface_below(p: Vector3) -> Vector3:
	var local := to_local(p)
	return to_global(Vector3(local.x, LIQUID_Y + 0.005, local.z))


func _process(delta: float) -> void:
	excitement = maxf(0.0, excitement - delta * 0.5)
	brew_material.emission_energy_multiplier = 1.1 + 0.15 * sin(Time.get_ticks_msec() * 0.003) + excitement * 1.2
	var speed := 0.35 + excitement * 1.6
	for i in _bubbles.size():
		_bubble_t[i] += delta * speed * (0.7 + 0.1 * (i % 4))
		if _bubble_t[i] >= 1.0:
			_bubble_t[i] -= 1.0
			var a := _rng.randf() * TAU
			var r := sqrt(_rng.randf()) * (LIQUID_R - 0.04)
			_bubbles[i].position = Vector3(cos(a) * r, LIQUID_Y, sin(a) * r)
		# A bubble swells up through the surface, then pops.
		var t := _bubble_t[i]
		var s := (0.008 + 0.018 * (i % 3) * 0.5) * sin(t * PI) * (1.0 + excitement)
		_bubbles[i].scale = Vector3(s, s * 0.7, s) * 2.0
		_bubbles[i].position.y = LIQUID_Y + 0.004 + t * 0.01
