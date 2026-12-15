@tool
class_name KitchenIsland
extends KitchenPiece
## Cooking island with a burner, a cutting board, a spoon jar, two stools and two pendant
## lamps above it. The Pot is a child node standing on the burner, so moving the island in
## the editor moves the pot too. Origin: floor under the island's centre.
## The pendant lamps only glow (no light sources); their lowest point is 2.0 m, above the
## sightlines to the pantry.

const SIZE := Vector3(1.2, 0.75, 0.7)
## Where the pot stands (local): on top of the burner.
const POT_LOCAL := Vector3(0.0, 0.765, 0.0)
const CEILING := 3.0


func build() -> void:
	var sz := SIZE
	solid.box_at(Vector3(0, (sz.y - 0.04) / 2, 0), Vector3(sz.x - 0.06, sz.y - 0.04, sz.z - 0.06), SAGE, 0.75)
	# Butcher-block top.
	solid.box_at(Vector3(0, sz.y - 0.02, 0), Vector3(sz.x, 0.04, sz.z), OAK, 0.85)
	# Drawer fronts and brass pulls on the side facing the seat.
	for k in 3:
		var dx := (k - 1) * 0.38
		solid.box_at(Vector3(dx, 0.5, sz.z / 2 - 0.02), Vector3(0.34, 0.2, 0.02), SAGE.lightened(0.1), 0.9, false)
		solid.box_at(Vector3(dx, 0.55, sz.z / 2 - 0.005), Vector3(0.1, 0.015, 0.015), BRASS, 0.9, false)
		solid.box_at(Vector3(dx, 0.2, sz.z / 2 - 0.02), Vector3(0.34, 0.3, 0.02), SAGE.lightened(0.1), 0.9, false)
	# Cast-iron burner with a glowing ring under the pot (unshaded, not a light).
	var top := sz.y
	solid.cylinder(Transform3D(Basis.IDENTITY, Vector3(POT_LOCAL.x, top, POT_LOCAL.z)), 0.22, 0.21, 0.012, DARK, 20, 0.9, true, false)
	glow.cylinder(Transform3D(Basis.IDENTITY, Vector3(POT_LOCAL.x, top + 0.012, POT_LOCAL.z)), 0.15, 0.15, 0.003,
		Color(1.0, 0.45, 0.15), 20, 1.0, true, false)
	glow.cylinder(Transform3D(Basis.IDENTITY, Vector3(POT_LOCAL.x, top + 0.0125, POT_LOCAL.z)), 0.1, 0.1, 0.003,
		Color(0.25, 0.1, 0.06), 20, 1.0, true, false)
	# Cutting board, a knife and a tomato on the left end.
	solid.box(Transform3D(Basis(Vector3.UP, 0.2), Vector3(-0.42, top + 0.01, 0.05)), Vector3(0.28, 0.02, 0.2), Color(0.8, 0.62, 0.4), 0.9)
	solid.box(Transform3D(Basis(Vector3.UP, 0.5), Vector3(-0.44, top + 0.025, 0.08)), Vector3(0.16, 0.006, 0.025), STEEL, 0.9, false)
	solid.sphere(Transform3D(Basis.IDENTITY, Vector3(-0.36, top + 0.05, 0.0)), Vector3(0.035, 0.03, 0.035), Color(0.85, 0.18, 0.1), 8, 5)
	# Wooden spoon jar on the right end.
	var jar := Vector3(0.45, top, -0.12)
	solid.cylinder(Transform3D(Basis.IDENTITY, jar), 0.05, 0.05, 0.13, CREAM, 10)
	for k in 3:
		var tilt := Basis(Vector3.FORWARD, (k - 1) * 0.18)
		solid.cylinder(Transform3D(tilt, jar + Vector3(0, 0.05, 0)), 0.008, 0.008, 0.22, OAK, 5, 0.9, true, false)
		solid.sphere(Transform3D(tilt, jar + tilt * Vector3(0, 0.29, 0)), Vector3(0.025, 0.04, 0.01), OAK, 6, 4, 0.9, false)
	# Stools along the far side, under the top so they never block a sightline.
	for s in [-0.35, 0.35]:
		var p := Vector3(s, 0, -0.55)
		solid.cylinder(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.6, 0)), 0.16, 0.16, 0.04, OAK, 14)
		solid.cylinder(Transform3D(Basis.IDENTITY, p), 0.03, 0.03, 0.6, DARK, 6)
	shadow(Vector3(0, 0, 0), 0.78, 0.5, 0.45)
	for s in [-0.35, 0.35]:
		shadow(Vector3(s, 0, -0.55), 0.2, 0.2, 0.3)
	# Warm pool of lamplight on the worktop (a glow, not a light).
	halo(Vector3(0, sz.y + 0.002, 0), 1.25, Color(1.0, 0.85, 0.55, 0.16), Vector3.UP, 0.75)
	# Pendant lamps hanging from the ceiling.
	for x in [-0.35, 0.35]:
		solid.box_at(Vector3(x, (CEILING + 2.2) / 2, 0), Vector3(0.01, CEILING - 2.2, 0.01), DARK, 1.0, false)
		solid.cylinder(Transform3D(Basis.IDENTITY, Vector3(x, 2.05, 0)), 0.17, 0.05, 0.15, Color(0.2, 0.36, 0.32), 16, 0.9, true, false)
		glow.cylinder(Transform3D(Basis.IDENTITY, Vector3(x, 2.049, 0)), 0.155, 0.155, 0.002, Color(1.0, 0.95, 0.78), 16, 1.0, true, false)
		glow.sphere(Transform3D(Basis.IDENTITY, Vector3(x, 2.07, 0)), Vector3(0.05, 0.05, 0.05), Color(1.0, 0.96, 0.82), 8, 5, 1.0, false)
		halo(Vector3(x, 2.02, 0), 0.5, Color(1.0, 0.82, 0.5, 0.45))
