class_name Blueprint
extends RefCounted
## Builds are drawn as stacked layers of ASCII, one letter per brick:
##
##   "layers": [ [".aa.", ".aa."],     # layer 0, on the baseplate
##               ["..b.", "..b."] ],   # layer 1, on top
##   "pieces": {"a": "2x2", "b": "1x2"}
##
## Rows run away-to-near (toward the seat is down the page), columns left to right.
## Letters give the build order (a first). `solve` finds each brick's slot and yaw from
## the drawn cells, centres the model on the baseplate, and `validate` checks that it
## can really be built in that order: every brick rests on the plate or on a brick placed
## earlier, never slides under one, and never overlaps one.

## Plate cells run from -HALF to HALF - 1 on both axes.
const HALF := PPConfig.BASEPLATE_STUDS / 2


## Steps in build order: {letter, shape, brick, layer, x, z, yaw}. x/z are the brick's
## centre in studs from the plate centre (House.goal_transform). Errors are appended to `errors`.
static func solve(model: Dictionary, errors: Array) -> Array:
	var pieces: Dictionary = model["pieces"]
	var layers: Array = model["layers"]
	var cells := {} # letter -> {layer, cells: Array[Vector2i]}
	for li in layers.size():
		var rows: Array = layers[li]
		for r in rows.size():
			var row: String = rows[r]
			for c in row.length():
				var ch := row[c]
				if ch == "." or ch == " ":
					continue
				if not pieces.has(ch):
					errors.append("%s: letter '%s' is not in pieces" % [model["name"], ch])
					continue
				if not cells.has(ch):
					cells[ch] = {"layer": li, "cells": []}
				elif cells[ch]["layer"] != li:
					errors.append("%s: '%s' is drawn on two layers" % [model["name"], ch])
				cells[ch]["cells"].append(Vector2i(c, r))
	# Centre the whole model on the plate.
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-(1 << 20), -(1 << 20))
	for ch in cells:
		for v: Vector2i in cells[ch]["cells"]:
			lo = Vector2i(mini(lo.x, v.x), mini(lo.y, v.y))
			hi = Vector2i(maxi(hi.x, v.x), maxi(hi.y, v.y))
	var shift := -Vector2i(floori((lo.x + hi.x + 1) / 2.0), floori((lo.y + hi.y + 1) / 2.0))
	var letters := pieces.keys()
	letters.sort()
	var steps := []
	for ch: String in letters:
		if not cells.has(ch):
			errors.append("%s: piece '%s' is not drawn" % [model["name"], ch])
			continue
		var shape: String = pieces[ch]
		var target: Array[Vector2i] = []
		for v: Vector2i in cells[ch]["cells"]:
			target.append(v + shift)
		var fit := _fit(shape, target)
		if fit.is_empty():
			errors.append("%s: '%s' does not form a %s (mirrored L or Z?)" % [model["name"], ch, shape])
			continue
		steps.append({"letter": ch, "shape": shape, "brick": brick_for(shape), "layer": cells[ch]["layer"],
			"x": fit["x"], "z": fit["z"], "yaw": fit["yaw"]})
	return steps


static func brick_for(shape: String) -> String:
	for b: Dictionary in PPConfig.SHELF_BRICKS:
		if b["shape"] == shape:
			return b["id"]
	return ""


static func shape_for(brick: String) -> String:
	for b: Dictionary in PPConfig.SHELF_BRICKS:
		if b["id"] == brick:
			return b["shape"]
	return ""


## Plate cells covered by `shape` centred at (x, z) studs and turned `yaw` degrees.
static func cells_of(shape: String, x: float, z: float, yaw: float) -> Array[Vector2i]:
	var rows: Array = PPConfig.BRICK_SHAPES[shape]
	var size := PPConfig.shape_size(shape)
	var basis := Basis(Vector3.UP, deg_to_rad(yaw))
	var out: Array[Vector2i] = []
	for r in size.y:
		for c in size.x:
			if rows[r][c] != "#":
				continue
			var local := Vector3(c + 0.5 - size.x * 0.5, 0.0, r + 0.5 - size.y * 0.5)
			var v := basis * local
			out.append(Vector2i(floori(x + v.x + 0.001), floori(z + v.z + 0.001)))
	return out


## Finds the centre and yaw at which `shape` covers exactly `target`; empty if none.
static func _fit(shape: String, target: Array[Vector2i]) -> Dictionary:
	var want := {}
	var mean := Vector2.ZERO
	for v in target:
		want[v] = true
		mean += Vector2(v) + Vector2(0.5, 0.5)
	mean /= target.size()
	for yaw in [0, 90, 180, 270]:
		var probe := cells_of(shape, 0.0, 0.0, yaw)
		if probe.size() != target.size():
			continue
		var pm := Vector2.ZERO
		for v in probe:
			pm += Vector2(v) + Vector2(0.5, 0.5)
		pm /= probe.size()
		var off := mean - pm
		var x := snappedf(off.x, 0.5)
		var z := snappedf(off.y, 0.5)
		var ok := true
		for v in cells_of(shape, x, z, yaw):
			if not want.has(v):
				ok = false
				break
		if ok:
			return {"x": x, "z": z, "yaw": yaw}
	return {}


## Build-order problems of `steps` ({brick, layer, x, z, yaw}); empty when buildable.
static func validate(steps: Array) -> Array[String]:
	var problems: Array[String] = []
	var occupied := {} # Vector3i(x, z, layer) -> step number
	for i in steps.size():
		var st: Dictionary = steps[i]
		var layer := int(st.get("layer", 0))
		var cells := cells_of(shape_for(st["brick"]), float(st["x"]), float(st["z"]), float(st["yaw"]))
		var supported := layer == 0
		for v in cells:
			if v.x < -HALF or v.x >= HALF or v.y < -HALF or v.y >= HALF:
				problems.append("step %d leaves the baseplate" % (i + 1))
			if occupied.has(Vector3i(v.x, v.y, layer)):
				problems.append("step %d overlaps step %d" % [i + 1, occupied[Vector3i(v.x, v.y, layer)]])
			if occupied.has(Vector3i(v.x, v.y, layer + 1)):
				problems.append("step %d would slide under step %d" % [i + 1, occupied[Vector3i(v.x, v.y, layer + 1)]])
			if layer > 0 and occupied.has(Vector3i(v.x, v.y, layer - 1)):
				supported = true
		if not supported:
			problems.append("step %d floats (nothing underneath)" % (i + 1))
		for v in cells:
			occupied[Vector3i(v.x, v.y, layer)] = i + 1
	return problems
