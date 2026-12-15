@tool
class_name KitchenDecor
extends KitchenPiece
## The cosy layer on top of the kitchen shell: panelled lower walls with a subtle wallpaper
## above, bunting and fairy lights strung across the ceiling, a glowing "mini kitchen" sign,
## a door, a cookbook shelf, a cat asleep on a cushion, the wall clock's hands (real local
## time, with a ticking second hand) and clouds drifting past the window. Posters are separate nodes
## (KitchenPoster) so they can be moved one by one.
##
## Rules: nothing on the pantry's wall or between the seat and the pantry, pot or recipe
## board (the self-test checks the sightlines); no light sources (the fairy lights and the
## sign only glow); everything merged into a few meshes for the Quest.
## Origin: same as the Kitchen node (seat at the origin facing -Z).

const X0 := KitchenRoom.X0
const X1 := KitchenRoom.X1
const Z0 := KitchenRoom.Z0
const Z1 := KitchenRoom.Z1
const H := KitchenRoom.H

const PANEL := Color(0.45, 0.6, 0.58)
const RAIL := Color(0.62, 0.44, 0.28)
const PAPER_DOT := Color(0.84, 0.78, 0.66)
const FLAGS := [Color(0.93, 0.42, 0.36), Color(0.98, 0.78, 0.36), Color(0.36, 0.66, 0.66),
	Color(0.98, 0.94, 0.86), Color(0.96, 0.6, 0.68), Color(0.55, 0.7, 0.45)]
const BULB := Color(1.0, 0.88, 0.6)
const NEON := Color(1.0, 0.5, 0.72)
const CAT := Color(0.93, 0.6, 0.3)
const DOOR_X := -1.9

var _cat: Node3D
var _hands: Array[Node3D] = [] # hour, minute, second
var _clouds: Array[Node3D] = []
var _last_second := -1
var _zzz: Label3D
var _t := 0.0
var _heart: Label3D
var _cheer_t := -1.0 # seconds since a dish was served; < 0 when idle


func _init() -> void:
	add_to_group("kitchen_cheer")


## A dish was served: the cat wakes with a happy wiggle and a heart floats up.
func cheer() -> void:
	_cheer_t = 0.0


func build() -> void:
	_lower_walls()
	_wallpaper()
	_door()
	_bookshelf()
	_bunting(-0.5, 2.8, 2.45, 0)
	_bunting(1.3, 2.8, 2.5, 3)
	_fairy_lights()
	_sign()
	_cat_bed()
	_clock_hands()
	_clouds_build()
	# Only furniture standing in the room counts as a sightline blocker.
	solid.blockers.clear()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _cat == null:
		return
	_t += delta
	_tick_clock()
	_drift_clouds(delta)
	# The cat breathes; a little "z" drifts up from it now and then.
	_cat.scale = Vector3(1.0, 1.0 + sin(_t * 1.7) * 0.035, 1.0 + sin(_t * 1.7) * 0.02)
	var k := fmod(_t, 4.0) / 4.0
	_zzz.position = Vector3(0.12 + k * 0.08, 0.32 + k * 0.3, 0.05)
	_zzz.modulate.a = sin(k * PI) * 0.9
	_zzz.font_size = int(48 + k * 40)
	if _cheer_t >= 0.0:
		_cheer_t += delta
		var c := _cheer_t / 2.2
		_zzz.visible = false
		# Stretch and wiggle, then settle back to sleep.
		var w := sin(_cheer_t * 18.0) * exp(-_cheer_t * 2.5)
		_cat.scale = Vector3(1.0 + w * 0.06, 1.0 + absf(w) * 0.12, 1.0 - w * 0.04)
		_cat.rotation.y = 0.8 + w * 0.15
		_heart.visible = true
		_heart.position = Vector3(0.15, 0.3 + c * 0.45, 0.08)
		_heart.modulate.a = sin(minf(c, 1.0) * PI)
		_heart.font_size = int(70 + c * 50)
		if c >= 1.0:
			_cheer_t = -1.0
			_heart.visible = false
			_zzz.visible = true
			_cat.rotation.y = 0.8


# --- Walls ---

## Teal beadboard on the lower walls with an oak rail, round the room except the pantry wall.
func _lower_walls() -> void:
	var top := 0.95
	# Left wall (behind the side counter's end), right wall (after the fridge) and back wall.
	_beadboard(Vector3(X0 + 0.012, 0, Z0 + 0.62), Vector3.BACK, Z1 - (Z0 + 0.62), Vector3.RIGHT, top)
	_beadboard(Vector3(X1 - 0.012, 0, Z1), Vector3.FORWARD, Z1 - (Z0 + 0.8), Vector3.LEFT, top)
	_beadboard(Vector3(X1, 0, Z1 - 0.012), Vector3.LEFT, X1 - (DOOR_X + 0.55), Vector3.FORWARD, top)
	_beadboard(Vector3(DOOR_X - 0.55, 0, Z1 - 0.012), Vector3.LEFT, DOOR_X - 0.55 - X0, Vector3.FORWARD, top)


func _beadboard(o: Vector3, u: Vector3, length: float, n: Vector3, top: float) -> void:
	var up := Vector3.UP
	solid.quad(o, o + u * length, o + u * length + up * top, o + up * top, n, PANEL.darkened(0.12),
		PANEL.darkened(0.12), PANEL, PANEL)
	var k := 0.0
	while k < length - 0.01:
		var a := o + u * k + n * 0.002
		solid.quad(a + up * 0.13, a + u * 0.012 + up * 0.13, a + u * 0.012 + up * (top - 0.04), a + up * (top - 0.04), n,
			PANEL.darkened(0.22))
		k += 0.11
	# Oak chair rail.
	var r := o + n * 0.015 + up * top
	solid.quad(r, r + u * length, r + u * length + up * 0.05, r + up * 0.05, n, RAIL)
	solid.quad(r + up * 0.05, r + u * length + up * 0.05, r + u * length + up * 0.05 - n * 0.015, r + up * 0.05 - n * 0.015, Vector3.UP, RAIL.lightened(0.1))


## Small diamonds above the rail, a shade darker than the wall.
func _wallpaper() -> void:
	var walls := [
		[Vector3(X0 + 0.006, 0, 0), Vector3.BACK, Vector3.RIGHT, Z0 + 0.7, Z1],
		[Vector3(X1 - 0.006, 0, 0), Vector3.FORWARD, Vector3.LEFT, -Z1, -(Z0 + 0.9)],
		[Vector3(0, 0, Z1 - 0.006), Vector3.LEFT, Vector3.FORWARD, -X1, -X0],
	]
	for w in walls:
		var base: Vector3 = w[0]
		var u: Vector3 = w[1]
		var n: Vector3 = w[2]
		var s := 0.28
		var row := 0
		var y := 1.15
		while y < H - 0.15:
			var t: float = w[3] + (s / 2 if row % 2 == 1 else 0.0) + 0.1
			while t < float(w[4]) - 0.1:
				var c := base + u * t + Vector3.UP * y
				# Leave the window clear.
				if not (n == Vector3.RIGHT and t > -3.3 and t < -0.7 and y < 2.5):
					var d := 0.022
					solid.quad(c + Vector3.UP * d, c + u * d, c - Vector3.UP * d, c - u * d, n, PAPER_DOT)
				t += s
			y += s * 0.6
			row += 1


## A door in the back wall with a round window and a brass handle.
func _door() -> void:
	var z := Z1 - 0.01
	var n := Vector3.FORWARD
	solid.box_at(Vector3(DOOR_X, 1.07, z), Vector3(1.04, 2.18, 0.04), DARK_OAK, 0.9, false)
	solid.box_at(Vector3(DOOR_X, 1.03, z - 0.02), Vector3(0.9, 2.06, 0.03), Color(0.36, 0.55, 0.55), 0.85, false)
	for y in [0.55, 1.75]:
		solid.box_at(Vector3(DOOR_X, y, z - 0.04), Vector3(0.7, 0.5 if y < 1 else 0.3, 0.01), Color(0.4, 0.6, 0.6), 0.95, false)
	glow.disc(Transform3D(Basis(Vector3.UP, PI), Vector3(DOOR_X, 1.45, z - 0.04)), 0.17, Color(0.75, 0.88, 0.98), 20)
	solid.cylinder(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(DOOR_X, 1.45, z - 0.03)), 0.2, 0.2, 0.02, BRASS, 20, 0.9, true, false)
	solid.sphere(Transform3D(Basis.IDENTITY, Vector3(DOOR_X + 0.35, 1.0, z - 0.07)), Vector3(0.035, 0.035, 0.035), BRASS, 8, 5, 0.9, false)
	# Door mat.
	solid.box_at(Vector3(DOOR_X, 0.006, z - 0.45), Vector3(0.8, 0.012, 0.5), Color(0.72, 0.5, 0.32), 1.0, false)
	for k in 4:
		solid.box_at(Vector3(DOOR_X, 0.013, z - 0.3 - k * 0.1), Vector3(0.7, 0.002, 0.03), Color(0.6, 0.38, 0.24), 1.0, false)


## Floating shelf of cookbooks and jars on the back wall, right of the door.
func _bookshelf() -> void:
	var z := Z1 - 0.13
	var x0 := -0.4
	solid.box_at(Vector3(x0 + 0.6, 1.95, z), Vector3(1.3, 0.04, 0.24), OAK, 0.9, false)
	for b in 2:
		solid.box_at(Vector3(x0 + 0.05 + b * 1.1, 1.88, z + 0.06), Vector3(0.03, 0.1, 0.12), DARK, 0.9, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var x := x0 + 0.02
	var cols := [Color(0.85, 0.35, 0.3), Color(0.25, 0.45, 0.6), Color(0.95, 0.8, 0.4), Color(0.4, 0.6, 0.4),
		Color(0.9, 0.55, 0.65), Color(0.35, 0.3, 0.45)]
	for i in 9:
		var w := rng.randf_range(0.04, 0.07)
		var h := rng.randf_range(0.22, 0.3)
		var lean := 0.0 if i != 8 else 0.35
		solid.box(Transform3D(Basis(Vector3.BACK, lean), Vector3(x + w / 2 + lean * 0.08, 1.97 + h / 2, z)), Vector3(w, h, 0.17), cols[i % cols.size()], 0.9, false)
		x += w + 0.004
	# Jars and a little potted plant.
	for k in 3:
		var p := Vector3(x0 + 0.78 + k * 0.14, 1.97, z)
		solid.cylinder(Transform3D(Basis.IDENTITY, p), 0.05, 0.05, 0.14 - k * 0.02, Color(0.85, 0.9, 0.9), 10)
		solid.cylinder(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.14 - k * 0.02, 0)), 0.052, 0.052, 0.02, [OAK, BRASS, DARK_OAK][k], 10)
	var pp := Vector3(x0 + 1.18, 1.97, z)
	solid.cylinder(Transform3D(Basis.IDENTITY, pp), 0.05, 0.06, 0.1, Color(0.8, 0.45, 0.32), 10)
	for k in 4:
		var a := TAU * k / 4.0
		solid.sphere(Transform3D(Basis(Vector3.FORWARD, cos(a) * 0.4), pp + Vector3(cos(a) * 0.04, 0.16, sin(a) * 0.03)),
			Vector3(0.025, 0.08, 0.025), LEAF[k % 3], 6, 4)


# --- Ceiling ---

## A string of pennant flags across the room at depth `z`, sagging from `y_end` to `y_mid`.
func _bunting(z: float, y_end: float, y_mid: float, phase: int) -> void:
	var n := 26
	var prev := Vector3.ZERO
	for i in n + 1:
		var t := float(i) / n
		var x := lerpf(X0 + 0.02, X1 - 0.02, t)
		var y := lerpf(y_end, y_mid, 1.0 - pow(2.0 * t - 1.0, 2.0))
		var p := Vector3(x, y, z)
		if i > 0:
			_string(prev, p, Color(0.35, 0.3, 0.25))
			if i % 1 == 0 and i < n:
				var c: Color = FLAGS[(i + phase) % FLAGS.size()]
				var a := prev.lerp(p, 0.15)
				var b := prev.lerp(p, 0.85)
				var tip := (a + b) / 2 + Vector3(0, -0.2, 0)
				solid.tri(a, b, tip, Vector3.BACK, c, c, c.darkened(0.08))
				solid.tri(a, b, tip, Vector3.FORWARD, c.darkened(0.1), c.darkened(0.1), c.darkened(0.15))
		prev = p


func _string(a: Vector3, b: Vector3, c: Color) -> void:
	var mid := (a + b) / 2
	var d := b - a
	var basis := Basis.looking_at(d.normalized(), Vector3.UP)
	solid.box(Transform3D(basis, mid), Vector3(0.006, 0.006, d.length()), c, 1.0, false)


## Warm fairy lights: two strings across the room and one along the top of each side wall.
func _fairy_lights() -> void:
	_light_string(Vector3(X0 + 0.03, 2.86, 0.4), Vector3(X1 - 0.03, 2.86, 0.4), 0.42, 30)
	_light_string(Vector3(X0 + 0.03, 2.88, 2.0), Vector3(X1 - 0.03, 2.88, 2.0), 0.36, 30)
	_light_string(Vector3(X0 + 0.03, 2.9, -0.2), Vector3(X0 + 0.03, 2.9, Z1 - 0.1), 0.18, 16)
	_light_string(Vector3(X1 - 0.03, 2.9, -0.2), Vector3(X1 - 0.03, 2.9, Z1 - 0.1), 0.18, 16)


func _light_string(a: Vector3, b: Vector3, sag: float, bulbs: int) -> void:
	var prev := a
	var steps := bulbs * 2
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var p := a.lerp(b, t) + Vector3.DOWN * sag * (1.0 - pow(2.0 * t - 1.0, 2.0))
		_string(prev, p, Color(0.2, 0.25, 0.2))
		if i % 2 == 1:
			var c := BULB if i % 6 != 3 else Color(1.0, 0.7, 0.55)
			glow.sphere(Transform3D(Basis.IDENTITY, p + Vector3.DOWN * 0.025), Vector3(0.016, 0.022, 0.016), c, 6, 4, 1.0, false)
			halo(p + Vector3.DOWN * 0.025, 0.11, Color(1.0, 0.8, 0.5, 0.55))
		prev = p


# --- Sign ---

## Glowing "mini kitchen" sign above the pan rail on the right wall.
func _sign() -> void:
	var c := Vector3(X1 - 0.03, 2.42, -1.6)
	var b := Basis(Vector3.UP, -PI / 2) # faces -X, into the room
	solid.box(Transform3D(b, c + Vector3(0.0, 0, 0)), Vector3(1.5, 0.52, 0.03), Color(0.2, 0.18, 0.22), 0.9, false)
	halo(c + Vector3(-0.03, 0, 0), 1.6, Color(1.0, 0.4, 0.65, 0.35), Vector3.LEFT, 0.42)
	var lines := [["mini", 0.08, 150, NEON], ["KITCHEN", -0.13, 92, Color(0.5, 0.9, 1.0)]]
	for l in lines:
		var lab := Label3D.new()
		lab.text = l[0]
		lab.font_size = l[2]
		lab.pixel_size = 0.0017
		lab.modulate = (l[3] as Color).lightened(0.35)
		lab.outline_size = 22
		lab.outline_modulate = Color(l[3].r, l[3].g, l[3].b, 0.45)
		lab.shaded = false
		lab.double_sided = false
		lab.transform = Transform3D(b, c + Vector3(-0.025, l[1], 0))
		add_built(lab)
	# A little glowing whisk beside the word, drawn in tube light.
	var w := c + Vector3(-0.025, 0.06, 0.55)
	for k in 3:
		glow.sphere(Transform3D(Basis.IDENTITY, w), Vector3(0.004, 0.09, 0.02 + k * 0.02), NEON.lightened(0.3), 10, 6, 1.0, false)
	glow.box_at(w + Vector3(0, -0.14, 0), Vector3(0.006, 0.1, 0.012), NEON.lightened(0.3), 1.0, false)


# --- Cat ---

## A ginger cat curled up asleep on a cushion by the left wall.
func _cat_bed() -> void:
	var o := Vector3(-2.85, 0, 0.55)
	shadow(o, 0.42, 0.42, 0.4)
	solid.cylinder(Transform3D(Basis.IDENTITY, o), 0.34, 0.32, 0.07, Color(0.72, 0.3, 0.32), 20)
	solid.sphere(Transform3D(Basis.IDENTITY, o + Vector3(0, 0.07, 0)), Vector3(0.31, 0.04, 0.31), Color(0.8, 0.38, 0.38), 16, 5, 0.9, false)
	var mb := MeshBatch.new()
	var dark := CAT.darkened(0.25)
	mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0)), Vector3(0.2, 0.11, 0.15), CAT, 12, 7, 0.8, false)
	for k in 3:
		mb.sphere(Transform3D(Basis(Vector3.UP, 0.2), Vector3(-0.08 + k * 0.08, 0.2, -0.02)), Vector3(0.02, 0.07, 0.13), dark, 6, 4, 0.9, false)
	var head := Vector3(0.17, 0.15, 0.09)
	mb.sphere(Transform3D(Basis.IDENTITY, head), Vector3(0.085, 0.075, 0.08), CAT, 10, 6, 0.85, false)
	for s in [-1.0, 1.0]:
		var e := head + Vector3(0.02 * s, 0.07, 0.045 * s)
		mb.cylinder(Transform3D(Basis(Vector3.FORWARD, -0.3 * s * 0.0) * Basis(Vector3.RIGHT, 0.35 * s), e), 0.028, 0.0, 0.05, CAT, 6, 0.9, true, false)
		# Closed eyes: little dark arcs.
		mb.box(Transform3D(Basis(Vector3.UP, -0.9), head + Vector3(0.06, 0.015, 0.03 * s + 0.03)), Vector3(0.022, 0.005, 0.005), Color(0.2, 0.12, 0.1), 1.0, false)
	mb.sphere(Transform3D(Basis.IDENTITY, head + Vector3(0.06, -0.01, 0.06)), Vector3(0.012, 0.009, 0.012), Color(0.9, 0.5, 0.5), 6, 4, 1.0, false)
	mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0.13, 0.08, 0.12)), Vector3(0.05, 0.03, 0.04), CAT.lightened(0.2), 8, 4, 0.9, false)
	# Tail curled round the front.
	for i in 9:
		var a := -2.2 + i * 0.28
		var r := 0.2
		mb.sphere(Transform3D(Basis.IDENTITY, Vector3(cos(a) * r, 0.085, -sin(a) * r * 0.9 + 0.02)), Vector3(0.034, 0.03, 0.034),
			CAT if i % 3 != 2 else dark, 6, 4, 0.9, false)
	_cat = Node3D.new()
	_cat.name = "Cat"
	_cat.position = o + Vector3(0, 0.05, 0)
	_cat.rotation.y = 0.8
	var mi := MeshInstance3D.new()
	mi.mesh = mb.to_mesh()
	mi.material_override = MeshBatch.material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cat.add_child(mi)
	add_built(_cat)
	_zzz = Label3D.new()
	_zzz.text = "z"
	_zzz.font_size = 60
	_zzz.pixel_size = 0.0015
	_zzz.modulate = Color(0.35, 0.4, 0.6, 0.0)
	_zzz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_zzz.shaded = false
	_cat.add_child(_zzz)
	_heart = Label3D.new()
	_heart.text = "♥"
	_heart.font_size = 80
	_heart.pixel_size = 0.0015
	_heart.modulate = Color(0.95, 0.35, 0.45, 0.0)
	_heart.outline_modulate = Color(1, 1, 1, 0.8)
	_heart.outline_size = 10
	_heart.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_heart.shaded = false
	_heart.visible = false
	_cat.add_child(_heart)


# --- Clock ---

## Hands of the wall clock (the face is part of KitchenRoom). Each hand is a node turning
## about the clock's axis (+X, the clock faces into the room).
const CLOCK_C := Vector3(X0 + 0.02, 2.62, -2.0)


func _clock_hands() -> void:
	_hands.clear()
	var specs := [[0.075, 0.011, DARK, 0.038], [0.112, 0.007, DARK, 0.04], [0.12, 0.003, Color(0.85, 0.2, 0.18), 0.042]]
	for sp in specs:
		var pivot := Node3D.new()
		pivot.position = CLOCK_C + Vector3(float(sp[3]), 0, 0)
		var mb := MeshBatch.new()
		var length: float = sp[0]
		mb.box_at(Vector3(0, length / 2 - 0.015, 0), Vector3(0.002, length + 0.03, float(sp[1])), sp[2], 1.0, false)
		var mi := MeshInstance3D.new()
		mi.mesh = mb.to_mesh()
		mi.material_override = MeshBatch.material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(mi)
		add_built(pivot)
		_hands.append(pivot)
	solid.cylinder(Transform3D(Basis(Vector3.FORWARD, PI / 2), CLOCK_C + Vector3(0.046, 0, 0)), 0.008, 0.008, 0.006, BRASS, 10, 1.0, true, false)
	_tick_clock()


## Real local time. Seen from the room (looking along -X), clockwise is from +Y toward -Z,
## which is a negative turn about +X.
func _tick_clock() -> void:
	if _hands.size() < 3:
		return
	var t := Time.get_time_dict_from_system()
	var sec: int = t["second"]
	if sec == _last_second:
		return
	_last_second = sec
	var m := float(t["minute"]) + sec / 60.0
	var h := fmod(float(t["hour"]), 12.0) + m / 60.0
	_hands[0].rotation = Vector3(-TAU * h / 12.0, 0, 0)
	_hands[1].rotation = Vector3(-TAU * m / 60.0, 0, 0)
	_hands[2].rotation = Vector3(-TAU * sec / 60.0, 0, 0)


# --- Window clouds ---

## Window opening in the left wall (see KitchenRoom._window): z from -2.9 to -1.1.
const WIN_Z := Vector2(-2.9, -1.1)


func _clouds_build() -> void:
	_clouds.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for k in 4:
		var cloud := Node3D.new()
		var mb := MeshBatch.new()
		var w := rng.randf_range(0.16, 0.26)
		for b in 4:
			var bx := (b - 1.5) * w * 0.32
			var r := w * (0.3 if b % 3 == 0 else 0.42)
			mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, absf(bx) * -0.25 + r * 0.25, bx)), Vector3(0.001, r * 0.55, r),
				Color(1, 1, 1), 10, 5, 1.0, false)
		var mi := MeshInstance3D.new()
		mi.mesh = mb.to_mesh()
		mi.material_override = MeshBatch.material(true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cloud.add_child(mi)
		cloud.position = Vector3(X0 + 0.013, rng.randf_range(1.75, 2.15), lerpf(WIN_Z.x, WIN_Z.y, k / 4.0 + rng.randf() * 0.1))
		cloud.set_meta("speed", rng.randf_range(0.012, 0.022))
		add_built(cloud)
		_clouds.append(cloud)
	_drift_clouds(0.0)


## Clouds drift toward the room's front and shrink away at the window's edges.
func _drift_clouds(delta: float) -> void:
	for c in _clouds:
		var z := c.position.z + float(c.get_meta("speed")) * delta
		if z > WIN_Z.y:
			z = WIN_Z.x
		c.position.z = z
		var edge := minf(z - WIN_Z.x, WIN_Z.y - z)
		c.scale = Vector3.ONE * smoothstep(0.0, 0.3, edge)
