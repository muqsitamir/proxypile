@tool
class_name KitchenCritters
extends KitchenPiece
## Small cute touches that live round the edges of the room, never between the seat and the
## pot or pantry:
## - a mouse hole in the right wall's beadboard; a little mouse peeks out now and then, and
##   every time a dish is served,
## - a bluebird that lives on the window sill: hops, pecks, looks round and flutters over
##   the herb pots from one stretch of sill to another,
## - a patch of sunlight on the floor under the window with dust motes drifting in it,
## - two macrame hanging plants with trailing vines that sway gently,
## - a round braided rug on the right side of the floor,
## - a goldfish bowl on a little side table by the right wall (the fish swims laps, bubbles
##   rise; point at the bowl and press the trigger and it darts round in a panic until you
##   look away),
## - a smiling sunflower in the back-left corner that nods gently.
## Nothing here is a sightline blocker. Sounds go through the `sound` signal (KitchenLab
## plays them), so the pieces stay silent in the editor.

signal sound(id: String)

const X0 := KitchenRoom.X0
const X1 := KitchenRoom.X1
const H := KitchenRoom.H

const MOUSE_Z := -2.3
const MOUSE_C := Color(0.66, 0.64, 0.67)
const PINK := Color(0.98, 0.62, 0.68)
const BIRD := Color(0.32, 0.58, 0.92)
const BIRD_DARK := Color(0.22, 0.42, 0.75)
const BELLY := Color(0.99, 0.93, 0.8)
const BEAK := Color(1.0, 0.62, 0.2)
## Window sill: inside edge of the sill and its top. The bird stays on it the whole time,
## in one of the free stretches between the herb pots (z ranges).
const SILL_X := X0 + 0.1
const SILL_Y := 1.0
const SILL_SPOTS := [Vector2(-2.82, -2.64), Vector2(-2.44, -2.1), Vector2(-1.9, -1.56), Vector2(-1.34, -1.2)]

var _mouse: Node3D
var _mouse_t := -1.0 # seconds into a peek; < 0 while hidden
var _mouse_wait := 8.0
var _bird: Node3D
var _wings: Array[Node3D] = []
var _bird_state := 0 # 0 on the sill, 1 fluttering to another stretch
var _bird_t := 0.0
var _bird_stay := 5.0
var _bird_spot := 2
var _bird_z := -1.75
var _fly_from := -1.75
var _fly_to := -1.75
var _hop_from := -1.75
var _hop_to := -1.75
var _hop_t := 1.0
var _hop_wait := 1.5
var _hangers: Array[Node3D] = []
var _fish: Node3D
var _fish_tail: Node3D
var _bubbles: CPUParticles3D
## The fish panics (darts round the bowl) while someone points at the bowl after pressing
## the trigger on it (KitchenLab calls set_fish_panic).
var _panic := false
var _panic_k := 0.0 # 0 calm .. 1 frantic, eased
var _fish_a := 0.0
var _fish_r := 0.06
var _fish_y := 0.0
var _dart_t := 0.0
var _flower_head: Node3D
var _rng := RandomNumberGenerator.new()
var _t := 0.0


func _init() -> void:
	add_to_group("kitchen_cheer")


func build() -> void:
	_rng.randomize()
	_hangers.clear()
	_wings.clear()
	_rug(Vector3(2.15, 0, 0.45), 0.72)
	_mouse_hole()
	_sunbeam()
	_bird_build()
	_hanging_plant(Vector3(-3.05, H, -3.75), 0.75, 0)
	_hanging_plant(Vector3(3.0, H, 1.95), 0.6, 1)
	_fishbowl(Vector3(3.12, 0, -0.85))
	_sunflower(Vector3(-3.1, 0, -3.45))
	solid.blockers.clear()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _mouse == null:
		return
	_t += delta
	_step_mouse(delta)
	_step_bird(delta)
	# The goldfish swims laps of its bowl, wagging its tail.
	_step_fish(delta)
	# The sunflower nods and sways.
	_flower_head.rotation = Vector3(sin(_t * 0.8) * 0.08 - 0.2, sin(_t * 0.5) * 0.12 + 0.69, sin(_t * 0.6) * 0.06)
	for i in _hangers.size():
		var h := _hangers[i]
		h.rotation = Vector3(sin(_t * 0.7 + i * 2.0) * 0.025, 0.0, sin(_t * 0.55 + i) * 0.035)


## True while the bowl is being pointed at after a trigger press on it.
func set_fish_panic(on: bool) -> void:
	_panic = on


## World-space sphere round the goldfish bowl (for pointing at it).
func fishbowl_sphere() -> Vector4:
	var c := to_global(FISH_C)
	return Vector4(c.x, c.y, c.z, 0.16)


func _step_fish(delta: float) -> void:
	_panic_k = move_toward(_panic_k, 1.0 if _panic else 0.0, delta * (4.0 if _panic else 0.8))
	var k := _panic_k
	# Calm: slow laps. Frantic: fast laps with sudden darts in and out and up and down.
	_fish_a += delta * lerpf(0.9, 7.5, k)
	_dart_t -= delta
	var target_r := 0.06
	var target_y := sin(_t * 0.7) * 0.015
	if k > 0.3:
		if _dart_t <= 0.0:
			_dart_t = _rng.randf_range(0.12, 0.35)
			_fish_r = _rng.randf_range(0.025, 0.085)
			_fish_y = _rng.randf_range(-0.06, 0.06)
		target_r = _fish_r
		target_y = _fish_y
	var r := lerpf(0.06, target_r, k)
	var y := lerpf(sin(_t * 0.7) * 0.015, target_y, k)
	var cur := _fish.position - FISH_C
	var want := Vector3(cos(_fish_a) * r, y, sin(_fish_a) * r)
	_fish.position = FISH_C + cur.lerp(want, minf(delta * lerpf(4.0, 18.0, k), 1.0))
	_fish.rotation = Vector3(0.0, -_fish_a, sin(_t * lerpf(1.3, 14.0, k)) * lerpf(0.1, 0.35, k))
	_fish_tail.rotation.y = sin(_t * lerpf(9.0, 38.0, k)) * lerpf(0.45, 0.7, k)
	_bubbles.speed_scale = lerpf(1.0, 3.5, k)


## A dish was served: the mouse pops out to see.
func cheer() -> void:
	if _mouse_t < 0.0 or _mouse_t > 3.5:
		_mouse_t = 0.0
		_mouse.visible = true
	sound.emit("squeak")


## Previews (setup=critters): the mouse out of its hole and the bird on the sill.
func debug_show() -> void:
	_mouse_t = 1.2
	_mouse.visible = true
	_bird_stay = 60.0
	_hop_wait = 60.0


# --- Rug ---

## Round braided rug: rings of colour with a scalloped edge.
func _rug(c: Vector3, r: float) -> void:
	var flat := Basis(Vector3.RIGHT, -PI / 2)
	var rings := [Color(0.95, 0.72, 0.62), Color(0.98, 0.93, 0.82), Color(0.6, 0.75, 0.68),
		Color(0.98, 0.93, 0.82), Color(0.95, 0.72, 0.62), Color(0.98, 0.85, 0.55)]
	shadow(c, r * 1.05, r * 1.05, 0.2)
	var scallops := 22
	for k in scallops:
		var a := TAU * k / scallops
		solid.disc(Transform3D(flat, c + Vector3(cos(a) * r, 0.004, sin(a) * r)), 0.075, rings[0].darkened(0.08), 10)
	for i in rings.size():
		solid.disc(Transform3D(flat, c + Vector3(0, 0.008 + i * 0.004, 0)), r * (1.0 - i * 0.15), rings[i], 36)
	# A little heart in the middle.
	var hc := c + Vector3(0, 0.008 + rings.size() * 0.004, 0)
	for s in [-1.0, 1.0]:
		solid.disc(Transform3D(flat, hc + Vector3(0.035 * s, 0, -0.02)), 0.045, Color(0.92, 0.42, 0.45), 14)
	solid.tri(hc + Vector3(-0.078, 0, -0.005), hc + Vector3(0, 0, 0.09), hc + Vector3(0.078, 0, -0.005), Vector3.UP,
		Color(0.92, 0.42, 0.45), Color(0.92, 0.42, 0.45), Color(0.92, 0.42, 0.45))


# --- Mouse ---

func _mouse_hole() -> void:
	var x := X1 - 0.02
	var face := Basis(Vector3.UP, -PI / 2) # +Z -> -X, into the room
	var hole := Color(0.08, 0.05, 0.05)
	solid.disc(Transform3D(face, Vector3(x, 0.075, MOUSE_Z)), 0.075, hole, 18)
	solid.quad(Vector3(x, 0.0, MOUSE_Z + 0.075), Vector3(x, 0.0, MOUSE_Z - 0.075), Vector3(x, 0.075, MOUSE_Z - 0.075),
		Vector3(x, 0.075, MOUSE_Z + 0.075), Vector3.LEFT, hole)
	# Oak arch trim round the hole.
	for i in 9:
		var a := PI * i / 8.0
		solid.box(Transform3D(Basis(Vector3.RIGHT, -a), Vector3(x - 0.004, 0.075 + sin(a) * 0.085, MOUSE_Z + cos(a) * 0.085)),
			Vector3(0.008, 0.012, 0.035), RAIL_COLOR, 0.9, false)
	# A tiny crumb of cheese waiting outside.
	solid.box(Transform3D(Basis(Vector3.UP, 0.5), Vector3(x - 0.2, 0.012, MOUSE_Z + 0.13)), Vector3(0.035, 0.024, 0.03),
		Color(1.0, 0.8, 0.3), 0.9, false)

	var mb := MeshBatch.new()
	# Built facing -X (out of the hole); tail toward +X stays inside the wall.
	mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.034, 0)), Vector3(0.05, 0.034, 0.036), MOUSE_C, 12, 7, 0.85, false)
	mb.sphere(Transform3D(Basis.IDENTITY, Vector3(-0.05, 0.045, 0)), Vector3(0.033, 0.029, 0.029), MOUSE_C, 12, 7, 0.85, false)
	mb.sphere(Transform3D(Basis.IDENTITY, Vector3(-0.078, 0.04, 0)), Vector3(0.016, 0.013, 0.014), MOUSE_C.lightened(0.15), 8, 5, 0.9, false)
	mb.sphere(Transform3D(Basis.IDENTITY, Vector3(-0.094, 0.042, 0)), Vector3(0.007, 0.007, 0.007), PINK.darkened(0.1), 6, 4, 1.0, false)
	for s in [-1.0, 1.0]:
		var ear := Vector3(-0.042, 0.078, 0.024 * s)
		var eb := Basis(Vector3.UP, -PI / 2) * Basis(Vector3.FORWARD, 0.25 * s)
		mb.disc(Transform3D(eb, ear), 0.022, MOUSE_C, 14)
		mb.disc(Transform3D(eb, ear + Vector3(-0.002, 0, 0)), 0.014, PINK, 12)
		mb.disc(Transform3D(eb * Basis(Vector3.UP, PI), ear + Vector3(0.001, 0, 0)), 0.022, MOUSE_C, 14)
		mb.sphere(Transform3D(Basis.IDENTITY, Vector3(-0.072, 0.055, 0.013 * s)), Vector3(0.0055, 0.0065, 0.0055), Color(0.06, 0.05, 0.06), 6, 4, 1.0, false)
		mb.sphere(Transform3D(Basis.IDENTITY, Vector3(-0.068, 0.042, 0.022 * s)), Vector3(0.006, 0.004, 0.004), PINK, 6, 3, 1.0, false)
		for w in [-1.0, 1.0]:
			mb.box(Transform3D(Basis(Vector3.UP, 0.35 * s) * Basis(Vector3.BACK, 0.12 * w), Vector3(-0.088, 0.042 + 0.003 * w, 0.02 * s)),
				Vector3(0.002, 0.0015, 0.035), Color(0.3, 0.28, 0.3), 1.0, false)
		mb.sphere(Transform3D(Basis.IDENTITY, Vector3(-0.03, 0.006, 0.02 * s)), Vector3(0.012, 0.006, 0.009), PINK, 6, 3, 1.0, false)
	for i in 6:
		mb.cylinder(Transform3D(Basis(Vector3.BACK, -1.2 + i * 0.15), Vector3(0.045 + i * 0.022, 0.025 + i * 0.006, 0)),
			0.005, 0.004, 0.024, PINK, 5, 1.0, false, false)
	_mouse = _node_from(mb, "Mouse")
	_mouse.position = Vector3(x + 0.12, 0.0, MOUSE_Z)
	_mouse.visible = false


func _step_mouse(delta: float) -> void:
	var x_in := X1 + 0.12
	var x_out := X1 - 0.1
	if _mouse_t < 0.0:
		_mouse_wait -= delta
		if _mouse_wait <= 0.0:
			_mouse_t = 0.0
			_mouse.visible = true
		return
	_mouse_t += delta
	var t := _mouse_t
	var out := 0.0
	if t < 0.6:
		out = smoothstep(0.0, 1.0, t / 0.6)
	elif t < 4.0:
		out = 1.0
	elif t < 4.5:
		out = 1.0 - smoothstep(0.0, 1.0, (t - 4.0) / 0.5)
	else:
		_mouse_t = -1.0
		_mouse.visible = false
		_mouse_wait = _rng.randf_range(18.0, 35.0)
		return
	# Looks one way, then the other, and sniffs.
	var look := sin(maxf(t - 0.6, 0.0) * 2.2) * 0.55 * out
	_mouse.position = Vector3(lerpf(x_in, x_out, out), absf(sin(t * 14.0)) * 0.003 * out, MOUSE_Z)
	_mouse.rotation = Vector3(0.0, look, sin(t * 18.0) * 0.03)


# --- Sunlight ---

func _sunbeam() -> void:
	# Warm light on the floor, falling into the room from the window.
	var c := Vector3(X0 + 0.95, 0.012, -1.9)
	halo(c, 1.5, Color(1.0, 0.8, 0.45, 0.4), Vector3.UP, 2.4)
	halo(c + Vector3(-0.2, 0.001, 0), 0.9, Color(1.0, 0.85, 0.55, 0.25), Vector3.UP, 1.6)
	# And a faint glow on the sill and the wall round the window.
	halo(Vector3(X0 + 0.03, 1.65, -2.0), 2.4, Color(1.0, 0.92, 0.7, 0.08), Vector3.RIGHT, 1.7)
	# Dust motes drifting in the light.
	var motes := CPUParticles3D.new()
	motes.name = "Motes"
	motes.amount = 24
	motes.lifetime = 9.0
	motes.preprocess = 9.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(0.45, 0.6, 0.8)
	motes.position = Vector3(X0 + 0.7, 1.1, -2.0)
	motes.direction = Vector3(0.2, 1, 0)
	motes.spread = 180.0
	motes.gravity = Vector3(0, -0.004, 0)
	motes.initial_velocity_min = 0.01
	motes.initial_velocity_max = 0.03
	var q := QuadMesh.new()
	q.size = Vector2(0.014, 0.014)
	var m := soft_material(true).duplicate() as StandardMaterial3D
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	q.material = m
	motes.mesh = q
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.9, 0.7, 0.0))
	fade.add_point(0.3, Color(1.0, 0.9, 0.7, 0.8))
	fade.add_point(0.7, Color(1.0, 0.9, 0.7, 0.8))
	fade.set_color(fade.get_point_count() - 1, Color(1.0, 0.9, 0.7, 0.0))
	motes.color_ramp = fade
	add_built(motes)


# --- Bird ---

func _bird_build() -> void:
	var mb := MeshBatch.new()
	# Built facing +X (into the room).
	mb.sphere(Transform3D(Basis(Vector3.BACK, 0.25), Vector3(0, 0.045, 0)), Vector3(0.048, 0.04, 0.038), BIRD, 12, 7, 0.85, false)
	mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0.018, 0.036, 0)), Vector3(0.032, 0.03, 0.03), BELLY, 10, 6, 0.9, false)
	mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0.03, 0.088, 0)), Vector3(0.03, 0.029, 0.029), BIRD, 12, 7, 0.85, false)
	mb.cylinder(Transform3D(Basis(Vector3.BACK, -PI / 2), Vector3(0.056, 0.086, 0)), 0.009, 0.0, 0.022, BEAK, 8, 1.0, false, false)
	mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0.034, 0.118, 0)), Vector3(0.01, 0.012, 0.006), BIRD_DARK, 6, 4, 1.0, false)
	for s in [-1.0, 1.0]:
		mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0.048, 0.095, 0.016 * s)), Vector3(0.006, 0.007, 0.005), Color(0.05, 0.05, 0.08), 6, 4, 1.0, false)
		mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0.042, 0.08, 0.022 * s)), Vector3(0.007, 0.005, 0.003), PINK, 6, 3, 1.0, false)
		mb.cylinder(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.012 * s)), 0.003, 0.003, 0.016, BEAK.darkened(0.2), 5, 1.0, false, false)
	mb.box(Transform3D(Basis(Vector3.BACK, 0.35), Vector3(-0.05, 0.05, 0)), Vector3(0.05, 0.012, 0.032), BIRD_DARK, 0.9, false)
	_bird = _node_from(mb, "Bird")
	_bird.scale = Vector3.ONE * 1.4
	for s in [-1.0, 1.0]:
		var wb := MeshBatch.new()
		wb.sphere(Transform3D(Basis.IDENTITY, Vector3(-0.012, 0.0, 0.012 * s)), Vector3(0.03, 0.01, 0.018), BIRD_DARK, 8, 4, 0.85, false)
		var wing := Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = wb.to_mesh()
		mi.material_override = MeshBatch.material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wing.add_child(mi)
		wing.position = Vector3(0.0, 0.055, 0.034 * s)
		_bird.add_child(wing)
		_wings.append(wing)
	_bird.position = Vector3(SILL_X, SILL_Y, _bird_z)


## The bird always stays in the window: it hops about its stretch of sill, pecks and looks
## round, and every few seconds flutters over a herb pot to another stretch.
func _step_bird(delta: float) -> void:
	_bird_t += delta
	var flap := 0.0
	if _bird_state == 1:
		var k := clampf(_bird_t / 0.9, 0.0, 1.0)
		var e := smoothstep(0.0, 1.0, k)
		_bird_z = lerpf(_fly_from, _fly_to, e)
		_bird.position = Vector3(SILL_X + sin(k * PI) * 0.06, SILL_Y + sin(k * PI) * 0.22, _bird_z)
		_bird.rotation = Vector3(0.0, (-PI / 2 if _fly_to > _fly_from else PI / 2) * 0.7, 0.0)
		flap = sin(_bird_t * 45.0)
		if k >= 1.0:
			_bird_state = 0
			_bird_t = 0.0
			_bird_stay = _rng.randf_range(5.0, 10.0)
			_hop_t = 1.0
			if _rng.randf() < 0.5:
				sound.emit("chirp")
	else:
		# Hops along its stretch, looks round, pecks.
		var spot: Vector2 = SILL_SPOTS[_bird_spot]
		_hop_wait -= delta
		if _hop_t >= 1.0 and _hop_wait <= 0.0:
			_hop_from = _bird_z
			_hop_to = clampf(_bird_z + _rng.randf_range(-0.1, 0.1), spot.x, spot.y)
			_hop_t = 0.0
			_hop_wait = _rng.randf_range(0.8, 2.2)
			if _rng.randf() < 0.15:
				sound.emit("chirp")
		var hop_y := 0.0
		if _hop_t < 1.0:
			_hop_t = minf(_hop_t + delta / 0.25, 1.0)
			_bird_z = lerpf(_hop_from, _hop_to, _hop_t)
			hop_y = sin(_hop_t * PI) * 0.03
			flap = sin(_hop_t * PI * 4.0) * 0.4
		var peck := maxf(sin(_bird_t * 3.1), 0.0) ** 8
		_bird.position = Vector3(SILL_X, SILL_Y + hop_y, _bird_z)
		_bird.rotation = Vector3(0.0, sin(_bird_t * 0.9) * 0.8, -peck * 0.5)
		if _bird_t >= _bird_stay:
			var next := _bird_spot
			while next == _bird_spot:
				next = _rng.randi_range(0, SILL_SPOTS.size() - 1)
			_bird_spot = next
			var to: Vector2 = SILL_SPOTS[next]
			_fly_from = _bird_z
			_fly_to = _rng.randf_range(to.x, to.y)
			_bird_state = 1
			_bird_t = 0.0
	for i in _wings.size():
		_wings[i].rotation = Vector3((0.9 * flap + (0.6 if flap != 0.0 else 0.0)) * (1.0 if i == 0 else -1.0), 0.0, 0.0)


# --- Hanging plants ---

## Macrame hanger from the ceiling: three cords, a terracotta pot and trailing vines.
func _hanging_plant(top: Vector3, drop: float, variant: int) -> void:
	var mb := MeshBatch.new()
	var cord := Color(0.93, 0.88, 0.78)
	var pot_y := -drop
	mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0)), Vector3(0.025, 0.025, 0.025), BRASS, 6, 4, 0.9, false)
	for k in 3:
		var a := TAU * k / 3.0 + 0.3
		var bottom := Vector3(cos(a) * 0.11, pot_y + 0.06, sin(a) * 0.11)
		var mid := Vector3(0, -0.04, 0)
		var dir := bottom - mid
		var b := Basis(Quaternion(Vector3.UP, dir.normalized()))
		mb.cylinder(Transform3D(b, mid), 0.004, 0.004, dir.length(), cord, 4, 1.0, false, false)
		# Knots partway down.
		mb.sphere(Transform3D(Basis.IDENTITY, mid + dir * 0.55), Vector3(0.009, 0.012, 0.009), cord.darkened(0.08), 5, 3, 0.9, false)
	var pot_c: Color = [Color(0.82, 0.45, 0.32), Color(0.93, 0.58, 0.62)][variant]
	mb.lathe(Transform3D(Basis.IDENTITY, Vector3(0, pot_y - 0.04, 0)),
		[Vector2(0.0, 0.0), Vector2(0.07, 0.0), Vector2(0.11, 0.08), Vector2(0.12, 0.13), Vector2(0.12, 0.14)],
		[pot_c, pot_c, pot_c, pot_c.lightened(0.1), pot_c.lightened(0.1)], 14, false)
	mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, pot_y + 0.12, 0)), Vector3(0.12, 0.06, 0.12), LEAF[1], 10, 5, 0.8, false)
	# Trailing vines of little round leaves.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 + variant
	for v in 7:
		var a := TAU * v / 7.0 + rng.randf() * 0.4
		var p := Vector3(cos(a) * 0.11, pot_y + 0.1, sin(a) * 0.11)
		var length := rng.randi_range(5, 10)
		for i in length:
			p += Vector3(cos(a) * 0.012, -0.055, sin(a) * 0.012) + Vector3(rng.randf_range(-0.01, 0.01), 0, rng.randf_range(-0.01, 0.01))
			mb.sphere(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p), Vector3(0.032, 0.016, 0.024), LEAF[(v + i) % 3], 6, 3, 0.85, false)
	var n := _node_from(mb, "HangingPlant%d" % variant)
	n.position = top
	_hangers.append(n)


# --- Helpers ---

const RAIL_COLOR := Color(0.62, 0.44, 0.28)


func _node_from(mb: MeshBatch, node_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	var mi := MeshInstance3D.new()
	mi.mesh = mb.to_mesh()
	mi.material_override = MeshBatch.material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	add_built(n)
	return n

# --- Goldfish bowl ---

const FISH_C := Vector3(3.12, 0.86, -0.85)


func _fishbowl(base: Vector3) -> void:
	# Little round side table.
	shadow(base, 0.3, 0.3, 0.38)
	solid.cylinder(Transform3D(Basis.IDENTITY, base + Vector3(0, 0.0, 0)), 0.16, 0.16, 0.025, DARK_OAK, 16, 0.85, true, false)
	solid.cylinder(Transform3D(Basis.IDENTITY, base + Vector3(0, 0.02, 0)), 0.03, 0.03, 0.66, OAK, 10, 0.85, true, false)
	solid.cylinder(Transform3D(Basis.IDENTITY, base + Vector3(0, 0.66, 0)), 0.23, 0.23, 0.035, OAK, 22, 0.9, true, false)
	# Doily.
	solid.disc(Transform3D(Basis(Vector3.RIGHT, -PI / 2), base + Vector3(0, 0.697, 0)), 0.17, Color(0.99, 0.97, 0.94), 16)
	var c := FISH_C
	# Gravel and a weed inside the bowl.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 22:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.085
		solid.sphere(Transform3D(Basis.IDENTITY, c + Vector3(cos(a) * r, -0.135, sin(a) * r)), Vector3.ONE * 0.012,
			[Color(0.95, 0.55, 0.6), Color(0.55, 0.75, 0.9), Color(0.98, 0.9, 0.55)][i % 3], 5, 3, 0.9, false)
	for k in 3:
		solid.sphere(Transform3D(Basis(Vector3.FORWARD, (k - 1) * 0.3), c + Vector3(-0.04 + k * 0.012, -0.09, 0.03)),
			Vector3(0.008, 0.05, 0.008), LEAF[k], 6, 4, 0.8, false)
	# Fish: orange, built facing +X; the node turns it along its lap.
	var mb := MeshBatch.new()
	var orange := Color(1.0, 0.52, 0.15)
	mb.sphere(Transform3D.IDENTITY, Vector3(0.028, 0.02, 0.014), orange, 10, 6, 0.85, false)
	mb.box(Transform3D(Basis(Vector3.BACK, 0.4), Vector3(-0.002, 0.02, 0)), Vector3(0.018, 0.012, 0.003), orange.lightened(0.2), 1.0, false)
	for sd in [-1.0, 1.0]:
		mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0.016, 0.005, 0.011 * sd)), Vector3(0.004, 0.004, 0.003), Color(0.05, 0.05, 0.08), 6, 3, 1.0, false)
	_fish = _node_from(mb, "Goldfish")
	var tb := MeshBatch.new()
	tb.sphere(Transform3D(Basis.IDENTITY, Vector3(-0.012, 0, 0)), Vector3(0.014, 0.016, 0.003), orange.lightened(0.15), 8, 4, 0.9, false)
	_fish_tail = Node3D.new()
	var tmi := MeshInstance3D.new()
	tmi.mesh = tb.to_mesh()
	tmi.material_override = MeshBatch.material()
	_fish_tail.add_child(tmi)
	_fish_tail.position = Vector3(-0.024, 0, 0)
	_fish.add_child(_fish_tail)
	# Water and glass (see-through, drawn after the fish).
	var water := MeshInstance3D.new()
	var ws := SphereMesh.new()
	ws.radius = 0.135
	ws.height = 0.25
	ws.radial_segments = 24
	ws.rings = 12
	water.mesh = ws
	var wm := StandardMaterial3D.new()
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.albedo_color = Color(0.55, 0.82, 0.95, 0.28)
	wm.roughness = 0.1
	wm.metallic_specular = 0.8
	water.material_override = wm
	water.position = c + Vector3(0, -0.02, 0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_built(water)
	var glass := MeshInstance3D.new()
	var gs := SphereMesh.new()
	gs.radius = 0.15
	gs.height = 0.3
	gs.radial_segments = 24
	gs.rings = 12
	glass.mesh = gs
	var gm := StandardMaterial3D.new()
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(0.9, 0.97, 1.0, 0.12)
	gm.roughness = 0.05
	gm.metallic_specular = 1.0
	glass.material_override = gm
	glass.position = c
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_built(glass)
	# Rim.
	for i in 20:
		var a := TAU * i / 20.0
		solid.sphere(Transform3D(Basis.IDENTITY, c + Vector3(cos(a) * 0.09, 0.115, sin(a) * 0.09)), Vector3(0.016, 0.008, 0.016),
			Color(0.85, 0.95, 1.0), 5, 3, 1.0, false)
	# Bubbles.
	var bubbles := CPUParticles3D.new()
	bubbles.name = "Bubbles"
	bubbles.amount = 6
	bubbles.lifetime = 2.2
	bubbles.preprocess = 2.2
	bubbles.position = c + Vector3(0.03, -0.11, -0.02)
	bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bubbles.emission_sphere_radius = 0.02
	bubbles.direction = Vector3.UP
	bubbles.spread = 8.0
	bubbles.gravity = Vector3.ZERO
	bubbles.initial_velocity_min = 0.08
	bubbles.initial_velocity_max = 0.11
	var bq := SphereMesh.new()
	bq.radius = 0.006
	bq.height = 0.012
	bq.radial_segments = 8
	bq.rings = 4
	var bm := StandardMaterial3D.new()
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(1, 1, 1, 0.55)
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bq.material = bm
	bubbles.mesh = bq
	_bubbles = bubbles
	add_built(bubbles)


# --- Sunflower ---

func _sunflower(base: Vector3) -> void:
	shadow(base, 0.26, 0.26, 0.4)
	var pot := Color(0.4, 0.62, 0.85)
	solid.lathe(Transform3D(Basis.IDENTITY, base),
		[Vector2(0.0, 0.0), Vector2(0.13, 0.0), Vector2(0.17, 0.3), Vector2(0.19, 0.32), Vector2(0.19, 0.36), Vector2(0.0, 0.34)],
		[pot.darkened(0.2), pot.darkened(0.2), pot, pot.lightened(0.15), pot.lightened(0.15), Color(0.35, 0.25, 0.18)], 16, false)
	# White polka dots on the pot.
	for i in 8:
		var a := TAU * i / 8.0
		solid.sphere(Transform3D(Basis.IDENTITY, base + Vector3(cos(a) * 0.157, 0.16 + (i % 2) * 0.07, sin(a) * 0.157)),
			Vector3(0.018, 0.018, 0.018), Color(0.98, 0.98, 0.95), 6, 4, 1.0, false)
	# Stem and two big leaves.
	solid.cylinder(Transform3D(Basis.IDENTITY, base + Vector3(0, 0.33, 0)), 0.018, 0.014, 0.8, Color(0.35, 0.6, 0.28), 8, 0.85, false, false)
	for sd in [-1.0, 1.0]:
		solid.sphere(Transform3D(Basis(Vector3.BACK, 0.7 * sd), base + Vector3(0.09 * sd, 0.62 + (0.1 if sd > 0 else 0.0), 0)),
			Vector3(0.1, 0.035, 0.05), LEAF[1], 8, 4, 0.85, false)
	# The head: petals, a brown face with a smile. Built facing +Z, turned toward the room.
	var mb := MeshBatch.new()
	var petal := Color(1.0, 0.82, 0.15)
	for i in 14:
		var a := TAU * i / 14.0
		mb.sphere(Transform3D(Basis(Vector3.BACK, a - PI / 2), Vector3(cos(a), sin(a), -0.004) * 0.13),
			Vector3(0.025, 0.065, 0.012), petal if i % 2 == 0 else petal.darkened(0.08), 6, 4, 0.9, false)
	mb.sphere(Transform3D.IDENTITY, Vector3(0.09, 0.09, 0.03), Color(0.45, 0.28, 0.12), 14, 6, 0.9, false)
	for sd in [-1.0, 1.0]:
		mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0.03 * sd, 0.022, 0.026)), Vector3(0.011, 0.014, 0.006), Color(0.08, 0.05, 0.04), 6, 4, 1.0, false)
		mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0.033 * sd, 0.026, 0.031)), Vector3(0.004, 0.004, 0.002), Color(1, 1, 1), 5, 3, 1.0, false)
		mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0.055 * sd, -0.008, 0.024)), Vector3(0.014, 0.008, 0.004), PINK, 6, 3, 1.0, false)
	for i in 7:
		var a := PI + 0.5 + i * (PI - 1.0) / 6.0
		mb.box(Transform3D(Basis(Vector3.BACK, a + PI / 2), Vector3(cos(a) * 0.03, sin(a) * 0.03 + 0.005, 0.029)),
			Vector3(0.012, 0.005, 0.004), Color(0.08, 0.05, 0.04), 1.0, false)
	_flower_head = _node_from(mb, "Sunflower")
	_flower_head.position = base + Vector3(0, 1.16, 0)
