class_name PotionData
extends RefCounted
## Everything the potion-lab pilot is made of: the ingredient bottles in the cabinet,
## the two recipes, and where each pour happens around the cauldron.
##
## Why recipes repeat ingredients: a permanent mini copy only pays off when the same object
## is needed again. Both recipes have the same shape, A B A C B: steps 3 and 5 reuse a bottle
## from an earlier step, so in the permanent part they can be grabbed straight from the air,
## while in the temporary part they must be pointed at in the cabinet again.

## Liquid colours avoid the halo colours (yellow, red, blue, cyan).
const INGREDIENTS := [
	# Top shelf, left to right
	{"id": "fairy_dust", "name": "Fairy Dust", "kind": "vial", "liquid": Color(0.98, 0.55, 0.78)},
	{"id": "troll_sweat", "name": "Troll Sweat", "kind": "potbelly", "liquid": Color(0.52, 0.55, 0.22)},
	{"id": "nightshade", "name": "Nightshade", "kind": "tear", "liquid": Color(0.52, 0.22, 0.78)},
	{"id": "ogre_tea", "name": "Ogre Tea", "kind": "jar", "liquid": Color(0.72, 0.56, 0.36)},
	{"id": "spider_silk", "name": "Spider Silk", "kind": "hex", "liquid": Color(0.72, 0.72, 0.76)},
	{"id": "goblin_grog", "name": "Goblin Grog", "kind": "wine", "liquid": Color(0.18, 0.38, 0.16)},
	# Middle shelf
	{"id": "rose_nectar", "name": "Rose Nectar", "kind": "round", "liquid": Color(0.85, 0.2, 0.55)},
	{"id": "dragon_pepper", "name": "Dragon Pepper", "kind": "cone", "liquid": Color(0.98, 0.45, 0.08)},
	{"id": "swamp_mud", "name": "Swamp Mud", "kind": "square", "liquid": Color(0.4, 0.27, 0.15)},
	{"id": "pixie_glow", "name": "Pixie Glow", "kind": "tear", "liquid": Color(0.78, 0.62, 0.95)},
	{"id": "toad_slime", "name": "Toad Slime", "kind": "jar", "liquid": Color(0.3, 0.78, 0.25)},
	{"id": "bat_breath", "name": "Bat Breath", "kind": "vial", "liquid": Color(0.42, 0.18, 0.32)},
	# Bottom shelf
	{"id": "mandrake", "name": "Mandrake Juice", "kind": "hex", "liquid": Color(0.95, 0.68, 0.55)},
	{"id": "moonwater", "name": "Moonwater", "kind": "round", "liquid": Color(0.93, 0.93, 0.98)},
	{"id": "witch_hazel", "name": "Witch Hazel", "kind": "potbelly", "liquid": Color(0.55, 0.68, 0.5)},
	{"id": "phoenix_ash", "name": "Phoenix Ash", "kind": "square", "liquid": Color(0.2, 0.17, 0.17)},
	{"id": "coal_tar", "name": "Coal Tar", "kind": "cone", "liquid": Color(0.12, 0.12, 0.13)},
	{"id": "frog_spawn", "name": "Frog Spawn", "kind": "wine", "liquid": Color(0.62, 0.8, 0.45)},
]

## Where the mouth of the bottle goes, in the cauldron's frame: `az` is the side of the
## cauldron the bottle pours from (degrees, 0 = the side facing the seat, +90 = right),
## `tilt` how far the bottle tips below level, `r` the mouth's distance from the centre
## and `h` its height above the rim. The permanent recipe uses the mirror image (az -> -az)
## so both parts are equally hard without being identical.
const POURS := [
	{"az": -55.0, "tilt": 35.0, "r": 0.07, "h": 0.07},
	{"az": 50.0, "tilt": 25.0, "r": 0.08, "h": 0.09},
	{"az": 150.0, "tilt": 45.0, "r": 0.06, "h": 0.08},
	{"az": -140.0, "tilt": 30.0, "r": 0.08, "h": 0.07},
	{"az": 95.0, "tilt": 40.0, "r": 0.07, "h": 0.1},
]

const RECIPES := {
	"T": {"name": "Giggle Tonic", "color": Color(0.98, 0.62, 0.85),
		"steps": ["fairy_dust", "toad_slime", "fairy_dust", "moonwater", "toad_slime"], "mirror": false},
	"P": {"name": "Dragon's Breath", "color": Color(1.0, 0.42, 0.1),
		"steps": ["dragon_pepper", "phoenix_ash", "dragon_pepper", "nightshade", "phoenix_ash"], "mirror": true},
}

const ORDER := ["T", "P"]

## Bottle outlines: Vector2(radius, height) from the base centre up to the mouth.
## `seg` 4 / 6 give square and hexagonal bottles; `fill` is the liquid level,
## `label` an optional paper band, `cork` where the stopper starts (all in metres).
const KINDS := {
	"round": {"seg": 14, "fill": 0.085, "cork": 0.178, "label": [],
		"outline": [Vector2(0, 0), Vector2(0.03, 0), Vector2(0.055, 0.02), Vector2(0.066, 0.055), Vector2(0.058, 0.092),
			Vector2(0.034, 0.118), Vector2(0.018, 0.128), Vector2(0.018, 0.178), Vector2(0.023, 0.184), Vector2(0.023, 0.205), Vector2(0, 0.205)]},
	"vial": {"seg": 12, "fill": 0.15, "cork": 0.198, "label": [0.06, 0.1],
		"outline": [Vector2(0, 0), Vector2(0.02, 0), Vector2(0.026, 0.008), Vector2(0.026, 0.188), Vector2(0.021, 0.198),
			Vector2(0.023, 0.2), Vector2(0.023, 0.228), Vector2(0, 0.228)]},
	"cone": {"seg": 14, "fill": 0.06, "cork": 0.152, "label": [],
		"outline": [Vector2(0, 0), Vector2(0.068, 0), Vector2(0.072, 0.008), Vector2(0.026, 0.118), Vector2(0.02, 0.13),
			Vector2(0.02, 0.152), Vector2(0.025, 0.156), Vector2(0.025, 0.18), Vector2(0, 0.18)]},
	"jar": {"seg": 14, "fill": 0.085, "cork": 0.113, "label": [0.035, 0.07],
		"outline": [Vector2(0, 0), Vector2(0.058, 0), Vector2(0.065, 0.008), Vector2(0.065, 0.1), Vector2(0.056, 0.11),
			Vector2(0.056, 0.113), Vector2(0.069, 0.118), Vector2(0.069, 0.142), Vector2(0.03, 0.15), Vector2(0.016, 0.162), Vector2(0, 0.166)]},
	"tear": {"seg": 14, "fill": 0.07, "cork": 0.175, "label": [],
		"outline": [Vector2(0, 0), Vector2(0.028, 0), Vector2(0.052, 0.022), Vector2(0.06, 0.058), Vector2(0.047, 0.105),
			Vector2(0.024, 0.145), Vector2(0.015, 0.165), Vector2(0.015, 0.175), Vector2(0.02, 0.18), Vector2(0.02, 0.205), Vector2(0, 0.205)]},
	"square": {"seg": 4, "fill": 0.09, "cork": 0.182, "label": [0.04, 0.08],
		"outline": [Vector2(0, 0), Vector2(0.06, 0), Vector2(0.064, 0.008), Vector2(0.064, 0.13), Vector2(0.046, 0.155),
			Vector2(0.022, 0.165), Vector2(0.022, 0.182), Vector2(0.03, 0.186), Vector2(0.03, 0.205), Vector2(0, 0.205)]},
	"potbelly": {"seg": 14, "fill": 0.06, "cork": 0.18, "label": [],
		"outline": [Vector2(0, 0), Vector2(0.045, 0), Vector2(0.069, 0.035), Vector2(0.069, 0.07), Vector2(0.05, 0.1),
			Vector2(0.042, 0.112), Vector2(0.05, 0.13), Vector2(0.046, 0.155), Vector2(0.022, 0.172), Vector2(0.02, 0.18),
			Vector2(0.025, 0.184), Vector2(0.025, 0.206), Vector2(0, 0.206)]},
	"hex": {"seg": 6, "fill": 0.11, "cork": 0.192, "label": [0.05, 0.09],
		"outline": [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.054, 0.008), Vector2(0.054, 0.148), Vector2(0.036, 0.17),
			Vector2(0.019, 0.18), Vector2(0.019, 0.192), Vector2(0.025, 0.196), Vector2(0.025, 0.218), Vector2(0, 0.218)]},
	"wine": {"seg": 14, "fill": 0.12, "cork": 0.222, "label": [0.04, 0.095],
		"outline": [Vector2(0, 0), Vector2(0.041, 0), Vector2(0.045, 0.008), Vector2(0.045, 0.148), Vector2(0.036, 0.178),
			Vector2(0.018, 0.2), Vector2(0.016, 0.222), Vector2(0.021, 0.226), Vector2(0.021, 0.246), Vector2(0, 0.246)]},
}

const GLASS := Color(0.78, 0.86, 0.84)
const CORK := Color(0.5, 0.34, 0.2)
const PAPER := Color(0.93, 0.87, 0.72)


static func ingredient(id: String) -> Dictionary:
	for d: Dictionary in INGREDIENTS:
		if d["id"] == id:
			return d
	return {}


## Goal pose of a bottle (base-centre frame, +Y = base to mouth) in the cauldron's frame,
## for a bottle whose mouth is `mouth_h` above its base.
static func pour_pose(pour: Dictionary, mouth_h: float, mirror: bool) -> Transform3D:
	var az := deg_to_rad(-float(pour["az"]) if mirror else float(pour["az"]))
	var out := Vector3(sin(az), 0.0, cos(az)) # from the centre toward the pouring side
	var tilt := deg_to_rad(float(pour["tilt"]))
	var mouth := out * float(pour["r"]) + Vector3.UP * (Cauldron.RIM_Y + float(pour["h"]))
	# The bottle's axis points from its base to its mouth: inward and down.
	var axis := (-out * cos(tilt) - Vector3.UP * sin(tilt)).normalized()
	var side := axis.cross(Vector3.UP).normalized()
	var b := Basis(side, axis, side.cross(axis).normalized())
	return Transform3D(b, mouth - axis * mouth_h)
