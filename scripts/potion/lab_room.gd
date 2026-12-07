class_name LabRoom
extends Node3D
## The potion lab: a stone tower room at night. Flagstone floor, moonlit arched windows on
## the left, a timber ceiling, an apothecary cabinet behind the cauldron, a hearth with a
## crackling fire, a bookcase and an alchemist's desk on the right, and a workbench under
## the windows.
##
## Layout (seat at the origin, facing -Z):
##   cauldron 2 m ahead (out of reach), cabinet of 18 bottles 3.5 m ahead behind it,
##   recipe scroll on the left of the cauldron, trophy stand on its right.
## Nothing stands between the seat and the cauldron, the bottles or the scroll; the
## lab self-test checks every solid piece (`blockers`) against those sightlines.
## Static geometry is merged into two meshes (solid + glowing); only the flames and the
## floating candles move.

const X0 := -3.6
const X1 := 3.6
const Z0 := -4.0
const Z1 := 2.4
const H := 3.5

const CAULDRON_POS := Vector3(0.0, 0.36, -2.0)
const CABINET_Z := -3.62
const CABINET_SIZE := Vector3(2.1, 2.35, 0.42)
## Height of each cabinet board's top surface, bottom to top.
const SHELF_Y := [0.92, 1.32, 1.72]
const BOTTLE_Z := -3.5
const BOTTLE_SPACING := 0.3
const SCROLL_POS := Vector3(-1.12, 1.28, -1.95)
const TROPHY_POS := Vector3(1.3, 0.86, -2.15)

const STONE := [Color(0.42, 0.4, 0.38), Color(0.47, 0.44, 0.41), Color(0.38, 0.37, 0.36), Color(0.5, 0.47, 0.43)]
const FLAG := [Color(0.36, 0.34, 0.32), Color(0.41, 0.38, 0.35), Color(0.33, 0.32, 0.31), Color(0.44, 0.41, 0.37)]
const MORTAR := Color(0.2, 0.19, 0.18)
const WOOD := Color(0.36, 0.24, 0.15)
const DARK_WOOD := Color(0.22, 0.15, 0.1)
const OAK := Color(0.5, 0.35, 0.22)
const IRON := Color(0.16, 0.16, 0.17)
const BRASS := Color(0.72, 0.56, 0.3)
const CANDLE := Color(0.93, 0.89, 0.78)
const FLAME := Color(1.0, 0.72, 0.3)
const NIGHT_TOP := Color(0.05, 0.07, 0.18)
const NIGHT_LOW := Color(0.2, 0.2, 0.36)
const MOON := Color(0.96, 0.95, 0.86)
const BOOKS := [Color(0.45, 0.16, 0.14), Color(0.2, 0.3, 0.22), Color(0.35, 0.22, 0.4), Color(0.55, 0.42, 0.25),
	Color(0.25, 0.22, 0.2), Color(0.5, 0.3, 0.18), Color(0.3, 0.35, 0.42)]
const HERBS := [Color(0.35, 0.45, 0.25), Color(0.45, 0.5, 0.3), Color(0.5, 0.38, 0.45), Color(0.4, 0.42, 0.22)]

var solid := MeshBatch.new()
var glow := MeshBatch.new()
## World AABBs of every solid piece of furniture (not floor, walls or ceiling).
var blockers: Array[AABB] = []
## Flame meshes and floating candles, animated in _process.
var _flames: Array[MeshInstance3D] = []
var _floaters: Array[Node3D] = []
var fire_light: OmniLight3D
var brew_light: OmniLight3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 42
	_floor()
	_walls()
	_ceiling()
	solid.blockers.clear()
	_hearth()
	_cabinet()
	_scroll_stand()
	_trophy_stand()
	_workbench()
	_bookcase()
	_desk()
	_corner_clutter()
	_lanterns()
	blockers = solid.blockers
	solid.commit(self, MeshBatch.material(), "LabSolid")
	glow.commit(self, MeshBatch.material(true), "LabGlow")
	_flame_meshes()
	_floating_candles()
	_lights()


# --- Shell ---

func _floor() -> void:
	solid.quad(Vector3(X0, 0, Z0), Vector3(X1, 0, Z0), Vector3(X1, 0, Z1), Vector3(X0, 0, Z1), Vector3.UP, MORTAR)
	var s := 0.6
	var z := Z0
	var row := 0
	while z < Z1 - 0.01:
		var x := X0 - (0.3 if row % 2 == 1 else 0.0)
		while x < X1 - 0.01:
			var w := s * _rng.randf_range(0.8, 1.3)
			var xa := maxf(x, X0) + 0.012
			var xb := minf(x + w, X1) - 0.012
			if xb - xa > 0.05:
				var c: Color = FLAG[_rng.randi() % FLAG.size()]
				solid.quad(Vector3(xa, 0.004, z + 0.012), Vector3(xb, 0.004, z + 0.012), Vector3(xb, 0.004, z + s - 0.012),
					Vector3(xa, 0.004, z + s - 0.012), Vector3.UP, c)
			x += w
		z += s
		row += 1
	# Round rug under the seat: plum with a warm border.
	solid.disc(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.008, 0.1)), 1.25, Color(0.55, 0.4, 0.25), 32)
	solid.disc(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.01, 0.1)), 1.15, Color(0.32, 0.15, 0.26), 32)
	solid.disc(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.012, 0.1)), 0.55, Color(0.42, 0.22, 0.32), 24)


## Stone wall: running-bond blocks over dark mortar. `o` is the bottom-left corner seen from
## inside the room, `u` runs along the wall, `n` points into the room.
func _stone_wall(o: Vector3, u: Vector3, length: float, n: Vector3, holes: Array = []) -> void:
	var up := Vector3.UP
	solid.quad(o, o + u * length, o + u * length + up * H, o + up * H, n, MORTAR)
	var bh := 0.3
	var y := 0.0
	var row := 0
	while y < H - 0.01:
		var a := -(0.3 if row % 2 == 1 else 0.0)
		while a < length - 0.01:
			var w := _rng.randf_range(0.45, 0.75)
			var a0 := maxf(a, 0.0) + 0.012
			var a1 := minf(a + w, length) - 0.012
			var y0 := y + 0.012
			var y1 := minf(y + bh, H) - 0.012
			var skip := false
			for hole: Rect2 in holes:
				if hole.intersects(Rect2(a0, y0, a1 - a0, y1 - y0)):
					skip = true
			if not skip and a1 - a0 > 0.04:
				var c: Color = STONE[_rng.randi() % STONE.size()]
				c = MeshBatch.shade(c, lerpf(0.8, 1.0, y / H))
				var off := n * 0.01
				solid.quad(o + u * a0 + up * y0 + off, o + u * a1 + up * y0 + off, o + u * a1 + up * y1 + off,
					o + u * a0 + up * y1 + off, n, c)
			a += w
		y += bh
		row += 1


func _walls() -> void:
	# Window openings on the left wall, as rects along the wall (from the back corner).
	var windows := [Rect2(0.7, 0.95, 1.0, 1.85), Rect2(2.9, 0.95, 1.0, 1.85)]
	_stone_wall(Vector3(X0, 0, Z0), Vector3.BACK, Z1 - Z0, Vector3.RIGHT, windows)
	_stone_wall(Vector3(X1, 0, Z1), Vector3.FORWARD, Z1 - Z0, Vector3.LEFT)
	_stone_wall(Vector3(X0, 0, Z0), Vector3.RIGHT, X1 - X0, Vector3.BACK)
	_stone_wall(Vector3(X1, 0, Z1), Vector3.LEFT, X1 - X0, Vector3.FORWARD)
	for w: Rect2 in windows:
		_window(Z0 + w.position.x, w.size.x, w.position.y, w.size.y)


## Arched window in the left wall: night sky, stars, mullions, deep stone reveal.
func _window(z0: float, width: float, sill: float, height: float) -> void:
	var x := X0 - 0.02
	var zc := z0 + width / 2.0
	var rect_top := sill + height - width / 2.0
	var n := Vector3.RIGHT
	# Sky: gradient rectangle plus a fan for the arch.
	glow.quad(Vector3(x, sill, z0), Vector3(x, sill, z0 + width), Vector3(x, rect_top, z0 + width), Vector3(x, rect_top, z0), n,
		NIGHT_LOW, NIGHT_LOW, NIGHT_TOP.lerp(NIGHT_LOW, 0.3), NIGHT_TOP.lerp(NIGHT_LOW, 0.3))
	for i in 12:
		var a0 := PI * i / 12.0
		var a1 := PI * (i + 1) / 12.0
		glow.tri(Vector3(x, rect_top, zc), Vector3(x, rect_top + sin(a0) * width / 2, zc + cos(a0) * width / 2),
			Vector3(x, rect_top + sin(a1) * width / 2, zc + cos(a1) * width / 2), n,
			NIGHT_TOP.lerp(NIGHT_LOW, 0.3), NIGHT_TOP, NIGHT_TOP)
	for i in 14:
		var p := Vector3(x + 0.005, _rng.randf_range(sill + 0.3, sill + height - 0.15), _rng.randf_range(z0 + 0.08, z0 + width - 0.08))
		var s := _rng.randf_range(0.006, 0.012)
		glow.quad(p + Vector3(0, -s, -s), p + Vector3(0, -s, s), p + Vector3(0, s, s), p + Vector3(0, s, -s), n, Color(0.95, 0.95, 1.0))
	if z0 < -2.5:
		glow.disc(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(x + 0.008, sill + height - 0.55, zc + 0.15)), 0.13, MOON, 20)
		glow.disc(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(x + 0.009, sill + height - 0.5, zc + 0.2)), 0.11, NIGHT_TOP.lerp(NIGHT_LOW, 0.5), 20)
	# Distant hills.
	glow.quad(Vector3(x + 0.004, sill, z0), Vector3(x + 0.004, sill, z0 + width), Vector3(x + 0.004, sill + 0.22, z0 + width),
		Vector3(x + 0.004, sill + 0.35, z0), n, Color(0.06, 0.08, 0.1), Color(0.06, 0.08, 0.1), Color(0.08, 0.1, 0.14), Color(0.08, 0.1, 0.14))
	# Mullions and frame.
	solid.box_at(Vector3(X0 + 0.02, sill + height / 2 - 0.1, zc), Vector3(0.04, height - 0.2, 0.035), DARK_WOOD, 0.9, false)
	solid.box_at(Vector3(X0 + 0.02, sill + height * 0.45, zc), Vector3(0.04, 0.035, width), DARK_WOOD, 0.9, false)
	solid.box_at(Vector3(X0 + 0.1, sill - 0.03, zc), Vector3(0.24, 0.06, width + 0.16), STONE[1], 0.85, false)
	for s in [-1.0, 1.0]:
		solid.box_at(Vector3(X0 + 0.06, sill + (rect_top - sill) / 2, zc + s * (width / 2 + 0.03)),
			Vector3(0.12, rect_top - sill, 0.06), STONE[3], 0.85, false)
	# Candle and a potted herb on the sill.
	_candle(Vector3(X0 + 0.12, sill, zc - 0.3), 0.12)
	solid.cylinder(Transform3D(Basis.IDENTITY, Vector3(X0 + 0.12, sill, zc + 0.3)), 0.05, 0.06, 0.09, Color(0.55, 0.3, 0.2), 10)
	solid.sphere(Transform3D(Basis.IDENTITY, Vector3(X0 + 0.12, sill + 0.15, zc + 0.3)), Vector3(0.08, 0.07, 0.08), HERBS[0], 8, 5)


func _ceiling() -> void:
	var dn := Vector3.DOWN
	var z := Z0
	var i := 0
	while z < Z1 - 0.01:
		var c := MeshBatch.shade(WOOD, [0.75, 0.85, 0.7, 0.8][i % 4])
		solid.quad(Vector3(X0, H, z), Vector3(X1, H, z), Vector3(X1, H, z + 0.25), Vector3(X0, H, z + 0.25), dn, c)
		z += 0.25
		i += 1
	for bz in [-3.4, -2.2, -1.0, 0.2, 1.4]:
		solid.box_at(Vector3(0, H - 0.12, bz), Vector3(X1 - X0, 0.24, 0.2), DARK_WOOD, 0.75, false)


# --- Hearth and cauldron stand ---

func _hearth() -> void:
	var c := Vector3(CAULDRON_POS.x, 0.0, CAULDRON_POS.z)
	for i in 11:
		var a := TAU * i / 11.0
		var p := c + Vector3(cos(a), 0, sin(a)) * 0.36
		solid.sphere(Transform3D(Basis(Vector3.UP, a), p + Vector3(0, 0.05, 0)), Vector3(0.09, 0.07, 0.07),
			STONE[i % STONE.size()], 8, 4, 0.6)
	glow.disc(Transform3D(Basis(Vector3.RIGHT, -PI / 2), c + Vector3(0, 0.015, 0)), 0.28, Color(0.5, 0.16, 0.05), 16)
	glow.disc(Transform3D(Basis(Vector3.RIGHT, -PI / 2), c + Vector3(0, 0.02, 0)), 0.16, Color(0.95, 0.42, 0.1), 12)
	for i in 3:
		var a := TAU * i / 3.0 + 0.3
		var dir := Vector3(cos(a), 0.0, sin(a))
		var xf := Transform3D(Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.RIGHT, PI / 2 + 0.2), c - dir * 0.18 + Vector3(0, 0.04, 0))
		solid.cylinder(xf, 0.035, 0.03, 0.4, Color(0.3, 0.2, 0.13), 8, 0.7, true, false)
	# Iron tripod with a ring holding the pot.
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		var foot := c + Vector3(cos(a), 0, sin(a)) * 0.42
		var top := CAULDRON_POS + Vector3(cos(a), 0, sin(a)) * 0.2 + Vector3(0, 0.14, 0)
		var d := top - foot
		var xf := Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), foot)
		solid.cylinder(xf, 0.012, 0.012, d.length(), IRON, 6, 0.8, true, false)
	for i in 16:
		var a0 := TAU * i / 16.0
		var p := CAULDRON_POS + Vector3(cos(a0), 0, sin(a0)) * 0.205 + Vector3(0, 0.13, 0)
		solid.box(Transform3D(Basis(Vector3.UP, -a0), p), Vector3(0.015, 0.015, 0.085), IRON, 0.9, false)


func _flame_meshes() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.6, 0.2, 0.85)
	var inner := m.duplicate() as StandardMaterial3D
	inner.albedo_color = Color(1.0, 0.85, 0.5, 0.9)
	var c := Vector3(CAULDRON_POS.x, 0.02, CAULDRON_POS.z)
	for i in 7:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.045 if i < 4 else 0.03
		cone.height = 0.22 if i < 4 else 0.16
		cone.radial_segments = 6
		cone.rings = 1
		var f := MeshInstance3D.new()
		f.mesh = cone
		f.material_override = m if i < 4 else inner
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := TAU * i / 4.0 if i < 4 else TAU * i / 3.0 + 0.4
		var r := 0.09 if i < 4 else 0.04
		f.position = c + Vector3(cos(a) * r, cone.height / 2, sin(a) * r)
		add_child(f)
		_flames.append(f)


# --- Cabinet ---

func _cabinet() -> void:
	var sz := CABINET_SIZE
	var c := Vector3(0, 0, CABINET_Z)
	var back := Color(0.17, 0.24, 0.2)
	solid.box_at(c + Vector3(0, sz.y / 2, -sz.z / 2 + 0.015), Vector3(sz.x, sz.y, 0.03), back, 0.7)
	for s in [-1.0, 1.0]:
		solid.box_at(c + Vector3(s * (sz.x / 2 - 0.03), sz.y / 2, 0), Vector3(0.06, sz.y, sz.z), WOOD, 0.7)
		# Carved pilasters.
		solid.box_at(c + Vector3(s * (sz.x / 2 - 0.03), sz.y / 2, sz.z / 2 + 0.015), Vector3(0.09, sz.y - 0.1, 0.03), OAK, 0.8)
	solid.box_at(c + Vector3(0, 0.25, 0), Vector3(sz.x, 0.5, sz.z), WOOD, 0.6)
	for k in 3:
		var dx := (k - 1) * 0.66
		solid.box_at(c + Vector3(dx, 0.25, sz.z / 2 + 0.01), Vector3(0.58, 0.36, 0.02), OAK, 0.85)
		solid.sphere(Transform3D(Basis.IDENTITY, c + Vector3(dx, 0.3, sz.z / 2 + 0.03)), Vector3(0.018, 0.018, 0.018), BRASS, 6, 4)
	solid.box_at(c + Vector3(0, sz.y + 0.04, 0.02), Vector3(sz.x + 0.14, 0.08, sz.z + 0.06), DARK_WOOD, 0.9)
	solid.box_at(c + Vector3(0, sz.y - 0.05, sz.z / 2 + 0.01), Vector3(sz.x, 0.1, 0.03), OAK, 0.9)
	for y: float in SHELF_Y:
		solid.box_at(c + Vector3(0, y - 0.015, 0.0), Vector3(sz.x - 0.1, 0.03, sz.z - 0.02), OAK, 0.85)
		for k in 6:
			var x := (k - 2.5) * BOTTLE_SPACING
			solid.box_at(Vector3(x, y - 0.02, BOTTLE_Z + 0.16), Vector3(0.16, 0.035, 0.008), BRASS, 0.9, false)
	# On top: candles, a crystal ball, a small skull and a stack of books.
	var top := c.y + sz.y + 0.08
	_candle(Vector3(-0.85, top, CABINET_Z), 0.16)
	_candle(Vector3(-0.72, top, CABINET_Z + 0.06), 0.1)
	_candle(Vector3(0.88, top, CABINET_Z), 0.13)
	solid.cylinder(Transform3D(Basis.IDENTITY, Vector3(-0.25, top, CABINET_Z)), 0.06, 0.04, 0.04, BRASS, 10)
	glow.sphere(Transform3D(Basis.IDENTITY, Vector3(-0.25, top + 0.13, CABINET_Z)), Vector3(0.1, 0.1, 0.1), Color(0.55, 0.42, 0.8), 12, 8, 0.7, false)
	_skull(Vector3(0.3, top, CABINET_Z + 0.05), 0.6)
	for k in 3:
		solid.box(Transform3D(Basis(Vector3.UP, 0.1 * k), Vector3(0.62, top + 0.03 + k * 0.05, CABINET_Z)),
			Vector3(0.24 - k * 0.02, 0.05, 0.17), BOOKS[k], 0.85)


func _candle(base: Vector3, h: float) -> void:
	solid.cylinder(Transform3D(Basis.IDENTITY, base), 0.04, 0.035, 0.012, BRASS, 8)
	solid.cylinder(Transform3D(Basis.IDENTITY, base + Vector3(0, 0.012, 0)), 0.018, 0.017, h, CANDLE, 8, 0.85)
	glow.sphere(Transform3D(Basis.IDENTITY, base + Vector3(0, h + 0.035, 0)), Vector3(0.011, 0.024, 0.011), FLAME, 6, 4, 1.0, false)


func _skull(base: Vector3, s: float) -> void:
	var bone := Color(0.85, 0.8, 0.68)
	solid.sphere(Transform3D(Basis.IDENTITY, base + Vector3(0, 0.08, 0) * s), Vector3(0.07, 0.065, 0.075) * s, bone, 10, 6)
	solid.box_at(base + Vector3(0, 0.025, 0.035) * s, Vector3(0.08, 0.04, 0.06) * s, bone, 0.9)
	for e in [-1.0, 1.0]:
		solid.sphere(Transform3D(Basis.IDENTITY, base + Vector3(e * 0.025, 0.075, 0.065) * s), Vector3(0.016, 0.018, 0.01) * s,
			Color(0.1, 0.08, 0.07), 6, 4)


# --- Scroll stand (recipe) and trophy stand ---

func _scroll_stand() -> void:
	var p := SCROLL_POS
	var yaw := atan2(-p.x, -p.z) # +Z faces the seat
	var b := Basis(Vector3.UP, yaw)
	for s in [-1.0, 1.0]:
		var foot := Vector3(p.x, 0, p.z) + b * Vector3(s * 0.42, 0, 0.1)
		var top := p + b * Vector3(s * 0.4, 0.42, -0.03)
		var d := top - foot
		solid.cylinder(Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), foot), 0.018, 0.015, d.length(), WOOD, 6, 0.8, true, false)
	var back := Vector3(p.x, 0, p.z) + b * Vector3(0, 0, -0.3)
	var d2 := p + b * Vector3(0, 0.3, -0.03) - back
	solid.cylinder(Transform3D(Basis(Quaternion(Vector3.UP, d2.normalized())), back), 0.015, 0.012, d2.length(), WOOD, 6, 0.8, true, false)
	# Rollers at the top and bottom of the parchment.
	for y in [0.42, -0.42]:
		var xf := Transform3D(b * Basis(Vector3.BACK, PI / 2), p + b * Vector3(0.4, y, -0.01))
		solid.cylinder(xf, 0.022, 0.022, 0.8, DARK_WOOD, 8, 0.9, true, false)
		for s in [-1.0, 1.0]:
			solid.sphere(Transform3D(b, p + b * Vector3(s * 0.42, y, -0.01)), Vector3(0.03, 0.03, 0.03), BRASS, 6, 4, 0.8, false)


func _trophy_stand() -> void:
	var p := TROPHY_POS
	solid.box_at(Vector3(p.x, p.y - 0.02, p.z), Vector3(0.62, 0.04, 0.36), OAK, 0.9)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			solid.box_at(Vector3(p.x + sx * 0.27, (p.y - 0.04) / 2, p.z + sz * 0.14), Vector3(0.04, p.y - 0.04, 0.04), WOOD, 0.7)
	for k in 2:
		var q := Vector3(p.x + (k - 0.5) * 0.28, p.y, p.z)
		solid.cylinder(Transform3D(Basis.IDENTITY, q), 0.07, 0.06, 0.03, DARK_WOOD, 12)
		solid.cylinder(Transform3D(Basis.IDENTITY, q + Vector3(0, 0.03, 0)), 0.055, 0.055, 0.006, BRASS, 12)


# --- Furniture ---

func _workbench() -> void:
	var x := X0 + 0.38
	var z0 := -3.3
	var z1 := 0.3
	var top := 0.82
	solid.box_at(Vector3(x, top - 0.03, (z0 + z1) / 2), Vector3(0.62, 0.06, z1 - z0), OAK, 0.8)
	for z in [z0 + 0.1, z1 - 0.1, (z0 + z1) / 2]:
		for dx in [-0.25, 0.25]:
			solid.box_at(Vector3(x + dx, (top - 0.06) / 2, z), Vector3(0.06, top - 0.06, 0.06), WOOD, 0.7)
	solid.box_at(Vector3(x, 0.12, (z0 + z1) / 2), Vector3(0.5, 0.03, z1 - z0 - 0.2), WOOD, 0.8)
	# Mortar and pestle, jars, an open book, a candle pair and a scatter of herbs.
	solid.cylinder(Transform3D(Basis.IDENTITY, Vector3(x, top, -2.7)), 0.07, 0.09, 0.08, STONE[2], 12)
	solid.cylinder(Transform3D(Basis(Vector3.BACK, 0.5), Vector3(x + 0.01, top + 0.05, -2.7)), 0.015, 0.02, 0.17, STONE[0], 8)
	for k in 5:
		var jz := -2.0 + k * 0.15
		var c: Color = HERBS[k % HERBS.size()]
		solid.cylinder(Transform3D(Basis.IDENTITY, Vector3(x - 0.15, top, jz)), 0.05, 0.05, 0.12 + 0.03 * (k % 2), c.darkened(0.2), 10)
		solid.cylinder(Transform3D(Basis.IDENTITY, Vector3(x - 0.15, top + 0.12 + 0.03 * (k % 2), jz)), 0.053, 0.053, 0.02, DARK_WOOD, 10)
	var bxf := Transform3D(Basis(Vector3.UP, 0.4), Vector3(x + 0.05, top + 0.015, -0.9))
	solid.box(bxf, Vector3(0.36, 0.03, 0.26), Color(0.4, 0.15, 0.12), 0.9)
	solid.box(bxf.translated_local(Vector3(0, 0.02, 0)), Vector3(0.34, 0.012, 0.24), Color(0.92, 0.88, 0.76), 1.0, false)
	_candle(Vector3(x + 0.15, top, -0.4), 0.14)
	_candle(Vector3(x + 0.05, top, -0.32), 0.09)
	for k in 6:
		var hp := Vector3(x + _rng.randf_range(-0.2, 0.2), top + 0.01, _rng.randf_range(-1.6, -1.2))
		solid.box(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), hp), Vector3(0.1, 0.012, 0.02), HERBS[k % HERBS.size()], 0.9, false)
	# Herb bundles hanging from the beam above the bench.
	for k in 5:
		var hz := -3.0 + k * 0.32
		var hx := X0 + 0.5
		solid.box_at(Vector3(hx, H - 0.45, hz), Vector3(0.006, 0.5, 0.006), Color(0.6, 0.5, 0.35), 1.0, false)
		var c: Color = HERBS[k % HERBS.size()]
		solid.cylinder(Transform3D(Basis(Vector3.RIGHT, PI), Vector3(hx, H - 0.68, hz)), 0.02, 0.07, 0.28, c, 7, 0.75, true, false)


func _bookcase() -> void:
	var x := X1 - 0.22
	var z0 := -3.3
	var z1 := -1.3
	var h := 2.4
	solid.box_at(Vector3(x + 0.18, h / 2, (z0 + z1) / 2), Vector3(0.04, h, z1 - z0), DARK_WOOD, 0.7)
	for z in [z0, z1]:
		solid.box_at(Vector3(x, h / 2, z), Vector3(0.38, h, 0.05), WOOD, 0.7)
	for k in 6:
		var y := 0.1 + k * 0.44
		solid.box_at(Vector3(x, y, (z0 + z1) / 2), Vector3(0.38, 0.03, z1 - z0), WOOD, 0.85)
		if k == 5:
			continue
		var z := z0 + 0.05
		while z < z1 - 0.08:
			var t := _rng.randf_range(0.035, 0.07)
			var bh := _rng.randf_range(0.24, 0.36)
			var c: Color = BOOKS[_rng.randi() % BOOKS.size()]
			if _rng.randf() < 0.12:
				# A leaning book.
				solid.box(Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3(x + 0.02, y + 0.015 + bh / 2 - 0.02, z + 0.05)),
					Vector3(0.26, bh, t), c, 0.8, false)
				z += 0.14
				continue
			solid.box_at(Vector3(x + 0.02, y + 0.015 + bh / 2, z + t / 2), Vector3(0.26, bh, t), c, 0.8, false)
			solid.box_at(Vector3(x - 0.111, y + 0.015 + bh * 0.75, z + t / 2), Vector3(0.002, 0.02, t * 0.9), BRASS, 1.0, false)
			z += t + 0.004
	solid.box_at(Vector3(x, h + 0.02, (z0 + z1) / 2), Vector3(0.42, 0.04, z1 - z0 + 0.06), DARK_WOOD, 0.9)
	_skull(Vector3(x, h + 0.04, -2.0), 1.0)


func _desk() -> void:
	var x := X1 - 0.45
	var z := 0.2
	var top := 0.78
	solid.box_at(Vector3(x, top - 0.03, z), Vector3(0.7, 0.06, 1.3), OAK, 0.8)
	for dx in [-0.3, 0.3]:
		for dz in [-0.58, 0.58]:
			solid.box_at(Vector3(x + dx, (top - 0.06) / 2, z + dz), Vector3(0.06, top - 0.06, 0.06), WOOD, 0.7)
	# Glowing crystal cluster.
	var crystal := Color(0.62, 0.4, 0.85)
	for k in 5:
		var a := TAU * k / 5.0
		var xf := Transform3D(Basis(Vector3(cos(a), 0, sin(a)).cross(Vector3.UP).normalized(), 0.35 * (k % 3) * 0.5),
			Vector3(x - 0.1 + cos(a) * 0.04, top, z - 0.3 + sin(a) * 0.04))
		glow.cylinder(xf, 0.03, 0.0, 0.14 + 0.05 * (k % 2), crystal.lightened(0.1 * (k % 3)), 6, 0.6, false, false)
	solid.cylinder(Transform3D(Basis.IDENTITY, Vector3(x - 0.1, top, z - 0.3)), 0.09, 0.07, 0.03, STONE[0], 8)
	# Quill pot, parchment and a brass telescope.
	solid.cylinder(Transform3D(Basis.IDENTITY, Vector3(x + 0.15, top, z + 0.1)), 0.035, 0.03, 0.07, Color(0.12, 0.12, 0.14), 10)
	solid.box(Transform3D(Basis(Vector3.BACK, 0.35), Vector3(x + 0.17, top + 0.13, z + 0.1)), Vector3(0.01, 0.2, 0.03), CANDLE, 1.0, false)
	solid.box(Transform3D(Basis(Vector3.UP, 0.2), Vector3(x - 0.05, top + 0.003, z + 0.25)), Vector3(0.28, 0.004, 0.36), Color(0.9, 0.84, 0.68), 1.0, false)
	var t := Transform3D(Basis(Vector3.BACK, PI / 2 - 0.35) * Basis(Vector3.UP, 0.0), Vector3(x + 0.12, top + 0.05, z + 0.45))
	solid.cylinder(t, 0.03, 0.022, 0.35, BRASS, 10, 0.8, true, false)
	_candle(Vector3(x + 0.2, top, z - 0.45), 0.18)
	# A broom leaning against the wall beside the desk.
	var bx := Transform3D(Basis(Vector3.BACK, 0.18), Vector3(X1 - 0.12, 0.0, 1.3))
	solid.cylinder(bx.translated_local(Vector3(0, 0.3, 0)), 0.014, 0.014, 1.2, OAK, 6, 0.9, true, false)
	solid.cylinder(bx, 0.09, 0.03, 0.36, Color(0.7, 0.58, 0.32), 10, 0.75, true, false)


func _corner_clutter() -> void:
	# Barrels and crates in the back corners, a cauldron-sized sack and a stool.
	for k in 2:
		var p := Vector3(-2.75 + k * 0.5, 0, -3.55)
		solid.cylinder(Transform3D(Basis.IDENTITY, p), 0.22, 0.24, 0.32, WOOD, 14)
		solid.cylinder(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.32, 0)), 0.24, 0.22, 0.32, WOOD, 14)
		for y in [0.08, 0.56]:
			solid.cylinder(Transform3D(Basis.IDENTITY, p + Vector3(0, y, 0)), 0.235, 0.24, 0.035, IRON, 14, 1.0, false, false)
	solid.box(Transform3D(Basis(Vector3.UP, 0.3), Vector3(2.65, 0.22, -3.5)), Vector3(0.45, 0.44, 0.45), OAK, 0.7)
	solid.box(Transform3D(Basis(Vector3.UP, -0.2), Vector3(2.7, 0.62, -3.45)), Vector3(0.32, 0.36, 0.32), WOOD, 0.75)
	solid.sphere(Transform3D(Basis.IDENTITY, Vector3(-2.3, 0.2, -2.9)), Vector3(0.22, 0.22, 0.2), Color(0.6, 0.5, 0.35), 10, 6, 0.6)
	solid.cylinder(Transform3D(Basis.IDENTITY, Vector3(2.0, 0, 1.6)), 0.18, 0.18, 0.45, OAK, 12)


func _lanterns() -> void:
	for p: Vector3 in [Vector3(-1.7, 2.65, -1.0), Vector3(1.7, 2.65, -1.0), Vector3(0.0, 2.75, 1.2)]:
		solid.box_at(p + Vector3(0, (H - 0.12 - p.y) / 2 + 0.15, 0), Vector3(0.008, H - 0.12 - p.y - 0.3, 0.008), IRON, 1.0, false)
		solid.cylinder(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.12, 0)), 0.09, 0.02, 0.06, IRON, 6, 1.0, true, false)
		solid.cylinder(Transform3D(Basis.IDENTITY, p - Vector3(0, 0.13, 0)), 0.08, 0.08, 0.02, IRON, 6, 1.0, true, false)
		glow.cylinder(Transform3D(Basis.IDENTITY, p - Vector3(0, 0.11, 0)), 0.065, 0.075, 0.23, Color(1.0, 0.8, 0.5), 6, 0.85, true, false)
		for k in 6:
			var a := TAU * k / 6.0
			solid.box_at(p + Vector3(cos(a) * 0.08, 0.0, sin(a) * 0.08), Vector3(0.01, 0.25, 0.01), IRON, 1.0, false)


func _floating_candles() -> void:
	var mat := MeshBatch.material()
	var gmat := MeshBatch.material(true)
	for k in 7:
		var a := TAU * k / 7.0 + 0.3
		var p := Vector3(cos(a) * 1.6, 2.35 + 0.15 * (k % 3), -1.3 + sin(a) * 1.4)
		var node := Node3D.new()
		node.position = p
		node.set_meta("base", p)
		node.set_meta("phase", a * 3.0)
		var mb := MeshBatch.new()
		var h := 0.12 + 0.05 * (k % 3)
		mb.cylinder(Transform3D.IDENTITY, 0.02, 0.019, h, CANDLE, 8, 0.8)
		var gb := MeshBatch.new()
		gb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, h + 0.03, 0)), Vector3(0.012, 0.026, 0.012), FLAME, 6, 4, 1.0, false)
		mb.commit(node, mat, "Wax")
		gb.commit(node, gmat, "Flame")
		add_child(node)
		_floaters.append(node)


func _lights() -> void:
	fire_light = OmniLight3D.new()
	fire_light.position = Vector3(CAULDRON_POS.x, 0.25, CAULDRON_POS.z + 0.3)
	fire_light.light_color = Color(1.0, 0.55, 0.25)
	fire_light.light_energy = 1.4
	fire_light.omni_range = 3.2
	add_child(fire_light)
	brew_light = OmniLight3D.new()
	brew_light.position = CAULDRON_POS + Vector3(0, 0.75, 0.1)
	brew_light.light_energy = 0.9
	brew_light.omni_range = 3.0
	add_child(brew_light)
	var warm := OmniLight3D.new()
	warm.position = Vector3(0, 2.9, -0.8)
	warm.light_color = Color(1.0, 0.82, 0.6)
	warm.light_energy = 0.9
	warm.omni_range = 7.0
	warm.omni_attenuation = 0.6
	add_child(warm)


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for i in _flames.size():
		var f := _flames[i]
		var s := 1.0 + 0.22 * sin(t * (9.0 + i) + i * 1.7) + 0.1 * sin(t * 23.0 + i)
		f.scale = Vector3(1.0 - 0.1 * (s - 1.0), s, 1.0 - 0.1 * (s - 1.0))
	if fire_light != null:
		fire_light.light_energy = 1.3 + 0.25 * sin(t * 11.0) + 0.15 * sin(t * 27.0)
	for n in _floaters:
		var base: Vector3 = n.get_meta("base")
		var ph: float = n.get_meta("phase")
		n.position = base + Vector3(0, 0.04 * sin(t * 1.1 + ph), 0)
		n.rotation.y += delta * 0.1
