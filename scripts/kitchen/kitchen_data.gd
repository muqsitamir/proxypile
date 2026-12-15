@tool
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
## - Each clutter level has two recipes, one the mirror image of the other (every step uses
##   the item in the point-mirrored shelf spot), so both face the same search distances.
## - Pours are always on the main hand's side of the pot (see POURS).
## - A trial (trial_plan) runs the four conditions (temporary/permanent x easy/hard) in a
##   random order, gives each technique one recipe of each pair at random, and shuffles each
##   recipe's steps (never the same item twice in a row). The seed is logged.
## - The tutorial (tutorial_plan) is short and fixed: 2 temporary steps, then 3 permanent
##   steps over 2 items so the second use of an item can come from its floating copy.

## Pantry grid: GRID[row][col], row 0 = upper shelf. Item ids. Neighbours (across and
## above/below) never share a colour, and the point-mirrored spots pair a temporary-easy
## item with a permanent-easy one.
const GRID := [
	["pasta", "lemon", "onion", "basil", "salt"],
	["cheese", "olive_oil", "pepper", "tomato", "chicken"],
]

## Every item has its own colour family AND its own silhouette, so even a small mini copy
## says what it is: blue box with spaghetti, yellow lemon, purple onion, green plant, white
## shaker, orange wedge, tall dark-green bottle, black mill, red jar, pink drumstick.
## `kind` picks the model (PantryItem); colours avoid the halo yellow, blue and cyan.
const ITEMS := {
	"pasta": {"name": "Spaghetti", "kind": "pasta", "verb": "Add the spaghetti", "food": Color(0.98, 0.84, 0.42),
		"body": Color(0.1, 0.28, 0.68), "trim": Color(0.98, 0.84, 0.42), "solid": true},
	"lemon": {"name": "Lemon", "kind": "lemon", "verb": "Squeeze in lemon", "food": Color(1.0, 0.95, 0.55),
		"body": Color(0.95, 0.9, 0.3), "trim": Color(0.3, 0.6, 0.2), "solid": false},
	"onion": {"name": "Red onion", "kind": "onion", "verb": "Add the onion", "food": Color(0.8, 0.55, 0.78),
		"body": Color(0.5, 0.14, 0.42), "trim": Color(0.9, 0.82, 0.7), "solid": true},
	"basil": {"name": "Basil", "kind": "basil", "verb": "Tear in fresh basil", "food": Color(0.2, 0.62, 0.2),
		"body": Color(0.22, 0.62, 0.18), "trim": Color(0.78, 0.42, 0.26), "solid": true},
	"salt": {"name": "Salt", "kind": "shaker", "verb": "Season with salt", "food": Color(0.98, 0.98, 0.98),
		"body": Color(0.98, 0.98, 0.98), "trim": Color(0.68, 0.7, 0.74), "solid": true},
	"cheese": {"name": "Cheese", "kind": "wedge", "verb": "Grate in cheese", "food": Color(1.0, 0.72, 0.25),
		"body": Color(0.98, 0.6, 0.12), "trim": Color(0.85, 0.45, 0.08), "solid": true},
	"olive_oil": {"name": "Olive oil", "kind": "bottle", "verb": "Drizzle olive oil", "food": Color(0.82, 0.75, 0.2),
		"body": Color(0.12, 0.32, 0.12), "trim": Color(0.92, 0.78, 0.3), "solid": false},
	"pepper": {"name": "Black pepper", "kind": "mill", "verb": "Grind in black pepper", "food": Color(0.12, 0.11, 0.1),
		"body": Color(0.1, 0.1, 0.11), "trim": Color(0.75, 0.76, 0.8), "solid": true},
	"tomato": {"name": "Tomato sauce", "kind": "jar", "verb": "Pour in tomato sauce", "food": Color(0.82, 0.15, 0.08),
		"body": Color(0.85, 0.1, 0.06), "trim": Color(0.25, 0.6, 0.2), "solid": false},
	"chicken": {"name": "Chicken", "kind": "drumstick", "verb": "Add the chicken", "food": Color(0.98, 0.7, 0.66),
		"body": Color(0.98, 0.62, 0.62), "trim": Color(0.97, 0.95, 0.9), "solid": true},
}

## Step patterns as letters: easy reuses A B C, hard reuses A B C D E.
const PATTERNS := {"easy": "ABCADEBC", "hard": "ABCDAEFBGHCIJDE"}

## The temporary dishes; the permanent ones are generated as their mirror images.
const T_DISHES := [
	{"name": "Tomato Pasta", "clutter": "easy", "color": Color(0.85, 0.3, 0.15),
		"letters": {"A": "olive_oil", "B": "onion", "C": "tomato", "D": "pasta", "E": "salt"}},
	{"name": "Chicken Pasta Supreme", "clutter": "hard", "color": Color(0.9, 0.55, 0.3),
		"letters": {"A": "olive_oil", "B": "onion", "C": "chicken", "D": "pepper", "E": "tomato", "F": "salt",
			"G": "basil", "H": "pasta", "I": "lemon", "J": "cheese"}},
]
## Names and colours of the mirrored twins of T_DISHES (same order).
const MIRROR_NAMES := ["Lemon Herb Chicken", "Creamy Lemon Pasta"]
const MIRROR_COLORS := [Color(0.95, 0.8, 0.45), Color(0.97, 0.88, 0.6)]

## Tutorial: technique and steps (item ids).
const TUTORIAL := [
	{"technique": "T", "name": "Practice: Temporary", "steps": ["salt", "pasta"], "color": Color(0.9, 0.75, 0.5)},
	{"technique": "P", "name": "Practice: Permanent", "steps": ["basil", "cheese", "basil"], "color": Color(0.6, 0.75, 0.4)},
]

## Pour spots in the pot's frame, all on the main hand's side (right-handed: the right side of
## the pot, mirrored for left-handed), so the mini item never has to reach round the mini pot.
## `az` side of the pot (degrees, 0 = side facing the seat, +90 = right), `tilt` below level,
## `r` mouth distance from the centre, `h` above the rim. Small variations keep each pour a
## real placement without ever making it awkward.
const POURS := [
	{"az": 90.0, "tilt": 34.0, "r": 0.05, "h": 0.08},
	{"az": 72.0, "tilt": 28.0, "r": 0.06, "h": 0.09},
	{"az": 105.0, "tilt": 40.0, "r": 0.04, "h": 0.08},
	{"az": 80.0, "tilt": 38.0, "r": 0.05, "h": 0.07},
	{"az": 98.0, "tilt": 26.0, "r": 0.06, "h": 0.1},
	{"az": 65.0, "tilt": 32.0, "r": 0.05, "h": 0.08},
	{"az": 110.0, "tilt": 36.0, "r": 0.05, "h": 0.09},
	{"az": 85.0, "tilt": 30.0, "r": 0.06, "h": 0.07},
	{"az": 75.0, "tilt": 42.0, "r": 0.04, "h": 0.09},
	{"az": 102.0, "tilt": 30.0, "r": 0.05, "h": 0.08},
	{"az": 68.0, "tilt": 36.0, "r": 0.06, "h": 0.1},
	{"az": 93.0, "tilt": 40.0, "r": 0.04, "h": 0.07},
	{"az": 78.0, "tilt": 27.0, "r": 0.05, "h": 0.09},
	{"az": 108.0, "tilt": 33.0, "r": 0.06, "h": 0.08},
	{"az": 88.0, "tilt": 37.0, "r": 0.05, "h": 0.1},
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


## The four recipes: for each clutter level, a recipe and its mirror image.
## Each: {name, clutter, color, steps: Array[item id] in the written order, mirror: bool}.
static func recipes() -> Array:
	var out := []
	for k in T_DISHES.size():
		var d: Dictionary = T_DISHES[k]
		var clutter: String = d["clutter"]
		var steps := []
		var mirrored := []
		for ch in PATTERNS[clutter]:
			var id: String = d["letters"][ch]
			steps.append(id)
			mirrored.append(mirror_item(id))
		out.append({"name": d["name"], "clutter": clutter, "color": d["color"], "steps": steps, "mirror": false})
		out.append({"name": MIRROR_NAMES[k], "clutter": clutter, "color": MIRROR_COLORS[k], "steps": mirrored, "mirror": true})
	return out


## A randomised trial: the four conditions in random order, each technique given one recipe
## of each mirrored pair at random, and every recipe's steps shuffled.
## Each dish: {technique, clutter, name, color, steps, mirror}.
static func trial_plan(seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var by_clutter := {}
	for r: Dictionary in recipes():
		if not by_clutter.has(r["clutter"]):
			by_clutter[r["clutter"]] = []
		by_clutter[r["clutter"]].append(r)
	var conditions := []
	for clutter in ["easy", "hard"]:
		var pair: Array = by_clutter[clutter]
		var flip := rng.randi() % 2
		for t in 2:
			var r: Dictionary = (pair[(t + flip) % 2] as Dictionary).duplicate(true)
			r["technique"] = ["T", "P"][t]
			r["steps"] = shuffle_steps(r["steps"], rng)
			conditions.append(r)
	_shuffle(conditions, rng)
	return conditions


static func tutorial_plan() -> Array:
	var out := []
	for t: Dictionary in TUTORIAL:
		var d := t.duplicate(true)
		d["clutter"] = "tutorial"
		d["mirror"] = false
		out.append(d)
	return out


## The same items in a random order, never the same item twice in a row.
static func shuffle_steps(steps: Array, rng: RandomNumberGenerator) -> Array:
	var out := steps.duplicate()
	for attempt in 500:
		_shuffle(out, rng)
		var ok := true
		for i in out.size() - 1:
			if out[i] == out[i + 1]:
				ok = false
				break
		if ok:
			return out
	return steps.duplicate()


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


## Goal pose of an item (base-centre frame, +Y = base to mouth) in the pot's frame.
## The item tips toward the centre from the main hand's side, its front turned to the seat
## (no roll), the way one pours with that hand. `half_width` lifts wide containers so their
## low edge clears the rim when tipped.
static func pour_pose(pour: Dictionary, mouth_h: float, half_width: float, left_handed: bool) -> Transform3D:
	var az := deg_to_rad(-float(pour["az"]) if left_handed else float(pour["az"]))
	var out := Vector3(sin(az), 0.0, cos(az)) # from the centre toward the pouring side
	var tilt := deg_to_rad(float(pour["tilt"]))
	var lift := half_width * cos(tilt)
	var mouth := out * float(pour["r"]) + Vector3.UP * (CookPot.RIM_Y + float(pour["h"]) + lift)
	var axis := (-out * cos(tilt) - Vector3.UP * sin(tilt)).normalized()
	var front := (Vector3.BACK - axis * axis.dot(Vector3.BACK)).normalized()
	var b := Basis(axis.cross(front).normalized(), axis, front)
	return Transform3D(b, mouth - axis * mouth_h)
