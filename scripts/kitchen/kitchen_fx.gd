class_name KitchenFX
extends Node3D
## Feedback visuals for the kitchen pilot: a short word of praise popping out of the pot after each ingredient, a
## "SERVED!" banner and confetti when a dish is done. All unshaded, no lights.
## The same feedback in every condition, and none of it about speed.

const PRAISE := ["Nice!", "Yum!", "Perfect!", "Tasty!", "Lovely!", "Great!", "Bravo!", "Smells good!"]
const PRAISE_COLORS := [Color(1.0, 0.82, 0.35), Color(0.55, 0.9, 0.6), Color(1.0, 0.6, 0.7), Color(0.6, 0.85, 1.0)]

var camera: Node3D
var _popups: Array[Dictionary] = []
var _confetti: CPUParticles3D
var _praise_i := 0


func _ready() -> void:
	_confetti = _make_confetti()


# --- Pop-up text ---

## A word of praise rising out of the pot.
func praise(at: Vector3) -> void:
	var word: String = PRAISE[_praise_i % PRAISE.size()]
	var col: Color = PRAISE_COLORS[_praise_i % PRAISE_COLORS.size()]
	_praise_i += 1
	popup(at, word, col, 80, 1.1, "", 0.06)


func banner(at: Vector3, title: String, sub: String) -> void:
	popup(at, title, Color(1.0, 0.85, 0.35), 150, 2.6, sub)


func popup(at: Vector3, text: String, col: Color, size: int, life: float, sub := "", rise := 0.18) -> void:
	var l := Label3D.new()
	l.text = text if sub == "" else "%s\n%s" % [text, sub]
	l.font_size = size
	l.pixel_size = 0.0012
	l.modulate = col
	l.outline_size = maxi(10, size / 7)
	l.outline_modulate = Color(0.18, 0.1, 0.06)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 7
	l.outline_render_priority = 6
	l.shaded = false
	l.top_level = true
	add_child(l)
	l.global_position = at
	_popups.append({"label": l, "from": at, "t": 0.0, "life": life, "rise": rise})


func _process(delta: float) -> void:
	for p in _popups.duplicate():
		p["t"] = float(p["t"]) + delta
		var t: float = p["t"]
		var life: float = p["life"]
		var l: Label3D = p["label"]
		# Pop in with a little overshoot, drift up, fade out.
		var s := 1.0
		if t < 0.25:
			var k := t / 0.25
			s = 1.0 + sin(k * PI) * 0.25
			s *= minf(1.0, k * 1.6)
		l.scale = Vector3.ONE * maxf(s, 0.01)
		l.global_position = (p["from"] as Vector3) + Vector3.UP * (float(p["rise"]) * minf(t / life, 1.0))
		var fade := clampf((life - t) / 0.35, 0.0, 1.0)
		l.modulate.a = fade
		l.outline_modulate.a = fade
		if t >= life:
			l.queue_free()
			_popups.erase(p)


# --- Confetti ---

func confetti(at: Vector3) -> void:
	_confetti.global_position = at
	_confetti.restart()
	_confetti.emitting = true


func _make_confetti() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	if DebugFlags.off("particles"):
		p.visible = false
	p.amount = 140
	p.lifetime = 2.6
	p.one_shot = true
	p.explosiveness = 0.92
	p.emitting = false
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(0.03, 0.018)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	p.mesh = q
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.08
	p.direction = Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, -2.2, 0)
	p.damping_min = 1.2
	p.damping_max = 2.0
	p.particle_flag_rotate_y = true
	p.angular_velocity_min = -540.0
	p.angular_velocity_max = 540.0
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	g.colors = PackedColorArray([Color(0.95, 0.4, 0.35), Color(1.0, 0.8, 0.3), Color(0.35, 0.7, 0.7),
		Color(0.95, 0.55, 0.7), Color(0.55, 0.75, 0.45), Color(0.98, 0.95, 0.9)])
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	p.color_initial_ramp = g
	add_child(p)
	return p
