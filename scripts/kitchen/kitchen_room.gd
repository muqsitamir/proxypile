@tool
class_name KitchenRoom
extends KitchenPiece
## The kitchen shell and everything along its edges: floor, walls, window, ceiling, side
## counters, fridge, pan rail, curtains, clock and plants. Seat at the origin facing -Z.
##
## The things that matter for the study are separate nodes in scenes/kitchen.tscn, so they
## can be moved in the editor: Island (with the Pot), Pantry (with the 10 items),
## RecipeBoard and ServingCounter. The self-test checks that none of them, or anything here,
## blocks the participant's sightlines.
## Lighting is ambient plus directional only: no point lights (they turned the Quest view
## dark in the potion lab).

const X0 := -3.5
const X1 := 3.5
const Z0 := -5.3
const Z1 := 2.4
const H := 3.0

const WALL := Color(0.9, 0.86, 0.76)
const TILE_A := Color(0.88, 0.84, 0.76)
const TILE_B := Color(0.74, 0.5, 0.38)
const SPLASH := [Color(0.62, 0.78, 0.76), Color(0.58, 0.74, 0.73), Color(0.66, 0.8, 0.78)]
const GROUT := Color(0.78, 0.76, 0.72)
const COPPER := Color(0.78, 0.47, 0.3)
const SKY_TOP := Color(0.55, 0.75, 0.95)
const SKY_LOW := Color(0.85, 0.92, 0.98)

var _rng := RandomNumberGenerator.new()


func build() -> void:
	_rng.seed = 11
	_floor()
	_walls()
	_ceiling()
	# Only furniture counts as a sightline blocker, not the shell.
	solid.blockers.clear()
	_side_counters()
	_fridge()
	_pan_rail()
	_curtains()
	_clock()
	_plants()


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
	# Soft shading where the wall meets the floor and the ceiling.
	edge_shade(o + n * 0.012 + up * 0.003, o + u * length + n * 0.012 + up * 0.003, n, 0.5, 0.4)
	edge_shade(o + up * (H - 0.003) + n * 0.003, o + u * length + up * (H - 0.003) + n * 0.003, Vector3.DOWN, 0.45, 0.22)
	edge_shade(o + up * (H - 0.003) + n * 0.003, o + u * length + up * (H - 0.003) + n * 0.003, n, 0.5, 0.16)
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


func _side_counters() -> void:
	for span in [Vector2(X0 + 0.02, -1.3), Vector2(1.3, 2.52)]:
		var cx: float = (span.x + span.y) / 2
		var w: float = span.y - span.x
		shadow(Vector3(cx, 0, Z0 + 0.35), w * 0.55, 0.42, 0.4)
		solid.box_at(Vector3(cx, 0.43, Z0 + 0.3), Vector3(w, 0.86, 0.6), SAGE, 0.75)
		solid.box_at(Vector3(cx, 0.88, Z0 + 0.3), Vector3(w + 0.02, 0.04, 0.62), Color(0.9, 0.88, 0.84), 0.9)
		# Upper cabinets with panelled doors and brass knobs.
		solid.box_at(Vector3(cx, 2.35, Z0 + 0.18), Vector3(w, 0.7, 0.36), CREAM, 0.85)
		var doors := maxi(1, int(round(w / 0.5)))
		var dw := w / doors
		for k in doors:
			var dx: float = span.x + dw * (k + 0.5)
			solid.box_at(Vector3(dx, 2.35, Z0 + 0.365), Vector3(dw - 0.04, 0.62, 0.012), CREAM.lightened(0.06), 0.95, false)
			solid.box_at(Vector3(dx, 2.35, Z0 + 0.373), Vector3(dw - 0.14, 0.5, 0.006), CREAM.darkened(0.04), 0.95, false)
			solid.sphere(Transform3D(Basis.IDENTITY, Vector3(dx + (dw / 2 - 0.06) * (1 if k % 2 == 0 else -1), 2.1, Z0 + 0.385)),
				Vector3(0.014, 0.014, 0.014), Color(0.8, 0.65, 0.35), 6, 4, 0.9, false)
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
	shadow(p + Vector3(0, 0, 0.05), 0.55, 0.5, 0.45)
	solid.box_at(p + Vector3(0, 1.0, 0), Vector3(0.8, 2.0, 0.75), Color(0.85, 0.87, 0.88), 0.75)
	solid.box_at(p + Vector3(0, 1.35, 0.38), Vector3(0.78, 0.01, 0.01), DARK, 1.0, false)
	for y in [1.0, 1.65]:
		solid.box_at(p + Vector3(-0.32, y, 0.4), Vector3(0.03, 0.3, 0.03), STEEL, 0.9, false)
	# Fridge magnets.
	for k in 3:
		solid.box_at(p + Vector3(0.1 + k * 0.1, 1.6 + (k % 2) * 0.1, 0.38), Vector3(0.05, 0.05, 0.01),
			[Color(0.9, 0.3, 0.3), Color(0.3, 0.6, 0.9), Color(0.95, 0.8, 0.2)][k], 1.0, false)


## Copper pans hanging on a rail along the right wall.
func _pan_rail() -> void:
	var x := X1 - 0.04
	solid.box_at(Vector3(x, 1.95, -1.6), Vector3(0.03, 0.03, 1.6), DARK, 0.9, false)
	for k in 4:
		var z := -2.2 + k * 0.4
		var r := 0.1 + (k % 2) * 0.03
		var c := Vector3(x - 0.03, 1.9 - r, z)
		solid.box_at(Vector3(x - 0.02, 1.92, z), Vector3(0.01, 0.06, 0.01), DARK, 1.0, false)
		var b := Basis(Vector3.FORWARD, PI / 2) # disc faces into the room (-X)
		solid.cylinder(Transform3D(b, c + Vector3(0.02, 0, 0)), r, r * 0.88, 0.05, COPPER, 16, 0.8, true, false)
		solid.box_at(c + Vector3(0, r + 0.04, 0), Vector3(0.012, 0.09, 0.02), COPPER.darkened(0.35), 0.9, false)
	# Utensils between the pans.
	for k in 3:
		var z := -2.0 + k * 0.4
		solid.box_at(Vector3(x - 0.02, 1.75, z), Vector3(0.01, 0.3, 0.025), [OAK, STEEL, OAK][k], 0.9, false)
		solid.sphere(Transform3D(Basis.IDENTITY, Vector3(x - 0.02, 1.58, z)), Vector3(0.01, 0.04, 0.03), [OAK, STEEL, OAK][k], 6, 4, 0.9, false)


## Red gingham curtains either side of the window.
func _curtains() -> void:
	var x := X0 + 0.06
	for z0 in [-3.15, -1.1]:
		for k in 5:
			var z: float = z0 + k * 0.05
			var c := Color(0.85, 0.3, 0.28) if k % 2 == 0 else Color(0.97, 0.92, 0.88)
			solid.box_at(Vector3(x + (k % 2) * 0.015, 1.6, z), Vector3(0.02, 1.4, 0.05), c, 0.85, false)
	solid.cylinder(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, 2.35, -3.25)), 0.012, 0.012, 2.4, DARK_OAK, 6, 0.9, true, false)


## Round wall clock above the window.
func _clock() -> void:
	var b := Basis(Vector3.UP, PI / 2) # faces +X
	var c := Vector3(X0 + 0.02, 2.62, -2.0)
	solid.cylinder(Transform3D(b * Basis(Vector3.RIGHT, PI / 2), c), 0.16, 0.16, 0.03, DARK_OAK, 20, 0.9, true, false)
	solid.disc(Transform3D(b, c + Vector3(0.031, 0, 0)), 0.14, Color(0.98, 0.97, 0.93), 20)
	for k in 12:
		var a := TAU * k / 12.0
		solid.box(Transform3D(b * Basis(Vector3.BACK, a), c + Vector3(0.034, cos(a) * 0.12, sin(a) * 0.12)),
			Vector3(0.006, 0.018, 0.004), DARK, 1.0, false)
	# The hands are in KitchenDecor and show the real time.


func _plants() -> void:
	for p in [Vector3(-3.0, 0, 1.6), Vector3(3.0, 0, 1.4), Vector3(-2.9, 0, -0.5)]:
		shadow(p, 0.32, 0.32, 0.4)
		solid.cylinder(Transform3D(Basis.IDENTITY, p), 0.16, 0.2, 0.35, Color(0.85, 0.82, 0.78), 12)
		for k in 5:
			var a := TAU * k / 5.0
			solid.sphere(Transform3D(Basis.IDENTITY, p + Vector3(cos(a) * 0.12, 0.6 + (k % 2) * 0.15, sin(a) * 0.12)),
				Vector3(0.16, 0.22, 0.16), LEAF[k % 3], 8, 5)
