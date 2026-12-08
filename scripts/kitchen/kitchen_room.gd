class_name KitchenRoom
extends Node3D
## A bright daytime kitchen. Seat at the origin facing -Z.
##
## Layout:
##   cooking island 2 m ahead with the stock pot on a burner (out of reach),
##   open pantry shelves on the back wall 3.7 m ahead holding the 10 items (2 rows x 5),
##   a chalkboard with the recipe on the left of the island, a serving counter on its right.
## Nothing stands between the seat and the pot, the items or the board; the kitchen
## self-test checks every solid piece (`blockers`) against those sightlines.
## Static geometry is merged into two meshes (solid + glowing). Lighting is ambient plus
## directional only: no point lights (they turned the Quest view dark in the potion lab).

const X0 := -3.5
const X1 := 3.5
const Z0 := -4.0
const Z1 := 2.4
const H := 3.0

const ISLAND_POS := Vector3(0.0, 0.0, -2.0)
const ISLAND_SIZE := Vector3(1.2, 0.75, 0.7)
const POT_POS := Vector3(0.0, 0.765, -2.0)
const PANTRY_Z := -3.78
const PANTRY_SIZE := Vector3(2.3, 2.05, 0.4)
## Top surface of each pantry board, row 0 (upper) first.
const SHELF_Y := [1.5, 1.05]
const ITEM_Z := -3.72
const ITEM_SPACING := 0.42
const BOARD_POS := Vector3(-1.05, 1.32, -1.8)
const BOARD_SIZE := Vector2(0.78, 1.16)
const SERVE_POS := Vector3(1.3, 0.9, -2.0)

const CREAM := Color(0.93, 0.89, 0.8)
const WALL := Color(0.9, 0.86, 0.76)
const TILE_A := Color(0.88, 0.84, 0.76)
const TILE_B := Color(0.66, 0.42, 0.3)
const SPLASH := [Color(0.62, 0.78, 0.76), Color(0.58, 0.74, 0.73), Color(0.66, 0.8, 0.78)]
const GROUT := Color(0.78, 0.76, 0.72)
const OAK := Color(0.66, 0.48, 0.3)
const DARK_OAK := Color(0.44, 0.3, 0.19)
const SAGE := Color(0.5, 0.6, 0.48)
const STEEL := Color(0.72, 0.73, 0.75)
const DARK := Color(0.18, 0.18, 0.2)
const COPPER := Color(0.78, 0.47, 0.3)
const SKY_TOP := Color(0.55, 0.75, 0.95)
const SKY_LOW := Color(0.85, 0.92, 0.98)
const LEAF := [Color(0.3, 0.55, 0.28), Color(0.38, 0.62, 0.3), Color(0.26, 0.48, 0.25)]

var solid := MeshBatch.new()
var glow := MeshBatch.new()
## World AABBs of every solid piece of furniture (not floor, walls or ceiling).
var blockers: Array[AABB] = []
var _rng := RandomNumberGenerator.new()


static func item_home(col: int, row: int) -> Vector3:
	return Vector3((col - 2) * ITEM_SPACING, SHELF_Y[row], ITEM_Z)


func _ready() -> void:
	_rng.seed = 11
	_floor()
	_walls()
	_ceiling()
	solid.blockers.clear()
	_island()
	_pantry()
	_board_stand()
	_serving_counter()
	_side_counters()
	_fridge()
	_hanging_pans()
	_plants()
	blockers = solid.blockers
	solid.commit(self, MeshBatch.material(), "KitchenSolid")
	glow.commit(self, MeshBatch.material(true), "KitchenGlow")


# --- Shell ---

func _floor() -> void:
	var s := 0.5
	var z := Z0
	var j := 0
	while z < Z1 - 0.001:
		var x := X0
		var i := 0
		while x < X1 - 0.001:
			var c := TILE_A if (i + j) % 2 == 0 else TILE_B
			c = MeshBatch.shade(c, _rng.randf_range(0.95, 1.03))
			var xb := minf(x + s, X1)
			var zb := minf(z + s, Z1)
			solid.quad(Vector3(x, 0, z), Vector3(xb, 0, z), Vector3(xb, 0, zb), Vector3(x, 0, zb), Vector3.UP, c)
			x += s
			i += 1
		z += s
		j += 1
	# Round woven rug under the seat.
	solid.disc(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.006, 0.1)), 1.1, Color(0.75, 0.6, 0.42), 32)
	solid.disc(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.008, 0.1)), 1.0, Color(0.85, 0.75, 0.58), 32)


func _wall(o: Vector3, u: Vector3, length: float, n: Vector3) -> void:
	var up := Vector3.UP
	solid.quad(o, o + u * length, o + u * length + up * H, o + up * H, n, WALL, WALL, WALL.lightened(0.05), WALL.lightened(0.05))
	# Skirting board.
	var a := o + n * 0.01
	solid.quad(a, a + u * length, a + u * length + up * 0.12, a + up * 0.12, n, DARK_OAK.lightened(0.2))


func _walls() -> void:
	_wall(Vector3(X0, 0, Z0), Vector3.RIGHT, X1 - X0, Vector3.BACK)
	_wall(Vector3(X0, 0, Z1), Vector3.FORWARD, Z1 - Z0, Vector3.RIGHT)
	_wall(Vector3(X1, 0, Z0), Vector3.BACK, Z1 - Z0, Vector3.LEFT)
	_wall(Vector3(X1, 0, Z1), Vector3.LEFT, X1 - X0, Vector3.FORWARD)
	# Sage tile backsplash behind the pantry and the side counters.
	var y0 := 0.92
	var y1 := 2.1
	var t := 0.15
	var y := y0
	var row := 0
	while y < y1 - 0.001:
		var x := X0 + (t / 2 if row % 2 == 1 else 0.0)
		while x < X1 - 0.001:
			var xb := minf(x + t, X1)
			var c: Color = SPLASH[_rng.randi() % SPLASH.size()]
			solid.quad(Vector3(x + 0.004, y + 0.004, Z0 + 0.006), Vector3(xb - 0.004, y + 0.004, Z0 + 0.006),
				Vector3(xb - 0.004, y + t * 0.5 - 0.004, Z0 + 0.006), Vector3(x + 0.004, y + t * 0.5 - 0.004, Z0 + 0.006),
				Vector3.BACK, c)
			x += t
		y += t * 0.5
		row += 1
	solid.quad(Vector3(X0, y0, Z0 + 0.004), Vector3(X1, y0, Z0 + 0.004), Vector3(X1, y1, Z0 + 0.004),
		Vector3(X0, y1, Z0 + 0.004), Vector3.BACK, GROUT)
	_window()


## Sunny window in the left wall with a view of sky and hills.
func _window() -> void:
	var x := X0 + 0.01
	var z0 := -2.9
	var z1 := -1.1
	var y0 := 1.0
	var y1 := 2.3
	var n := Vector3.RIGHT
	glow.quad(Vector3(x, y0, z0), Vector3(x, y0, z1), Vector3(x, y1, z1), Vector3(x, y1, z0), n, SKY_LOW, SKY_LOW, SKY_TOP, SKY_TOP)
	# Rolling green hills.
	var hill := Color(0.55, 0.75, 0.45)
	var steps := 12
	for i in steps:
		var za := lerpf(z0, z1, float(i) / steps)
		var zb := lerpf(z0, z1, float(i + 1) / steps)
		var ha := y0 + 0.22 + sin(float(i) / steps * 5.0) * 0.08
		var hb := y0 + 0.22 + sin(float(i + 1) / steps * 5.0) * 0.08
		glow.quad(Vector3(x + 0.002, y0, za), Vector3(x + 0.002, y0, zb), Vector3(x + 0.002, hb, zb), Vector3(x + 0.002, ha, za), n,
			hill.darkened(0.15), hill.darkened(0.15), hill, hill)
	glow.sphere(Transform3D(Basis.IDENTITY, Vector3(x + 0.004, 2.0, -1.5)), Vector3(0.001, 0.09, 0.09), Color(1.0, 0.97, 0.8), 10, 6, 1.0, false)
	# White frame and mullions.
	var f := Color(0.97, 0.97, 0.95)
	solid.box_at(Vector3(x + 0.03, y0 - 0.03, (z0 + z1) / 2), Vector3(0.14, 0.06, z1 - z0 + 0.12), f, 0.9, false)
	solid.box_at(Vector3(x + 0.02, y1 + 0.03, (z0 + z1) / 2), Vector3(0.06, 0.06, z1 - z0 + 0.12), f, 0.9, false)
	for z in [z0 - 0.03, (z0 + z1) / 2, z1 + 0.03]:
		solid.box_at(Vector3(x + 0.02, (y0 + y1) / 2, z), Vector3(0.05, y1 - y0, 0.05), f, 0.9, false)
	solid.box_at(Vector3(x + 0.02, (y0 + y1) / 2 + 0.1, (z0 + z1) / 2), Vector3(0.04, 0.03, z1 - z0), f, 0.9, false)
	# Herb pots on the sill.
	for k in 3:
		var p := Vector3(x + 0.07, y0, z0 + 0.35 + k * 0.55)
		solid.cylinder(Transform3D(Basis.IDENTITY, p), 0.045, 0.055, 0.09, Color(0.75, 0.42, 0.28), 10, 0.8, true, false)
		solid.sphere(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.13, 0)), Vector3(0.07, 0.07, 0.07), LEAF[k], 8, 5, 0.75, false)


func _ceiling() -> void:
	solid.quad(Vector3(X0, H, Z0), Vector3(X1, H, Z0), Vector3(X1, H, Z1), Vector3(X0, H, Z1), Vector3.DOWN, Color(0.96, 0.95, 0.92))
	for x in [-1.75, 0.0, 1.75]:
		solid.box_at(Vector3(x, H - 0.06, (Z0 + Z1) / 2), Vector3(0.14, 0.12, Z1 - Z0), OAK, 0.9, false)
	# Flat ceiling panels that glow like skylights (unshaded, not lights).
	for z in [-2.6, -0.4]:
		glow.quad(Vector3(-0.6, H - 0.005, z - 0.5), Vector3(0.6, H - 0.005, z - 0.5), Vector3(0.6, H - 0.005, z + 0.5),
			Vector3(-0.6, H - 0.005, z + 0.5), Vector3.DOWN, Color(1.0, 0.99, 0.95))


# --- Island with the burner ---

func _island() -> void:
	var c := ISLAND_POS
	var sz := ISLAND_SIZE
	solid.box_at(c + Vector3(0, (sz.y - 0.04) / 2, 0), Vector3(sz.x - 0.06, sz.y - 0.04, sz.z - 0.06), SAGE, 0.75)
	# Butcher-block top.
	solid.box_at(c + Vector3(0, sz.y - 0.02, 0), Vector3(sz.x, 0.04, sz.z), OAK, 0.85)
	# Drawer fronts and brass pulls on the side facing the seat.
	for k in 3:
		var dx := (k - 1) * 0.38
		solid.box_at(c + Vector3(dx, 0.5, sz.z / 2 - 0.02), Vector3(0.34, 0.2, 0.02), SAGE.lightened(0.1), 0.9, false)
		solid.box_at(c + Vector3(dx, 0.55, sz.z / 2 - 0.005), Vector3(0.1, 0.015, 0.015), Color(0.8, 0.65, 0.35), 0.9, false)
		solid.box_at(c + Vector3(dx, 0.2, sz.z / 2 - 0.02), Vector3(0.34, 0.3, 0.02), SAGE.lightened(0.1), 0.9, false)
	# Cast-iron burner with a glowing ring under the pot (unshaded, not a light).
	var top := c.y + sz.y
	solid.cylinder(Transform3D(Basis.IDENTITY, Vector3(POT_POS.x, top, POT_POS.z)), 0.22, 0.21, 0.012, DARK, 20, 0.9, true, false)
	glow.cylinder(Transform3D(Basis.IDENTITY, Vector3(POT_POS.x, top + 0.012, POT_POS.z)), 0.15, 0.15, 0.003,
		Color(1.0, 0.45, 0.15), 20, 1.0, true, false)
	glow.cylinder(Transform3D(Basis.IDENTITY, Vector3(POT_POS.x, top + 0.0125, POT_POS.z)), 0.1, 0.1, 0.003,
		Color(0.25, 0.1, 0.06), 20, 1.0, true, false)
	# Cutting board, a knife and a tomato on the left end.
	solid.box(Transform3D(Basis(Vector3.UP, 0.2), Vector3(-0.42, top + 0.01, -1.95)), Vector3(0.28, 0.02, 0.2), Color(0.8, 0.62, 0.4), 0.9)
	solid.box(Transform3D(Basis(Vector3.UP, 0.5), Vector3(-0.44, top + 0.025, -1.92)), Vector3(0.16, 0.006, 0.025), STEEL, 0.9, false)
	solid.sphere(Transform3D(Basis.IDENTITY, Vector3(-0.36, top + 0.05, -2.0)), Vector3(0.035, 0.03, 0.035), Color(0.85, 0.18, 0.1), 8, 5)
	# Wooden spoon jar on the right end.
	var jar := Vector3(0.45, top, -2.12)
	solid.cylinder(Transform3D(Basis.IDENTITY, jar), 0.05, 0.05, 0.13, CREAM, 10)
	for k in 3:
		var tilt := Basis(Vector3.FORWARD, (k - 1) * 0.18)
		solid.cylinder(Transform3D(tilt, jar + Vector3(0, 0.05, 0)), 0.008, 0.008, 0.22, OAK, 5, 0.9, true, false)
		solid.sphere(Transform3D(tilt, jar + tilt * Vector3(0, 0.29, 0)), Vector3(0.025, 0.04, 0.01), OAK, 6, 4, 0.9, false)
	# Stools along the far side, under the top so they never block a sightline.
	for s in [-0.35, 0.35]:
		var p := Vector3(s, 0, -2.55)
		solid.cylinder(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.6, 0)), 0.16, 0.16, 0.04, OAK, 14)
		solid.cylinder(Transform3D(Basis.IDENTITY, p), 0.03, 0.03, 0.6, DARK, 6)


# --- Pantry shelves: 2 rows x 5 spots ---

func _pantry() -> void:
	var sz := PANTRY_SIZE
	var c := Vector3(0, 0.0, PANTRY_Z)
	var front := c.z + sz.z / 2
	# Base cupboard.
	solid.box_at(c + Vector3(0, 0.42, 0), Vector3(sz.x, 0.84, sz.z), CREAM, 0.7)
	solid.box_at(c + Vector3(0, 0.86, 0.01), Vector3(sz.x + 0.04, 0.04, sz.z + 0.04), OAK, 0.85)
	for k in 4:
		var dx := (k - 1.5) * 0.56
		solid.box_at(Vector3(dx, 0.42, front + 0.01), Vector3(0.52, 0.72, 0.02), CREAM.lightened(0.05), 0.9, false)
		solid.box_at(Vector3(dx + (0.2 if k % 2 == 0 else -0.2), 0.6, front + 0.025), Vector3(0.015, 0.1, 0.015),
			Color(0.8, 0.65, 0.35), 0.9, false)
	# Side posts and the two open boards (oak), plus a crown board on top.
	for s in [-1.0, 1.0]:
		solid.box_at(Vector3(s * (sz.x / 2 - 0.025), (0.88 + sz.y) / 2, c.z), Vector3(0.05, sz.y - 0.88, sz.z - 0.04), OAK, 0.8)
	for y: float in SHELF_Y:
		solid.box_at(Vector3(0, y - 0.0175, c.z), Vector3(sz.x - 0.1, 0.035, sz.z - 0.04), OAK, 0.85)
		# Little brass label rails along each board's front edge.
		for k in 5:
			solid.box_at(Vector3((k - 2) * ITEM_SPACING, y - 0.025, front - 0.015), Vector3(0.2, 0.03, 0.006),
				Color(0.95, 0.93, 0.86), 0.95, false)
	solid.box_at(Vector3(0, sz.y + 0.02, c.z), Vector3(sz.x + 0.06, 0.04, sz.z), OAK, 0.85)
	# A sign above the shelves.
	solid.box_at(Vector3(0, sz.y + 0.2, Z0 + 0.03), Vector3(0.7, 0.2, 0.03), DARK_OAK, 0.9, false)
	# Decor on the crown, above the participant's line of sight to the top row.
	for k in 4:
		var p := Vector3(-0.85 + k * 0.55, sz.y + 0.04, c.z)
		match k % 2:
			0:
				solid.cylinder(Transform3D(Basis.IDENTITY, p), 0.08, 0.09, 0.18, Color(0.82, 0.8, 0.75), 12)
				solid.cylinder(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.18, 0)), 0.095, 0.0, 0.03, OAK, 12, 0.9)
			1:
				solid.cylinder(Transform3D(Basis.IDENTITY, p), 0.12, 0.13, 0.06, Color(0.8, 0.55, 0.35), 14)
				for f in 3:
					solid.sphere(Transform3D(Basis.IDENTITY, p + Vector3((f - 1) * 0.05, 0.08, 0)), Vector3(0.035, 0.035, 0.035),
						[Color(0.9, 0.7, 0.15), Color(0.85, 0.2, 0.1), Color(0.5, 0.7, 0.2)][f], 8, 5)


# --- Chalkboard stand and serving counter ---

func _board_stand() -> void:
	var p := BOARD_POS
	var yaw := atan2(-p.x, -p.z) # +Z faces the seat
	var b := Basis(Vector3.UP, yaw)
	var w := BOARD_SIZE.x
	var h := BOARD_SIZE.y
	# Easel legs.
	for s in [-1.0, 1.0]:
		var foot := Vector3(p.x, 0, p.z) + b * Vector3(s * (w / 2 + 0.02), 0, 0.12)
		var top := p + b * Vector3(s * (w / 2 - 0.02), h / 2 + 0.05, -0.03)
		var d := top - foot
		solid.cylinder(Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), foot), 0.02, 0.016, d.length(), OAK, 6, 0.8, true, false)
	var back := Vector3(p.x, 0, p.z) + b * Vector3(0, 0, -0.35)
	var d2 := p + b * Vector3(0, h / 2 - 0.1, -0.04) - back
	solid.cylinder(Transform3D(Basis(Quaternion(Vector3.UP, d2.normalized())), back), 0.016, 0.013, d2.length(), OAK, 6, 0.8, true, false)
	# Frame around the slate (the slate itself is drawn by KitchenLab, behind the chalk text).
	var t := 0.035
	for s in [-1.0, 1.0]:
		solid.box(Transform3D(b, p + b * Vector3(s * (w / 2 + t / 2), 0, -0.005)), Vector3(t, h + 2 * t, 0.03), OAK, 0.9, false)
		solid.box(Transform3D(b, p + b * Vector3(0, s * (h / 2 + t / 2), -0.005)), Vector3(w, t, 0.03), OAK, 0.9, false)
	# Chalk ledge.
	solid.box(Transform3D(b, p + b * Vector3(0, -h / 2 - t, 0.03)), Vector3(w, 0.015, 0.05), OAK, 0.9, false)
	solid.box(Transform3D(b, p + b * Vector3(0.2, -h / 2 - t + 0.015, 0.03)), Vector3(0.06, 0.012, 0.012), Color.WHITE, 1.0, false)


func _serving_counter() -> void:
	var p := SERVE_POS
	solid.box_at(Vector3(p.x, (p.y - 0.04) / 2, p.z), Vector3(0.66, p.y - 0.04, 0.5), SAGE, 0.75)
	solid.box_at(Vector3(p.x, p.y - 0.02, p.z), Vector3(0.72, 0.04, 0.56), OAK, 0.85)
	solid.box_at(Vector3(p.x, 0.45, p.z + 0.255), Vector3(0.58, 0.6, 0.02), SAGE.lightened(0.1), 0.9, false)
	# Four place mats for the four dishes.
	for k in 4:
		var q := serve_slot(k)
		solid.box_at(q + Vector3(0, 0.002, 0), Vector3(0.26, 0.004, 0.2), [Color(0.85, 0.35, 0.3), Color(0.35, 0.55, 0.75)][k % 2], 1.0, false)


static func serve_slot(k: int) -> Vector3:
	return SERVE_POS + Vector3((k % 2 - 0.5) * 0.32, 0.0, (k / 2 - 0.5) * 0.24)


# --- Kitchen around the edges ---

func _side_counters() -> void:
	for span in [Vector2(X0 + 0.02, -1.3), Vector2(1.3, 2.52)]:
		var cx: float = (span.x + span.y) / 2
		var w: float = span.y - span.x
		solid.box_at(Vector3(cx, 0.43, Z0 + 0.3), Vector3(w, 0.86, 0.6), SAGE, 0.75)
		solid.box_at(Vector3(cx, 0.88, Z0 + 0.3), Vector3(w + 0.02, 0.04, 0.62), Color(0.9, 0.88, 0.84), 0.9)
		# Upper cabinets.
		solid.box_at(Vector3(cx, 2.35, Z0 + 0.18), Vector3(w, 0.7, 0.36), CREAM, 0.85)
	# Sink on the left counter with a steel tap.
	solid.box_at(Vector3(-2.3, 0.905, Z0 + 0.3), Vector3(0.5, 0.01, 0.4), STEEL.darkened(0.2), 1.0, false)
	solid.cylinder(Transform3D(Basis.IDENTITY, Vector3(-2.3, 0.9, Z0 + 0.06)), 0.015, 0.015, 0.3, STEEL, 8)
	solid.box_at(Vector3(-2.3, 1.2, Z0 + 0.14), Vector3(0.03, 0.03, 0.18), STEEL, 0.9, false)
	# Toaster and a fruit bowl on the right counter.
	solid.box_at(Vector3(1.75, 0.98, Z0 + 0.3), Vector3(0.26, 0.16, 0.16), Color(0.85, 0.3, 0.25), 0.8)
	solid.cylinder(Transform3D(Basis.IDENTITY, Vector3(2.05, 0.9, Z0 + 0.32)), 0.08, 0.13, 0.07, Color(0.9, 0.9, 0.88), 14)
	for f in 4:
		solid.sphere(Transform3D(Basis.IDENTITY, Vector3(2.0 + (f % 2) * 0.08, 0.99 + (f / 2) * 0.04, Z0 + 0.3 + (f % 3) * 0.03)),
			Vector3(0.04, 0.04, 0.04), [Color(0.95, 0.6, 0.1), Color(0.85, 0.15, 0.1), Color(0.95, 0.85, 0.2), Color(0.5, 0.7, 0.2)][f], 8, 5)


func _fridge() -> void:
	var p := Vector3(2.95, 0.0, Z0 + 0.4)
	solid.box_at(p + Vector3(0, 1.0, 0), Vector3(0.8, 2.0, 0.75), Color(0.85, 0.87, 0.88), 0.75)
	solid.box_at(p + Vector3(0, 1.35, 0.38), Vector3(0.78, 0.01, 0.01), DARK, 1.0, false)
	for y in [1.0, 1.65]:
		solid.box_at(p + Vector3(-0.32, y, 0.4), Vector3(0.03, 0.3, 0.03), STEEL, 0.9, false)
	# Fridge magnets.
	for k in 3:
		solid.box_at(p + Vector3(0.1 + k * 0.1, 1.6 + (k % 2) * 0.1, 0.38), Vector3(0.05, 0.05, 0.01),
			[Color(0.9, 0.3, 0.3), Color(0.3, 0.6, 0.9), Color(0.95, 0.8, 0.2)][k], 1.0, false)


## Copper pans on a rail, high above every sightline (bottom edge above 1.9 m).
func _hanging_pans() -> void:
	var z := -1.35
	solid.box_at(Vector3(0, 2.25, z), Vector3(1.4, 0.03, 0.03), DARK, 0.9, false)
	for s in [-1.0, 1.0]:
		solid.box_at(Vector3(s * 0.68, 2.62, z), Vector3(0.015, 0.75, 0.015), DARK, 0.9, false)
	for k in 4:
		var x := -0.5 + k * 0.33
		var r := 0.09 + (k % 2) * 0.03
		solid.box_at(Vector3(x, 2.2, z), Vector3(0.01, 0.08, 0.01), DARK, 1.0, false)
		# Pan hangs face-on toward the seat.
		var b := Basis(Vector3.RIGHT, PI / 2)
		var c := Vector3(x, 2.16 - r, z)
		solid.cylinder(Transform3D(b, c + Vector3(0, 0, -0.02)), r, r * 0.9, 0.04, COPPER, 14, 0.8, true, false)
		solid.box_at(c + Vector3(0, r + 0.02, -0.01), Vector3(0.02, 0.06, 0.01), COPPER.darkened(0.3), 0.9, false)


func _plants() -> void:
	for p in [Vector3(-3.0, 0, 1.6), Vector3(3.0, 0, 1.4), Vector3(-2.9, 0, -0.5)]:
		solid.cylinder(Transform3D(Basis.IDENTITY, p), 0.16, 0.2, 0.35, Color(0.85, 0.82, 0.78), 12)
		for k in 5:
			var a := TAU * k / 5.0
			solid.sphere(Transform3D(Basis.IDENTITY, p + Vector3(cos(a) * 0.12, 0.6 + (k % 2) * 0.15, sin(a) * 0.12)),
				Vector3(0.16, 0.22, 0.16), LEAF[k % 3], 8, 5)
