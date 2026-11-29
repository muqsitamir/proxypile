extends SceneTree
## Regenerates the two technique blocks from named, stud-aligned patterns.
## Run: Godot --headless --path . --xr-mode off --script res://tools/generate_trials.gd

const SEED := 20261125
const OUT := "res://data/trials.json"
## Each occupied cell reserves up to four studs across and two studs deep.
const PRACTICE := {"name": "Steps", "rows": ["#...", "##..", "###."]}
const LOW := [
	{"name": "Arch", "rows": [".##.", "#..#", "#..#"]},
	{"name": "Bridge", "rows": ["####", "#..#"]},
	{"name": "Chevron", "rows": ["#..#", ".##.", ".##."]},
	{"name": "Corner", "rows": ["#...", "#...", "#...", "###."]},
	{"name": "Cross", "rows": [".#..", "###.", ".#..", ".#.."]},
	{"name": "Zigzag", "rows": ["##..", ".##.", "..##"]},
]
const HIGH := [
	{"name": "Hourglass", "rows": ["####", ".##.", ".##.", ".##.", ".##.", ".##.", "####"]},
	{"name": "Rocket", "rows": [".##.", ".##.", ".##.", ".##.", "####", "####", ".##."]},
]

var rng := RandomNumberGenerator.new()
var footprints := {}


func _initialize() -> void:
	rng.seed = SEED
	var bricks: Array = PPConfig.SHELF_BRICKS.map(func(b): return b["id"])
	for brick in PPConfig.SHELF_BRICKS:
		footprints[brick["id"]] = PPConfig.BRICK_SHAPES[brick["shape"]]
	var data := {
		"version": 2, "seed": SEED, "generated_by": "tools/generate_trials.gd",
		"bricks": bricks, "techniques": {},
	}
	for technique in ["T", "P"]:
		var order := bricks.duplicate()
		_shuffle(order)
		var cell := {"practice": [_trial("%s-PR-01" % technique, "Low", PRACTICE, order, 0, true)],
			"Low": [], "High": []}
		var offset := 3
		for i in LOW.size():
			cell["Low"].append(_trial("%s-Low-%02d" % [technique, i + 1], "Low", LOW[i], order, offset, false))
			offset += 3
		for i in HIGH.size():
			cell["High"].append(_trial("%s-High-%02d" % [technique, i + 1], "High", HIGH[i], order, offset, false))
			offset += 9
		data["techniques"][technique] = cell
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	if file == null:
		push_error("Could not write %s" % OUT)
		quit(1)
		return
	file.store_string(JSON.stringify(data, "  ") + "\n")
	file.close()
	print("wrote %s" % OUT)
	quit()


func _shuffle(items: Array) -> void:
	for i in range(items.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var item = items[i]
		items[i] = items[j]
		items[j] = item


func _trial(id: String, clutter: String, pattern: Dictionary, order: Array, offset: int, practice: bool) -> Dictionary:
	var count := 3 if clutter == "Low" else 9
	var working := []
	for i in count:
		working.append(order[(offset + i) % order.size()])
	# Introduce the whole working set before reselection, giving parked proxies time to accumulate.
	var first := working.duplicate()
	var second := working.duplicate()
	_shuffle(first)
	_shuffle(second)
	if first.back() == second.front():
		second.push_back(second.pop_front())
	return {"id": id, "clutter": clutter, "practice": practice, "working_set": working,
		"pattern": pattern["name"], "steps": _placements(pattern["rows"], first + second)}


func _placements(rows: Array, bricks: Array) -> Array:
	var left := 3
	var right := 0
	for row: String in rows:
		left = mini(left, row.find("#"))
		right = maxi(right, row.rfind("#"))
	var steps := []
	var z_edge := 0
	for row: String in rows:
		var row_depth := 0
		var column := 0
		while column < row.length():
			if row[column] != "#":
				column += 1
				continue
			var start := column
			var span := 0
			var start_step := steps.size()
			while column < row.length() and row[column] == "#":
				var brick: String = bricks[start_step + column - start]
				var studs: Vector2i = footprints[brick]
				span += studs.y
				row_depth = maxi(row_depth, studs.x)
				column += 1
			# Pack adjacent cells as one row of touching bricks, keeping gaps in the pattern.
			var centre := 2 * (start + column - 1 - left - right)
			var x_edge := roundi(centre - span * 0.5)
			for _i in range(start, column):
				var brick: String = bricks[steps.size()]
				var studs: Vector2i = footprints[brick]
				steps.append({"brick": brick, "slot": "S%02d" % (steps.size() + 1),
					"x": x_edge + studs.y * 0.5, "z": z_edge + studs.x * 0.5, "yaw": 90})
				x_edge += studs.y
		z_edge += row_depth
	for step: Dictionary in steps:
		step["z"] -= z_edge / 2 # integer studs so the centred build stays on the grid
	assert(steps.size() == bricks.size())
	return steps
