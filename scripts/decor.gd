class_name Decor
extends Node3D
## The workshop's look: a bright maker loft with pale timber floor, sage wainscot,
## daylight windows on the left, timber beams and skylights, a lounge corner,
## a back workbench and storage racks.
##
## Study constraints this file must keep:
## - Nothing stands between the seat and the table, the status panels or the parts shelf.
##   The self-test checks every solid piece (`blockers`) against those sightlines.
## - The wall behind the table and the wall behind the shelf stay plain, so the ghost,
##   guide beam, halos and shelf bricks keep their contrast.
## - No saturated yellow, red, blue or cyan (reserved for halos), and nothing moves.
## - Everything is static vertex-coloured geometry merged into two meshes (two draw calls),
##   with no extra lights: the table, baseplate and bricks are lit exactly as before.
## Lives under Room.shell, so passthrough hides it with the rest of the room.

const PLASTER := Color(0.9, 0.87, 0.8)
const WAINSCOT := Color(0.42, 0.5, 0.43)
const BATTEN := Color(0.37, 0.45, 0.38)
const TRIM := Color(0.5, 0.37, 0.26)
const DARK_WOOD := Color(0.36, 0.26, 0.19)
const CEILING := Color(0.8, 0.75, 0.67)
const FRAME := Color(0.24, 0.22, 0.2)
const PLANKS := [Color(0.8, 0.7, 0.56), Color(0.77, 0.66, 0.52), Color(0.83, 0.73, 0.59), Color(0.75, 0.65, 0.51)]
const LEAVES := [Color(0.3, 0.45, 0.27), Color(0.36, 0.5, 0.3), Color(0.25, 0.39, 0.24), Color(0.4, 0.53, 0.33)]
const SKY_TOP := Color(0.62, 0.77, 0.9)
const SKY_LOW := Color(0.96, 0.92, 0.82)
const LAMP := Color(1.0, 0.95, 0.84)

var solid := MeshBatch.new()
var glow := MeshBatch.new()
## World AABBs of every solid decor piece (furniture, plants, fittings; not floor or walls).
var blockers: Array[AABB] = []

var _x0: float
var _x1: float
var _z0: float
var _z1: float
var _h: float
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	var c := PPConfig.ROOM_CENTER
	var half := PPConfig.ROOM_SIZE / 2.0
	_x0 = c.x - half; _x1 = c.x + half
	_z0 = c.z - half; _z1 = c.z + half
	_h = PPConfig.ROOM_HEIGHT
	_rng.seed = 7

	_floor()
	_walls()
	_ceiling()
	solid.blockers.clear()
	_pendants()
	_lounge()
	_workbench()
	_storage()
	_plants()
	_giant_bricks()
	_maker_table()
	_communal_table()
	_art()
	blockers = solid.blockers.duplicate()
	solid.commit(self, MeshBatch.material(), "DecorSolid")
	glow.commit(self, MeshBatch.material(true), "DecorGlow")
	_sign()


# --- Shell ----------------------------------------------------------------

func _floor() -> void:
	# Pale ash planks running toward the table, staggered, with a little tone variation.
	var w := 0.2
	var x := _x0
	while x < _x1 - 0.001:
		var z := _z0 - _rng.randf_range(0.0, 1.8)
		while z < _z1:
			var plank_len := _rng.randf_range(1.4, 2.6)
			var za := maxf(z, _z0)
			var zb := minf(z + plank_len, _z1)
			var col: Color = PLANKS[_rng.randi() % PLANKS.size()]
			col = MeshBatch.shade(col, _rng.randf_range(0.97, 1.03))
			solid.quad(Vector3(x, 0, za), Vector3(x + w, 0, za), Vector3(x + w, 0, zb), Vector3(x, 0, zb),
				Vector3.UP, col)
			z += plank_len
		x += w
	# Work-zone rug under the seat and the table: moss field, cream border.
	solid.box_at(Vector3(0, 0.003, -1.55), Vector3(3.0, 0.006, 5.3), Color(0.86, 0.82, 0.72), 1.0, false)
	solid.box_at(Vector3(0, 0.0065, -1.55), Vector3(2.7, 0.007, 5.0), Color(0.4, 0.44, 0.33), 1.0, false)


## Wall frame: local X runs along the wall, Y up, Z points into the room, origin at floor level.
func _wall_frame(i: int) -> Array:
	match i:
		0: return [Transform3D(Basis(Vector3.RIGHT, Vector3.UP, Vector3.BACK), Vector3(_x0, 0, _z0)), _x1 - _x0]
		1: return [Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), Vector3(_x0, 0, _z1)), _z1 - _z0]
		2: return [Transform3D(Basis(Vector3.LEFT, Vector3.UP, Vector3.FORWARD), Vector3(_x1, 0, _z1)), _x1 - _x0]
		_: return [Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(_x1, 0, _z0)), _z1 - _z0]


func _walls() -> void:
	# Window runs, in wall-local metres: front wall left of the table, most of the left wall.
	var windows := {0: [[0.9, 6.6]], 1: [[2.4, 8.2], [10.4, 17.6]]}
	for i in 4:
		var fr: Array = _wall_frame(i)
		var xf: Transform3D = fr[0]
		var L: float = fr[1]
		var at := func(x: float, y: float, z: float) -> Transform3D: return xf * Transform3D(Basis.IDENTITY, Vector3(x, y, z))
		solid.box(at.call(L / 2, _h / 2, -0.05), Vector3(L + 0.2, _h, 0.1), PLASTER, 0.86)
		# Sage wainscot with vertical battens, a timber rail, skirting and a crown.
		solid.box(at.call(L / 2, 0.55, 0.012), Vector3(L, 1.1, 0.024), WAINSCOT, 0.8)
		var bx := 0.3
		while bx < L:
			solid.box(at.call(bx, 0.6, 0.03), Vector3(0.035, 0.96, 0.016), BATTEN, 0.85)
			bx += 0.6
		solid.box(at.call(L / 2, 1.12, 0.035), Vector3(L, 0.05, 0.05), TRIM, 0.9)
		solid.box(at.call(L / 2, 0.07, 0.035), Vector3(L, 0.14, 0.04), DARK_WOOD, 0.85)
		solid.box(at.call(L / 2, _h - 0.06, 0.04), Vector3(L, 0.12, 0.06), TRIM, 0.95)
		for span in windows.get(i, []):
			_window_run(xf, span[0], span[1])


## A run of tall panes with a timber sill, a transom and a landscape outside.
func _window_run(xf: Transform3D, a: float, b: float) -> void:
	var sill := 1.2
	var top := _h - 0.55
	var transom := top - 0.6
	var at := func(x: float, y: float, z: float) -> Transform3D: return xf * Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	var p := func(x: float, y: float) -> Vector3: return xf * Vector3(x, y, 0.004)
	var n := (xf.basis * Vector3.BACK).normalized()
	# Sky, then two hill bands and a few trees, drawn flat on the wall (unshaded).
	glow.quad(p.call(a, sill), p.call(b, sill), p.call(b, top), p.call(a, top), n, SKY_LOW, SKY_LOW, SKY_TOP, SKY_TOP)
	var steps := int((b - a) / 0.25)
	for k in steps:
		var xa := a + (b - a) * k / steps
		var xb := a + (b - a) * (k + 1) / steps
		var gxa := (xf * Vector3(xa, 0, 0))
		var gxb := (xf * Vector3(xb, 0, 0))
		var far_a := sill + 0.55 + 0.22 * sin(gxa.x * 0.7 + gxa.z * 0.5) + 0.1 * sin(gxa.z * 1.9 + gxa.x * 1.3)
		var far_b := sill + 0.55 + 0.22 * sin(gxb.x * 0.7 + gxb.z * 0.5) + 0.1 * sin(gxb.z * 1.9 + gxb.x * 1.3)
		var near_a := sill + 0.28 + 0.12 * sin(gxa.x * 1.1 - gxa.z * 0.9)
		var near_b := sill + 0.28 + 0.12 * sin(gxb.x * 1.1 - gxb.z * 0.9)
		var far_c := Color(0.66, 0.74, 0.68)
		var near_c := Color(0.47, 0.58, 0.43)
		glow.quad(xf * Vector3(xa, sill, 0.006), xf * Vector3(xb, sill, 0.006),
			xf * Vector3(xb, far_b, 0.006), xf * Vector3(xa, far_a, 0.006), n, far_c)
		glow.quad(xf * Vector3(xa, sill, 0.008), xf * Vector3(xb, sill, 0.008),
			xf * Vector3(xb, near_b, 0.008), xf * Vector3(xa, near_a, 0.008), n, near_c)
	var tx := a + 0.5
	while tx < b - 0.3:
		var hgt := _rng.randf_range(0.25, 0.5)
		var r := _rng.randf_range(0.12, 0.22)
		glow.quad(xf * Vector3(tx - 0.015, sill, 0.009), xf * Vector3(tx + 0.015, sill, 0.009),
			xf * Vector3(tx + 0.015, sill + hgt, 0.009), xf * Vector3(tx - 0.015, sill + hgt, 0.009), n, Color(0.3, 0.27, 0.22))
		glow.disc(at.call(tx, sill + hgt + r * 0.6, 0.01), r, Color(0.34, 0.47, 0.33))
		tx += _rng.randf_range(0.9, 2.2)
	# Frame: head, sill, transom and mullions; panes about 1.2 m wide.
	solid.box(at.call((a + b) / 2, top + 0.04, 0.04), Vector3(b - a + 0.16, 0.08, 0.08), FRAME, 0.95, false)
	solid.box(at.call((a + b) / 2, sill - 0.02, 0.13), Vector3(b - a + 0.24, 0.05, 0.26), TRIM, 0.9, false)
	solid.box(at.call((a + b) / 2, transom, 0.035), Vector3(b - a, 0.05, 0.05), FRAME, 0.95, false)
	var panes := maxi(1, roundi((b - a) / 1.2))
	for k in panes + 1:
		var mx := a + (b - a) * k / panes
		var wdt := 0.08 if k == 0 or k == panes else 0.05
		solid.box(at.call(mx, (sill + top) / 2, 0.04), Vector3(wdt, top - sill, 0.07), FRAME, 0.95, false)


func _ceiling() -> void:
	var cx := (_x0 + _x1) / 2
	glow.quad(Vector3(_x0 - 0.1, _h, _z0 - 0.1), Vector3(_x1 + 0.1, _h, _z0 - 0.1),
		Vector3(_x1 + 0.1, _h, _z1 + 0.1), Vector3(_x0 - 0.1, _h, _z1 + 0.1), Vector3.DOWN, CEILING)
	# Timber beams across the room every 2.5 m, skylights between alternate pairs.
	var z := _z0 + 1.25
	while z < _z1:
		solid.box_at(Vector3(cx, _h - 0.13, z), Vector3(_x1 - _x0, 0.26, 0.18), DARK_WOOD, 0.8)
		z += 2.5
	for sz in [_z0 + 2.5, _z0 + 7.5, _z0 + 12.5, _z0 + 17.5]:
		for sx in [-4.5, 0.0, 4.5]:
			var w := Vector2(2.4, 1.5)
			glow.quad(Vector3(sx - w.x / 2, _h - 0.002, sz - w.y / 2), Vector3(sx + w.x / 2, _h - 0.002, sz - w.y / 2),
				Vector3(sx + w.x / 2, _h - 0.002, sz + w.y / 2), Vector3(sx - w.x / 2, _h - 0.002, sz + w.y / 2),
				Vector3.DOWN, Color(0.86, 0.9, 0.91))
			solid.box_at(Vector3(sx, _h - 0.03, sz - w.y / 2), Vector3(w.x + 0.1, 0.06, 0.06), FRAME, 1.0, false)
			solid.box_at(Vector3(sx, _h - 0.03, sz + w.y / 2), Vector3(w.x + 0.1, 0.06, 0.06), FRAME, 1.0, false)
			solid.box_at(Vector3(sx - w.x / 2, _h - 0.03, sz), Vector3(0.06, 0.06, w.y), FRAME, 1.0, false)
			solid.box_at(Vector3(sx + w.x / 2, _h - 0.03, sz), Vector3(0.06, 0.06, w.y), FRAME, 1.0, false)


# --- Furniture --------------------------------------------------------------

func _pendant(pos: Vector3) -> void:
	# pos = bottom rim of the shade. Cord to the ceiling, conical shade, glowing bulb.
	var shade_h := 0.22
	solid.box_at(Vector3(pos.x, (pos.y + shade_h + _h) / 2, pos.z), Vector3(0.012, _h - pos.y - shade_h, 0.012),
		FRAME, 1.0)
	solid.cylinder(Transform3D(Basis.IDENTITY, pos), 0.2, 0.05, shade_h, Color(0.2, 0.24, 0.22), 14, 0.9, false)
	solid.cylinder(Transform3D(Basis.IDENTITY, pos + Vector3(0, shade_h, 0)), 0.05, 0.04, 0.03, TRIM, 10)
	glow.sphere(Transform3D(Basis.IDENTITY, pos + Vector3(0, 0.05, 0)), Vector3.ONE * 0.07, LAMP, 8, 5, 1.0, false)
	glow.disc(Transform3D(Basis(Vector3.RIGHT, PI / 2), pos + Vector3(0, 0.12, 0)), 0.17, Color(0.98, 0.9, 0.76))


func _pendants() -> void:
	# Two over the build table, off its centre line so no cord reads as the goal beam.
	var tz := -PPConfig.TABLE_DISTANCE
	_pendant(Vector3(-1.0, 2.55, tz))
	_pendant(Vector3(1.0, 2.55, tz))
	for x in [-3.0, 0.0, 3.0]:
		_pendant(Vector3(x, 2.3, _z1 - 0.9))
	_pendant(Vector3(-7.4, 2.2, _z0 + 2.6))


func _lounge() -> void:
	# Front-left corner by the windows: rug, sofa, armchair, coffee table, floor lamp, bookcase.
	var c := Vector3(_x0 + 2.6, 0, _z0 + 2.2)
	solid.box_at(c + Vector3(0, 0.004, 0), Vector3(3.6, 0.008, 2.8), Color(0.82, 0.76, 0.66), 1.0, false)
	for k in 5:
		solid.box_at(c + Vector3(-1.4 + k * 0.7, 0.0085, 0), Vector3(0.12, 0.004, 2.6), Color(0.66, 0.55, 0.46), 1.0, false)
	var sofa := Color(0.33, 0.37, 0.4)
	# Sofa against the front wall, facing into the room.
	var s := c + Vector3(0, 0, -1.05)
	solid.box_at(s + Vector3(0, 0.22, 0), Vector3(2.2, 0.3, 0.85), sofa)
	solid.box_at(s + Vector3(0, 0.55, -0.33), Vector3(2.2, 0.5, 0.2), sofa)
	for sx in [-1.05, 1.05]:
		solid.box_at(s + Vector3(sx, 0.4, 0), Vector3(0.18, 0.36, 0.85), sofa)
	for sx in [-0.5, 0.5]:
		solid.box_at(s + Vector3(sx, 0.42, 0.05), Vector3(0.95, 0.12, 0.7), MeshBatch.shade(sofa, 1.12), 0.9)
	solid.box(Transform3D(Basis(Vector3.RIGHT, -0.25), s + Vector3(-0.6, 0.62, -0.16)), Vector3(0.4, 0.38, 0.12),
		Color(0.85, 0.78, 0.62))
	solid.box(Transform3D(Basis(Vector3.RIGHT, -0.25).rotated(Vector3.UP, 0.2), s + Vector3(0.65, 0.62, -0.16)),
		Vector3(0.38, 0.36, 0.12), Color(0.62, 0.5, 0.58))
	# Armchair turned toward the sofa.
	var a := Transform3D(Basis(Vector3.UP, -PI / 2.6), c + Vector3(1.35, 0, 0.55))
	var chair := Color(0.55, 0.43, 0.34)
	solid.box(a * Transform3D(Basis.IDENTITY, Vector3(0, 0.22, 0)), Vector3(0.8, 0.3, 0.8), chair)
	solid.box(a * Transform3D(Basis.IDENTITY, Vector3(0, 0.55, -0.32)), Vector3(0.8, 0.55, 0.16), chair)
	for sx in [-0.37, 0.37]:
		solid.box(a * Transform3D(Basis.IDENTITY, Vector3(sx, 0.42, 0)), Vector3(0.12, 0.3, 0.8), chair)
	# Coffee table with a book stack and a mug.
	var t := c + Vector3(0, 0, 0.15)
	solid.box_at(t + Vector3(0, 0.38, 0), Vector3(1.1, 0.05, 0.6), TRIM, 0.95)
	for lx in [-0.5, 0.5]:
		for lz in [-0.25, 0.25]:
			solid.box_at(t + Vector3(lx, 0.18, lz), Vector3(0.04, 0.36, 0.04), DARK_WOOD)
	solid.box_at(t + Vector3(-0.25, 0.425, 0.0), Vector3(0.3, 0.04, 0.22), Color(0.3, 0.38, 0.34), 0.9)
	solid.box_at(t + Vector3(-0.24, 0.46, 0.01), Vector3(0.26, 0.03, 0.2), Color(0.85, 0.82, 0.74), 0.9)
	solid.cylinder(Transform3D(Basis.IDENTITY, t + Vector3(0.25, 0.405, 0.05)), 0.04, 0.04, 0.09, Color(0.88, 0.86, 0.8), 10)
	# Floor lamp beside the sofa.
	var l := s + Vector3(-1.45, 0, 0.1)
	solid.cylinder(Transform3D(Basis.IDENTITY, l), 0.16, 0.16, 0.03, FRAME, 12)
	solid.box_at(l + Vector3(0, 0.8, 0), Vector3(0.025, 1.55, 0.025), FRAME, 1.0)
	solid.cylinder(Transform3D(Basis.IDENTITY, l + Vector3(0, 1.48, 0)), 0.24, 0.17, 0.3, Color(0.92, 0.88, 0.78), 14, 0.95, false)
	glow.disc(Transform3D(Basis(Vector3.RIGHT, PI / 2), l + Vector3(0, 1.5, 0)), 0.22, LAMP)
	# Low bookcase under the left windows.
	_bookcase(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(_x0 + 0.25, 0, _z0 + 5.4)), 2.4, 1.0)


func _bookcase(xf: Transform3D, w: float, h: float) -> void:
	var depth := 0.36
	var at := func(x: float, y: float, z: float) -> Transform3D: return xf * Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	solid.box(at.call(0, h / 2, -depth / 2 + 0.01), Vector3(w, h, 0.02), DARK_WOOD, 0.8)
	for sx in [-w / 2, w / 2]:
		solid.box(at.call(sx, h / 2, 0), Vector3(0.03, h, depth), TRIM)
	var levels := maxi(2, int(h / 0.38))
	for k in levels + 1:
		var y := h * k / levels
		solid.box(at.call(0, y, 0), Vector3(w, 0.025, depth), TRIM, 0.9)
		if k == levels:
			break
		var bx := -w / 2 + 0.05
		while bx < w / 2 - 0.12:
			var bw := _rng.randf_range(0.025, 0.05)
			var bh := _rng.randf_range(0.2, 0.3)
			var col := Color.from_hsv(_rng.randf_range(0.05, 0.45), _rng.randf_range(0.15, 0.4), _rng.randf_range(0.45, 0.8))
			if _rng.randf() < 0.12:
				bx += 0.12 # a gap now and then
				continue
			solid.box(at.call(bx + bw / 2, y + 0.0125 + bh / 2, 0.02), Vector3(bw, bh, 0.24), col, 0.9)
			bx += bw + 0.004


func _workbench() -> void:
	# Long bench on the back wall (behind the seat) with a pegboard, tools and a jar shelf.
	var fr: Array = _wall_frame(2)
	var xf: Transform3D = fr[0]
	var at := func(x: float, y: float, z: float) -> Transform3D: return xf * Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	var a := 5.2
	var b := 14.8
	var mid := (a + b) / 2
	var w := b - a
	solid.box(at.call(mid, 0.9, 0.42), Vector3(w, 0.06, 0.78), Color(0.7, 0.56, 0.4), 0.9)
	solid.box(at.call(mid, 0.2, 0.42), Vector3(w - 0.1, 0.03, 0.7), TRIM, 0.9)
	var lx := a + 0.06
	while lx <= b:
		solid.box(at.call(lx, 0.44, 0.08), Vector3(0.06, 0.88, 0.06), DARK_WOOD)
		solid.box(at.call(lx, 0.44, 0.76), Vector3(0.06, 0.88, 0.06), DARK_WOOD)
		lx += (w - 0.12) / 4
	# Bins under the bench.
	var bin_cols := [Color(0.85, 0.82, 0.74), Color(0.42, 0.5, 0.43), Color(0.7, 0.6, 0.48), Color(0.62, 0.5, 0.58)]
	var bxp := a + 0.5
	var k := 0
	while bxp < b - 0.3:
		solid.box(at.call(bxp, 0.36, 0.42), Vector3(0.5, 0.3, 0.5), bin_cols[k % bin_cols.size()], 0.85)
		bxp += 0.75
		k += 1
	# Pegboard and tool silhouettes.
	solid.box(at.call(mid, 1.75, 0.02), Vector3(w - 0.6, 1.1, 0.02), Color(0.78, 0.68, 0.53), 0.95)
	var tool := Color(0.28, 0.27, 0.27)
	var tx := a + 0.7
	while tx < b - 0.7:
		match _rng.randi() % 4:
			0: # hammer
				solid.box(at.call(tx, 1.75, 0.045), Vector3(0.03, 0.34, 0.025), TRIM, 0.9)
				solid.box(at.call(tx, 1.93, 0.045), Vector3(0.14, 0.04, 0.03), tool, 0.9)
			1: # saw
				solid.box(at.call(tx, 1.75, 0.04), Vector3(0.16, 0.42, 0.01), Color(0.7, 0.7, 0.68), 0.9)
				solid.box(at.call(tx, 1.98, 0.045), Vector3(0.18, 0.1, 0.03), TRIM, 0.9)
			2: # wrench set
				for j in 4:
					solid.box(at.call(tx - 0.12 + j * 0.08, 1.72 - j * 0.02, 0.04), Vector3(0.025, 0.22 + j * 0.04, 0.012), tool, 0.9)
			_: # clamp
				solid.box(at.call(tx, 1.8, 0.045), Vector3(0.04, 0.32, 0.025), tool, 0.9)
				solid.box(at.call(tx + 0.06, 1.95, 0.045), Vector3(0.14, 0.03, 0.025), tool, 0.9)
				solid.box(at.call(tx + 0.06, 1.65, 0.045), Vector3(0.14, 0.03, 0.025), Color(0.55, 0.38, 0.28), 0.9)
		tx += _rng.randf_range(0.45, 0.7)
	# Jar shelf above the pegboard.
	solid.box(at.call(mid, 2.5, 0.14), Vector3(w - 0.6, 0.04, 0.28), TRIM, 0.9)
	var jx := a + 0.6
	while jx < b - 0.5:
		var r := _rng.randf_range(0.05, 0.08)
		var jh := _rng.randf_range(0.12, 0.22)
		var col := Color.from_hsv(_rng.randf_range(0.05, 0.4), _rng.randf_range(0.1, 0.35), _rng.randf_range(0.6, 0.88))
		solid.cylinder(at.call(jx, 2.52, 0.14), r, r, jh, col, 10)
		solid.cylinder(at.call(jx, 2.52 + jh, 0.14), r * 0.9, r * 0.9, 0.025, FRAME, 10)
		jx += r * 2 + _rng.randf_range(0.06, 0.2)
	# Two stools in front of the bench.
	for sx in [mid - 1.6, mid + 1.4]:
		var sp: Transform3D = at.call(sx, 0, 1.15)
		solid.cylinder(sp * Transform3D(Basis.IDENTITY, Vector3(0, 0.66, 0)), 0.19, 0.19, 0.05, TRIM, 14)
		for ang in [0.0, TAU / 3, 2 * TAU / 3]:
			var o := Vector3(cos(ang), 0, sin(ang)) * 0.13
			solid.box(sp * Transform3D(Basis.IDENTITY, o + Vector3(0, 0.33, 0)), Vector3(0.035, 0.66, 0.035), FRAME)


func _storage() -> void:
	# Tall racks of boxes on the right wall, well behind the shelf's direction.
	var fr: Array = _wall_frame(3)
	var xf: Transform3D = fr[0]
	var at := func(x: float, y: float, z: float) -> Transform3D: return xf * Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	var unit_w := 1.3
	var depth := 0.5
	var h := 2.5
	var box_cols := [Color(0.72, 0.6, 0.44), Color(0.68, 0.56, 0.4), Color(0.85, 0.82, 0.74),
		Color(0.42, 0.5, 0.43), Color(0.62, 0.5, 0.58), Color(0.55, 0.43, 0.34)]
	var u := 8.6
	while u + unit_w < 19.4:
		var cx := u + unit_w / 2
		for sx in [u, u + unit_w]:
			solid.box(at.call(sx, h / 2, depth / 2), Vector3(0.04, h, depth), FRAME, 0.9)
		for lv in 5:
			var y := 0.08 + lv * 0.6
			solid.box(at.call(cx, y, depth / 2), Vector3(unit_w, 0.03, depth), TRIM, 0.95)
			if lv == 4:
				break
			var bxp := u + 0.08
			while bxp < u + unit_w - 0.25:
				var bw := _rng.randf_range(0.28, 0.42)
				if bxp + bw > u + unit_w - 0.06:
					break
				var bh := _rng.randf_range(0.25, 0.45)
				var col: Color = box_cols[_rng.randi() % box_cols.size()]
				solid.box(at.call(bxp + bw / 2, y + 0.015 + bh / 2, depth / 2 + 0.02), Vector3(bw, bh, depth - 0.08), col, 0.85)
				bxp += bw + _rng.randf_range(0.03, 0.08)
		u += unit_w + 0.15
	# A ladder leaning on the racks.
	var lad := xf * Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(14.0, 0, 0.95))
	for sx in [-0.22, 0.22]:
		solid.box(lad * Transform3D(Basis.IDENTITY, Vector3(sx, 1.4, 0)), Vector3(0.05, 2.8, 0.05), TRIM)
	for k in 9:
		solid.box(lad * Transform3D(Basis.IDENTITY, Vector3(0, 0.25 + k * 0.3, 0)), Vector3(0.44, 0.03, 0.04), TRIM, 0.95)


func _plant(pos: Vector3, height: float, spread: float, pot := Color(0.85, 0.82, 0.75)) -> void:
	var pot_h := clampf(height * 0.22, 0.25, 0.45)
	var pot_r := clampf(spread * 0.45, 0.14, 0.3)
	solid.cylinder(Transform3D(Basis.IDENTITY, pos), pot_r * 0.8, pot_r, pot_h, pot, 14)
	solid.cylinder(Transform3D(Basis.IDENTITY, pos + Vector3(0, pot_h - 0.02, 0)), pot_r * 0.95, pot_r * 0.95, 0.025, Color(0.32, 0.25, 0.2), 14)
	if height > 1.0:
		solid.box_at(pos + Vector3(0, pot_h + (height - pot_h) * 0.35, 0), Vector3(0.04, (height - pot_h) * 0.7, 0.04), Color(0.4, 0.31, 0.22))
	var blobs := int(5 + height * 4)
	for k in blobs:
		var t := float(k) / blobs
		var y := lerpf(pot_h + 0.1, height - spread * 0.25, t * t * 0.6 + t * 0.4) if height > 1.0 else pot_h + _rng.randf_range(0.05, height - pot_h)
		var ang := _rng.randf() * TAU
		var rad := _rng.randf_range(0.0, spread * 0.5) * (0.6 + 0.4 * t)
		var p := pos + Vector3(cos(ang) * rad, y, sin(ang) * rad)
		var r := spread * _rng.randf_range(0.22, 0.34)
		var rot := Basis(Vector3.UP, _rng.randf() * TAU)
		solid.sphere(Transform3D(rot, p), Vector3(r, r * 0.75, r), LEAVES[_rng.randi() % LEAVES.size()], 7, 4)


func _plants() -> void:
	_plant(Vector3(_x0 + 0.6, 0, _z0 + 0.6), 2.0, 0.9)
	_plant(Vector3(_x0 + 0.55, 0, _z1 - 8.3 - 0.9), 1.8, 0.8, Color(0.3, 0.3, 0.3))
	_plant(Vector3(_x0 + 0.6, 0, _z1 - 0.7), 1.6, 0.8)
	_plant(Vector3(_x1 - 0.6, 0, _z1 - 0.6), 2.1, 0.9, Color(0.3, 0.3, 0.3))
	_plant(Vector3(_x0 + 4.8, 0, _z0 + 0.5), 1.2, 0.6, Color(0.7, 0.55, 0.42))
	# Small plants along the left window sills.
	var z := _z1 - 2.8
	while z > _z0 + 8.6:
		if absf(z - (_z1 - 9.3)) > 1.2:
			_plant(Vector3(_x0 + 0.14, 1.2, z), 0.45, 0.3, Color(0.86, 0.84, 0.78))
		z -= _rng.randf_range(1.6, 2.6)
	_plant(Vector3(_x1 - 2.0, 0.92, _z1 - 0.3), 0.4, 0.28)


func _giant_bricks() -> void:
	# Oversized toy bricks used as seats in the back-left corner: the room's nod to the task,
	# in muted colours that cannot be mistaken for the shelf parts.
	var p := 0.22
	var defs := [
		[Vector3(_x0 + 1.6, 0, _z1 - 2.4), Vector2i(2, 4), 0.2, Color(0.85, 0.82, 0.74)],
		[Vector3(_x0 + 2.9, 0, _z1 - 1.6), Vector2i(2, 2), -0.5, Color(0.62, 0.5, 0.58)],
		[Vector3(_x0 + 1.7, 0.19, _z1 - 2.2), Vector2i(2, 2), 0.9, Color(0.48, 0.56, 0.6)],
	]
	for d in defs:
		var studs: Vector2i = d[1]
		var xf := Transform3D(Basis(Vector3.UP, d[2]), d[0])
		var h := 0.19
		var size := Vector3(studs.x * p, h, studs.y * p)
		solid.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, h / 2, 0)), size, d[3], 0.85)
		for ix in studs.x:
			for iz in studs.y:
				var o := Vector3((ix - (studs.x - 1) / 2.0) * p, h, (iz - (studs.y - 1) / 2.0) * p)
				solid.cylinder(xf * Transform3D(Basis.IDENTITY, o), 0.048, 0.048, 0.034, d[3], 12, 0.95)


func _stool(pos: Vector3, seat_h := 0.66) -> void:
	solid.cylinder(Transform3D(Basis.IDENTITY, pos + Vector3(0, seat_h, 0)), 0.19, 0.19, 0.05, TRIM, 14)
	for ang in [0.3, 0.3 + TAU / 3, 0.3 + 2 * TAU / 3]:
		var o := Vector3(cos(ang), 0, sin(ang)) * 0.13
		solid.box_at(pos + o + Vector3(0, seat_h / 2, 0), Vector3(0.035, seat_h, 0.035), FRAME)


func _table(xf: Transform3D, size: Vector3, top_col: Color) -> void:
	# size = (width, top height, depth); a thick timber top on dark steel legs.
	solid.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, size.y - 0.03, 0)), Vector3(size.x, 0.06, size.z), top_col, 0.9)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			solid.box(xf * Transform3D(Basis.IDENTITY, Vector3(sx * (size.x / 2 - 0.08), (size.y - 0.06) / 2, sz * (size.z / 2 - 0.08))),
				Vector3(0.05, size.y - 0.06, 0.05), FRAME)
	solid.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.22, 0)), Vector3(size.x - 0.16, 0.03, size.z - 0.16), TRIM, 0.9)


func _maker_table() -> void:
	# A crafting island to the participant's left, beside (not in front of) the seat.
	var xf := Transform3D(Basis(Vector3.UP, 0.08), Vector3(-5.2, 0, -0.6))
	var at := func(x: float, y: float, z: float) -> Transform3D: return xf * Transform3D(Basis.IDENTITY, Vector3(x, y, z))
	_table(xf, Vector3(2.8, 0.92, 1.1), Color(0.7, 0.56, 0.4))
	solid.box(at.call(-0.5, 0.925, 0.05), Vector3(1.1, 0.008, 0.7), Color(0.34, 0.42, 0.38), 1.0) # cutting mat
	solid.box(at.call(-0.6, 0.935, 0.0), Vector3(0.5, 0.012, 0.36), Color(0.9, 0.88, 0.82), 1.0)  # sketch paper
	solid.box(at.call(0.75, 1.02, -0.2), Vector3(0.45, 0.18, 0.32), Color(0.72, 0.6, 0.44), 0.85)  # parts box
	solid.box(at.call(0.75, 1.13, -0.2), Vector3(0.47, 0.03, 0.34), Color(0.65, 0.53, 0.38), 0.95)
	solid.box(at.call(1.15, 0.98, 0.25), Vector3(0.22, 0.1, 0.16), Color(0.62, 0.5, 0.58), 0.85)
	# Desk lamp.
	solid.cylinder(at.call(0.15, 0.92, -0.35), 0.08, 0.08, 0.02, FRAME, 10)
	solid.box(xf * Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0.15, 1.12, -0.3)), Vector3(0.02, 0.4, 0.02), FRAME)
	solid.cylinder(xf * Transform3D(Basis(Vector3.RIGHT, 2.4), Vector3(0.15, 1.33, -0.2)), 0.08, 0.03, 0.12, Color(0.2, 0.24, 0.22), 10, 0.9, false)
	for k in 3:
		_stool(xf * Vector3(-0.9 + k * 0.9, 0, 0.85))


func _communal_table() -> void:
	# Long table with chairs behind the participant on the right.
	var xf := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(5.6, 0, 3.0))
	_table(xf, Vector3(3.2, 0.76, 1.0), Color(0.62, 0.47, 0.33))
	var chair := Color(0.42, 0.5, 0.43)
	for k in 3:
		for side in [-1, 1]:
			var c := xf * Transform3D(Basis(Vector3.UP, 0.0 if side > 0 else PI), Vector3(-1.0 + k * 1.0, 0, side * 0.75))
			solid.box(c * Transform3D(Basis.IDENTITY, Vector3(0, 0.46, 0)), Vector3(0.44, 0.04, 0.42), chair, 0.9)
			solid.box(c * Transform3D(Basis.IDENTITY, Vector3(0, 0.68, 0.2)), Vector3(0.44, 0.4, 0.04), chair, 0.9)
			for lx in [-0.19, 0.19]:
				for lz in [-0.18, 0.18]:
					solid.box(c * Transform3D(Basis.IDENTITY, Vector3(lx, 0.22, lz)), Vector3(0.03, 0.44, 0.03), FRAME)
	# A few things left on the table.
	solid.cylinder(xf * Transform3D(Basis.IDENTITY, Vector3(0.3, 0.76, 0.1)), 0.11, 0.13, 0.12, Color(0.85, 0.82, 0.75), 12)
	_plant(xf * Vector3(0.3, 0.88, 0.1), 0.35, 0.26, Color(0.85, 0.82, 0.75))
	solid.box(xf * Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.8, 0.775, -0.15)), Vector3(0.34, 0.03, 0.24), Color(0.3, 0.38, 0.34), 0.9)
	solid.cylinder(xf * Transform3D(Basis.IDENTITY, Vector3(-0.3, 0.76, -0.2)), 0.04, 0.04, 0.1, Color(0.88, 0.86, 0.8), 10)


## A framed print of soft overlapping shapes, on a wall frame at local (x, y).
func _print(xf: Transform3D, x: float, y: float, size: Vector2, palette: Array) -> void:
	var at := func(px: float, py: float, pz: float) -> Transform3D: return xf * Transform3D(Basis.IDENTITY, Vector3(px, py, pz))
	solid.box(at.call(x, y, 0.02), Vector3(size.x + 0.08, size.y + 0.08, 0.04), FRAME, 0.95, false)
	solid.box(at.call(x, y, 0.043), Vector3(size.x, size.y, 0.006), Color(0.93, 0.91, 0.86), 1.0, false)
	for k in palette.size():
		var w := size.x * _rng.randf_range(0.25, 0.5)
		var h := size.y * _rng.randf_range(0.25, 0.6)
		var ox := _rng.randf_range(-size.x / 2 + w / 2 + 0.06, size.x / 2 - w / 2 - 0.06)
		var oy := _rng.randf_range(-size.y / 2 + h / 2 + 0.06, size.y / 2 - h / 2 - 0.06)
		if k % 2 == 0:
			solid.disc(at.call(x + ox, y + oy, 0.047 + k * 0.001), minf(w, h) / 2, palette[k], 20)
		else:
			solid.box(at.call(x + ox, y + oy, 0.047 + k * 0.001), Vector3(w, h, 0.001), palette[k], 1.0, false)


func _art() -> void:
	var muted := [Color(0.42, 0.5, 0.43), Color(0.78, 0.62, 0.5), Color(0.55, 0.43, 0.34), Color(0.62, 0.5, 0.58), Color(0.85, 0.78, 0.62)]
	# Right wall, front half: well to the right of the shelf (more than 15 degrees right of it).
	var right: Transform3D = _wall_frame(3)[0]
	_print(right, 3.6, 2.2, Vector2(1.4, 1.0), muted.slice(0, 4))
	_print(right, 5.7, 2.35, Vector2(0.8, 1.2), muted.slice(1, 5))
	# Back wall, either side of the workbench.
	var back: Transform3D = _wall_frame(2)[0]
	_print(back, 2.6, 2.0, Vector2(1.2, 1.5), muted.slice(0, 3))
	_print(back, 17.4, 2.0, Vector2(1.2, 1.5), muted.slice(2, 5))


func _sign() -> void:
	var l := Label3D.new()
	l.name = "Sign"
	l.text = "PROXYPILE  WORKSHOP"
	l.font_size = 96
	l.pixel_size = 0.0065
	l.outline_size = 0
	l.modulate = Color(0.36, 0.26, 0.19)
	l.shaded = true
	l.double_sided = false
	l.position = Vector3(0, _h - 0.65, _z1 - 0.02)
	l.rotation = Vector3(0, PI, 0)
	add_child(l)
