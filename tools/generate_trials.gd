extends SceneTree
## Regenerates the two technique blocks from named, stud-aligned patterns.
## Run: Godot --headless --path . --xr-mode off --script res://tools/generate_trials.gd

const SEED := 20261125
const OUT := "res://data/trials.json"
## Each occupied cell reserves up to four studs across and two studs deep.
const PRACTICE := [
	{"name": "Steps", "rows": ["#...", "##..", "###."]},
	{"name": "Tile", "rows": ["###.", "###."]},
]
const LOW := [
	[
		{"name": "Bridge", "rows": ["####", "#..#"]},
		{"name": "Pennant", "rows": ["###.", ".##.", ".#.."]},
		{"name": "Corner", "rows": ["#...", "#...", "#...", "###."]},
		{"name": "Cross", "rows": [".#..", "###.", ".#..", ".#.."]},
		{"name": "Zigzag", "rows": ["##..", ".##.", "..##"]},
		{"name": "Fork", "rows": ["#.#.", "###.", ".#.."]},
	],
	[
		{"name": "Boot", "rows": ["#...", "#...", "##..", "##.."]},
		{"name": "Crook", "rows": [".##.", "##..", "#...", "#..."]},
		{"name": "Chair", "rows": ["#...", "###.", "#.#."]},
		{"name": "Ledge", "rows": ["####", "##.."]},
		{"name": "Hook", "rows": [".###", ".#.#", ".#.."]},
		{"name": "Crank", "rows": ["#...", "####", "...#"]},
	],
]
const HIGH := [
	[
		{"name": "Hourglass", "rows": ["####", ".##.", ".##.", ".##.", ".##.", ".##.", "####"]},
		{"name": "Rocket", "rows": [".##.", ".##.", ".##.", ".##.", "####", "####", ".##."]},
	],
	[
		{"name": "Key", "rows": ["###.", "#.#.", "###.", ".#..", ".#..", ".###", ".##.", ".###"]},
		{"name": "Mug", "rows": ["##..", "####", "##.#", "##.#", "####", "##.."]},
	],
]

var rng := RandomNumberGenerator.new()
var footprints := {}
var cell_offsets := {}


func _initialize() -> void:
	var bricks: Array = PPConfig.SHELF_BRICKS.map(func(b): return b["id"])
	for brick in PPConfig.SHELF_BRICKS:
		var shape: String = brick["shape"]
		var size := PPConfig.shape_size(shape)
		footprints[brick["id"]] = size
		var offsets: Array[Vector2i] = []
		for z in size.y:
			for x in size.x:
				if PPConfig.BRICK_SHAPES[shape][z][x] == "#":
					offsets.append(Vector2i(z, size.x - 1 - x)) # goal yaw is 90 degrees
		cell_offsets[brick["id"]] = offsets
	var data := {
		"version": 3, "seed": SEED, "generated_by": "tools/generate_trials.gd",
		"bricks": bricks, "techniques": {},
	}
	for bank in 2:
		var technique: String = ["T", "P"][bank]
		# Paired layouts request identical bricks in identical order.
		rng.seed = SEED
		var order := bricks.duplicate()
		_shuffle(order)
		var cell := {"practice": [_trial("%s-PR-01" % technique, "Low", PRACTICE[bank], order, 0, true)],
			"Low": [], "High": []}
		var offset := 3
		for i in LOW[bank].size():
			cell["Low"].append(_trial("%s-Low-%02d" % [technique, i + 1], "Low", LOW[bank][i], order, offset, false))
			offset += 3
		for i in HIGH[bank].size():
			cell["High"].append(_trial("%s-High-%02d" % [technique, i + 1], "High", HIGH[bank][i], order, offset, false))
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
	var motif: Array[Vector2i] = []
	var z_edge := 0
	for row_index in rows.size():
		var row: String = rows[row_index]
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
			for col in range(start, column):
				motif.append(Vector2i(col, row_index))
				var brick: String = bricks[steps.size()]
				var studs: Vector2i = footprints[brick]
				steps.append({"brick": brick, "slot": "S%02d" % (steps.size() + 1),
					"x": x_edge + studs.y * 0.5, "z": z_edge + studs.x * 0.5, "yaw": 90})
				x_edge += studs.y
		z_edge += row_depth
	for step: Dictionary in steps:
		step["z"] -= z_edge / 2 # integer studs so the centred build stays on the grid
	assert(steps.size() == bricks.size())
	_connect_layout(steps, motif)
	return steps


## Grow the intended silhouette outwards from its first piece. Each new outline
## touches existing studs along an edge and stays near its nominal pattern cell.
## This determines final slots only; the participant still sees the paired task order.
func _connect_layout(steps: Array, motif: Array[Vector2i]) -> void:
	var occupied := {}
	var queue: Array[int] = [0]
	for index in queue:
		for other in motif.size():
			if not queue.has(other) and (motif[index] - motif[other]).length_squared() == 1:
				queue.append(other)
	assert(queue.size() == steps.size())
	for index in queue:
		var step: Dictionary = steps[index]
		var size: Vector2i = footprints[step.brick]
		var offsets: Array = cell_offsets[step.brick]
		var half := Vector2(size.y, size.x) * 0.5
		var desired := Vector2(step.x, step.z) - half
		var best := Vector2i.ZERO
		var best_cost := INF
		var edge := PPConfig.BASEPLATE_STUDS / 2
		for z in range(-edge, edge - size.x + 1):
			for x in range(-edge, edge - size.y + 1):
				var corner := Vector2i(x, z)
				var distance := Vector2(corner).distance_squared_to(desired)
				if distance >= best_cost:
					continue
				var touches := occupied.is_empty()
				var overlaps := false
				for offset: Vector2i in offsets:
					var cell := corner + offset
					if occupied.has(cell):
						overlaps = true
						break
					for side in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
						if occupied.has(cell + side):
							touches = true
							break
				if touches and not overlaps:
					best_cost = distance
					best = corner
		assert(best_cost < INF, "No connected slot fits")
		for offset: Vector2i in offsets:
			occupied[best + offset] = true
		step.x = best.x + half.x
		step.z = best.y + half.y
