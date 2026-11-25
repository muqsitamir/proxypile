extends SceneTree
## Generates res://data/trials.json with a fixed seed.
## Run: Godot --headless --path . --xr-mode off --script res://tools/generate_trials.gd
##
## Per technique (T, P): 3 practice trials (Low, Low, High), 6 timed Low trials and 2 timed High trials.
## Low = working set of 3 bricks, 6 steps (each brick twice); High = 9 bricks, 18 steps.
## The same brick never appears twice in a row. Working sets rotate through the 12 shelf bricks
## across trials. Each trial uses distinct goal slots, balanced over top / wall / roof.

const SEED := 20261125
const OUT := "res://data/trials.json"

var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	rng.seed = SEED
	var house := House.new()
	root.add_child(house) # builds the slot list in _ready
	await process_frame
	assert(house.slots.size() == 24)
	var bricks: Array = PPConfig.SHELF_BRICKS.map(func(b): return b["id"])
	var slots_by_cat := {"top": [], "wall": [], "roof": []}
	for s in house.slots:
		slots_by_cat[s["category"]].append(s["id"])
	var data := {
		"version": 1,
		"seed": SEED,
		"generated_by": "tools/generate_trials.gd",
		"bricks": bricks,
		"slots": house.slots.map(func(s): return s["id"]),
		"techniques": {},
	}
	for tech in ["T", "P"]:
		# A different brick rotation per technique so the two blocks do not repeat sequences.
		var order := bricks.duplicate()
		_shuffle(order)
		var offset := 0
		var cell := {"practice": [], "Low": [], "High": []}
		for i in 2:
			cell["practice"].append(_trial("%s-PR-%02d" % [tech, i + 1], "Low", true, order, offset, slots_by_cat))
			offset += 3
		cell["practice"].append(_trial("%s-PR-03" % tech, "High", true, order, offset, slots_by_cat))
		offset += 9
		for i in 6:
			cell["Low"].append(_trial("%s-Low-%02d" % [tech, i + 1], "Low", false, order, offset, slots_by_cat))
			offset += 3
		for i in 2:
			cell["High"].append(_trial("%s-High-%02d" % [tech, i + 1], "High", false, order, offset, slots_by_cat))
			offset += 9
		data["techniques"][tech] = cell
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data"))
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	print("wrote %s" % OUT)
	quit()


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


func _trial(id: String, clutter: String, practice: bool, order: Array, offset: int, slots_by_cat: Dictionary) -> Dictionary:
	var n := 3 if clutter == "Low" else 9
	var working := []
	for j in n:
		working.append(order[(offset + j) % order.size()])
	var seq := _brick_sequence(working)
	var slots := _pick_slots(seq.size(), slots_by_cat)
	var steps := []
	for k in seq.size():
		steps.append({"brick": seq[k], "slot": slots[k]})
	return {"id": id, "clutter": clutter, "practice": practice, "working_set": working, "steps": steps}


## Each brick twice, shuffled, no brick twice in a row (retry until valid).
func _brick_sequence(working: Array) -> Array:
	var seq := []
	for _attempt in 1000:
		seq = working + working
		_shuffle(seq)
		var ok := true
		for k in range(1, seq.size()):
			if seq[k] == seq[k - 1]:
				ok = false
				break
		if ok:
			return seq
	push_error("could not build a sequence without repeats")
	return seq


## Distinct slots, as even as possible over the three categories, in shuffled order.
func _pick_slots(count: int, slots_by_cat: Dictionary) -> Array:
	var pools := {}
	for c in slots_by_cat:
		var p: Array = slots_by_cat[c].duplicate()
		_shuffle(p)
		pools[c] = p
	var cats := ["top", "wall", "roof"]
	_shuffle(cats)
	var out := []
	var k := 0
	while out.size() < count and k < 1000:
		var c: String = cats[k % 3]
		if not pools[c].is_empty():
			out.append(pools[c].pop_back())
		k += 1
	_shuffle(out)
	return out
