class_name KitchenData
extends RefCounted
## What the kitchen pilot is made of: the 10 pantry items, where they stand, the four
## dishes and where each item is tipped into the pot.
##
## Design rules (checked by tools/kitchen_selftest.gd):
## - Nothing is highlighted in advance. The recipe names the item; the participant finds it.
## - The pantry always holds all 10 items. An easy dish uses 5 of them, a hard dish all 10.
## - Items are reused (about 1.5 uses each), so a permanent mini copy can pay off:
##   easy = 8 steps over 5 items (3 reused), hard = 15 steps over 10 items (5 reused).
## - Each permanent dish mirrors its temporary twin: every step uses the item standing in
##   the point-mirrored shelf spot (row and column flipped) and the mirrored pour spot, so
##   both techniques face the same search distances and the same pours.

## Pantry grid: GRID[row][col], row 0 = upper shelf. Item ids.
const GRID := [
	["pasta", "paprika", "garlic", "pepper", "salt"],
	["parmesan", "tomato", "basil", "olive_oil", "chicken"],
]

## `kind` picks the container model (PantryItem); colours avoid halo blue, cyan and yellow.
const ITEMS := {
	"pasta": {"name": "Pasta", "kind": "box", "verb": "Add the pasta", "food": Color(0.95, 0.82, 0.5),
		"body": Color(0.86, 0.45, 0.16), "trim": Color(0.96, 0.93, 0.85), "solid": true},
	"paprika": {"name": "Paprika", "kind": "tin", "verb": "Sprinkle in paprika", "food": Color(0.8, 0.22, 0.1),
		"body": Color(0.75, 0.13, 0.1), "trim": Color(0.95, 0.9, 0.78), "solid": true},
	"garlic": {"name": "Garlic", "kind": "crock", "verb": "Add the garlic", "food": Color(0.95, 0.92, 0.82),
		"body": Color(0.93, 0.91, 0.86), "trim": Color(0.72, 0.6, 0.72), "solid": true},
	"pepper": {"name": "Black pepper", "kind": "mill", "verb": "Grind in black pepper", "food": Color(0.15, 0.13, 0.12),
		"body": Color(0.28, 0.18, 0.12), "trim": Color(0.7, 0.7, 0.72), "solid": true},
	"salt": {"name": "Salt", "kind": "shaker", "verb": "Season with salt", "food": Color(0.97, 0.97, 0.97),
		"body": Color(0.97, 0.97, 0.97), "trim": Color(0.72, 0.73, 0.75), "solid": true},
	"parmesan": {"name": "Parmesan", "kind": "canister", "verb": "Shake in parmesan", "food": Color(0.98, 0.93, 0.75),
		"body": Color(0.18, 0.45, 0.22), "trim": Color(0.97, 0.94, 0.82), "solid": true},
	"tomato": {"name": "Tomato sauce", "kind": "jar", "verb": "Pour in tomato sauce", "food": Color(0.78, 0.16, 0.08),
		"body": Color(0.72, 0.12, 0.06), "trim": Color(0.8, 0.62, 0.3), "solid": false},
	"basil": {"name": "Basil", "kind": "spice", "verb": "Sprinkle in basil", "food": Color(0.22, 0.5, 0.2),
		"body": Color(0.2, 0.45, 0.18), "trim": Color(0.12, 0.3, 0.12), "solid": true},
	"olive_oil": {"name": "Olive oil", "kind": "bottle", "verb": "Drizzle olive oil", "food": Color(0.72, 0.68, 0.2),
		"body": Color(0.16, 0.3, 0.12), "trim": Color(0.55, 0.38, 0.22), "solid": false},
	"chicken": {"name": "Chicken", "kind": "tray", "verb": "Add the chicken", "food": Color(0.95, 0.72, 0.65),
		"body": Color(0.95, 0.95, 0.93), "trim": Color(0.94, 0.7, 0.64), "solid": true},
}

## Step patterns as letters: easy reuses A B C, hard reuses A B C D E.
const PATTERNS := {"easy": "ABCADEBC", "hard": "ABCDAEFBGHCIJDE"}

## The temporary dishes; the permanent ones are generated as their mirror images.
const T_DISHES := [
	{"name": "Tomato Garlic Pasta", "clutter": "easy", "color": Color(0.85, 0.3, 0.15),
		"letters": {"A": "olive_oil", "B": "garlic", "C": "tomato", "D": "pasta", "E": "salt"}},
	{"name": "Chicken Pasta Supreme", "clutter": "hard", "color": Color(0.9, 0.55, 0.3),
		"letters": {"A": "olive_oil", "B": "garlic", "C": "chicken", "D": "paprika", "E": "tomato", "F": "salt",
			"G": "pepper", "H": "pasta", "I": "basil", "J": "parmesan"}},
]
const P_NAMES := {"easy": "Paprika Chicken", "hard": "Tuscan Chicken Pasta"}
const P_COLORS := {"easy": Color(0.88, 0.42, 0.22), "hard": Color(0.92, 0.65, 0.4)}

## Pour spots in the pot's frame: `az` side of the pot (degrees, 0 = side facing the seat,
## +90 = right), `tilt` below level, `r` mouth distance from the centre, `h` above the rim.
const POURS := [
	{"az": -55.0, "tilt": 35.0, "r": 0.05, "h": 0.07},
	{"az": 50.0, "tilt": 28.0, "r": 0.06, "h": 0.09},
	{"az": 150.0, "tilt": 42.0, "r": 0.04, "h": 0.08},
	{"az": -140.0, "tilt": 30.0, "r": 0.06, "h": 0.07},
	{"az": 95.0, "tilt": 38.0, "r": 0.05, "h": 0.1},
	{"az": -95.0, "tilt": 25.0, "r": 0.06, "h": 0.08},
	{"az": 15.0, "tilt": 40.0, "r": 0.04, "h": 0.07},
	{"az": 125.0, "tilt": 32.0, "r": 0.05, "h": 0.09},
	{"az": -20.0, "tilt": 30.0, "r": 0.06, "h": 0.08},
	{"az": 175.0, "tilt": 36.0, "r": 0.05, "h": 0.08},
	{"az": -115.0, "tilt": 40.0, "r": 0.04, "h": 0.09},
	{"az": 70.0, "tilt": 26.0, "r": 0.06, "h": 0.07},
	{"az": -165.0, "tilt": 34.0, "r": 0.05, "h": 0.1},
	{"az": 35.0, "tilt": 44.0, "r": 0.04, "h": 0.08},
	{"az": -70.0, "tilt": 30.0, "r": 0.05, "h": 0.07},
]


## Shelf spot of an item: Vector2i(col, row).
static func spot(id: String) -> Vector2i:
	for r in GRID.size():
		var row: Array = GRID[r]
		var c := row.find(id)
		if c >= 0:
			return Vector2i(c, r)
	return Vector2i(-1, -1)


## The item in the point-mirrored shelf spot.
static func mirror_item(id: String) -> String:
	var s := spot(id)
	var row: Array = GRID[GRID.size() - 1 - s.y]
	return row[row.size() - 1 - s.x]


## The four dishes in pilot order: T easy, T hard, P easy, P hard.
## Each: {technique, clutter, name, color, steps: Array[item id], mirror: bool}.
static func dishes() -> Array:
	var out := []
	for technique in ["T", "P"]:
		for d: Dictionary in T_DISHES:
			var clutter: String = d["clutter"]
			var steps := []
			for ch in PATTERNS[clutter]:
				var id: String = d["letters"][ch]
				steps.append(id if technique == "T" else mirror_item(id))
			out.append({"technique": technique, "clutter": clutter, "steps": steps, "mirror": technique == "P",
				"name": d["name"] if technique == "T" else P_NAMES[clutter],
				"color": d["color"] if technique == "T" else P_COLORS[clutter]})
	return out


## Goal pose of an item (base-centre frame, +Y = base to mouth) in the pot's frame.
## `half_width` lifts wide containers so their low edge clears the rim when tipped.
static func pour_pose(pour: Dictionary, mouth_h: float, half_width: float, mirror: bool) -> Transform3D:
	var az := deg_to_rad(-float(pour["az"]) if mirror else float(pour["az"]))
	var out := Vector3(sin(az), 0.0, cos(az)) # from the centre toward the pouring side
	var tilt := deg_to_rad(float(pour["tilt"]))
	var lift := half_width * cos(tilt)
	var mouth := out * float(pour["r"]) + Vector3.UP * (CookPot.RIM_Y + float(pour["h"]) + lift)
	var axis := (-out * cos(tilt) - Vector3.UP * sin(tilt)).normalized()
	var side := axis.cross(Vector3.UP).normalized()
	var b := Basis(side, axis, side.cross(axis).normalized())
	return Transform3D(b, mouth - axis * mouth_h)
