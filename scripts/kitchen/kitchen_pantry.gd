@tool
class_name KitchenPantry
extends KitchenPiece
## Open pantry shelves: a base cupboard, two oak boards and a plain warm-white back panel so
## every item's colour and shape stands out. The 10 PantryItem nodes are children of this
## node (drag them in the editor to rearrange the pantry; where they stand is where they
## live in the game). Origin: floor under the shelves' centre, +Z faces the seat.

const SIZE := Vector3(2.3, 2.05, 0.4)
## Top surface of each board, row 0 (upper) first.
const SHELF_Y := [1.5, 1.05]
## Default item spot (used when laying out a fresh pantry): column spacing and depth.
const ITEM_SPACING := 0.42
const ITEM_Z := 0.06


static func default_spot(col: int, row: int) -> Vector3:
	return Vector3((col - 2) * ITEM_SPACING, SHELF_Y[row], ITEM_Z)


## Items standing on these shelves.
func items() -> Array[PantryItem]:
	var out: Array[PantryItem] = []
	for c in get_children():
		if c is PantryItem:
			out.append(c)
	return out


func build() -> void:
	shadow(Vector3(0, 0, 0.05), SIZE.x * 0.6, 0.36, 0.4)
	var sz := SIZE
	var front := sz.z / 2
	# Base cupboard.
	solid.box_at(Vector3(0, 0.42, 0), Vector3(sz.x, 0.84, sz.z), CREAM, 0.7)
	solid.box_at(Vector3(0, 0.86, 0.01), Vector3(sz.x + 0.04, 0.04, sz.z + 0.04), OAK, 0.85)
	for k in 4:
		var dx := (k - 1.5) * 0.56
		solid.box_at(Vector3(dx, 0.42, front + 0.01), Vector3(0.52, 0.72, 0.02), CREAM.lightened(0.05), 0.9, false)
		solid.box_at(Vector3(dx + (0.2 if k % 2 == 0 else -0.2), 0.6, front + 0.025), Vector3(0.015, 0.1, 0.015), BRASS, 0.9, false)
	# Side posts, the two open boards and a crown board.
	for s in [-1.0, 1.0]:
		solid.box_at(Vector3(s * (sz.x / 2 - 0.025), (0.88 + sz.y) / 2, 0), Vector3(0.05, sz.y - 0.88, sz.z - 0.04), OAK, 0.8)
	for y: float in SHELF_Y:
		solid.box_at(Vector3(0, y - 0.0175, 0), Vector3(sz.x - 0.1, 0.035, sz.z - 0.04), OAK, 0.85)
	solid.box_at(Vector3(0, sz.y + 0.02, 0), Vector3(sz.x + 0.06, 0.04, sz.z), OAK, 0.85)
	solid.box_at(Vector3(0, (0.88 + sz.y) / 2, -sz.z / 2 + 0.01), Vector3(sz.x - 0.08, sz.y - 0.88, 0.02),
		Color(0.97, 0.95, 0.9), 0.92, false)
	# Sign above the shelves.
	solid.box_at(Vector3(0, sz.y + 0.2, -sz.z / 2 + 0.03), Vector3(0.7, 0.18, 0.03), DARK_OAK, 0.9, false)
	var sign := Label3D.new()
	sign.name = "Sign"
	sign.text = "PANTRY"
	sign.font_size = 90
	sign.pixel_size = 0.001
	sign.modulate = Color(0.98, 0.94, 0.82)
	sign.shaded = false
	sign.double_sided = false
	sign.position = Vector3(0, sz.y + 0.2, -sz.z / 2 + 0.05)
	add_built(sign)
	# Decor on the crown, above the line of sight to the top row.
	for k in 4:
		var p := Vector3(-0.85 + k * 0.55, sz.y + 0.04, 0)
		if k % 2 == 0:
			solid.cylinder(Transform3D(Basis.IDENTITY, p), 0.08, 0.09, 0.18, Color(0.82, 0.8, 0.75), 12)
			solid.cylinder(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.18, 0)), 0.095, 0.0, 0.03, OAK, 12, 0.9)
		else:
			solid.cylinder(Transform3D(Basis.IDENTITY, p), 0.12, 0.13, 0.06, Color(0.8, 0.55, 0.35), 14)
			for f in 3:
				solid.sphere(Transform3D(Basis.IDENTITY, p + Vector3((f - 1) * 0.05, 0.08, 0)), Vector3(0.035, 0.035, 0.035),
					[Color(0.9, 0.7, 0.15), Color(0.85, 0.2, 0.1), Color(0.5, 0.7, 0.2)][f], 8, 5)
