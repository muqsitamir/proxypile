extends SceneTree
## Regenerates data/trials.json from the drawn models below.
## Run: Godot --headless --path . --xr-mode off --script res://tools/generate_trials.gd
##
## Every build is a small 3D model made in two parts. Part 1 (the first half of the steps)
## builds the base with each working-set brick once; part 2 finishes the model with the
## same bricks again, so every brick has to be reselected: permanent proxies can be reused,
## temporary ones must be recreated. Low = 3 bricks x 2 = 6 placements; High = 9 x 2 = 18.
##
## Models come in pairs that share `pieces` (the same brick at every step) but have different
## shapes; one of each pair goes to each technique bank, and SessionPlan swaps the banks
## for every second group cycle. See scripts/blueprint.gd for the drawing format.

const OUT := "res://data/trials.json"

const PRACTICE := {
	"pieces": {"a": "2x4", "b": "2x2", "c": "1x2", "d": "1x2", "e": "2x4", "f": "2x2"},
	"pair": [
		{"name": "Ziggurat", "layers": [
			["aaaa", "aaaa", "bbc.", "bbc."],
			["dd..", "eeee", "eeee", "...."],
			["....", ".ff.", ".ff.", "...."],
		]},
		{"name": "Gate", "layers": [
			["aa..bb", "aa..bb", "aa....", "aa..c.", "....c."],
			[".eeee.", ".eeee.", "......", "....d.", "....d."],
			["..ff..", "..ff..", "......", "......", "......"],
		]},
	],
}

const LOW := [
	{"pieces": {"a": "2x3", "b": "1x4", "c": "1x1", "d": "1x4", "e": "2x3", "f": "1x1"},
	"pair": [
		{"name": "Tower", "layers": [
			[".aa.", ".aa.", ".aa.", "bbbb"],
			[".cd.", "..d.", "..d.", "..d."],
			["....", ".ee.", ".ee.", ".ee."],
			["....", ".f..", "....", "...."],
		]},
		{"name": "Pier", "layers": [
			["aaa.b", "aaa.b", "....b", "c...b"],
			[".....", ".dddd", ".....", "f...."],
			[".eee.", ".eee.", ".....", "....."],
		]},
	]},
	{"pieces": {"a": "2x4", "b": "T", "c": "1x2", "d": "T", "e": "1x2", "f": "2x4"},
	"pair": [
		{"name": "Rocket", "layers": [
			["..aa.", ".baa.", "bbaac", ".baac"],
			[".ddd.", "..d..", "...e.", "...e."],
			["..ff.", "..ff.", "..ff.", "..ff."],
		]},
		{"name": "Throne", "layers": [
			["aaaa", "aaaa", "bbb.", ".bcc"],
			[".ddd", "..d.", "e...", "e..."],
			["ffff", "ffff", "....", "...."],
		]},
	]},
	{"pieces": {"a": "U", "b": "2x2", "c": "1x3", "d": "2x2", "e": "1x3", "f": "U"},
	"pair": [
		{"name": "Fountain", "layers": [
			["aaaa", "abba", ".bb.", ".ccc"],
			["e...", "edd.", "edd.", "...."],
			["....", "f..f", "ffff", "...."],
		]},
		{"name": "Archway", "layers": [
			["aa.bb", ".a.bb", ".a..c", "aa..c", "....c"],
			[".dd..", ".dd..", ".....", "eee..", "....."],
			[".ffff", ".f..f", ".....", ".....", "....."],
		]},
	]},
	{"pieces": {"a": "L", "b": "1x2", "c": "2x3", "d": "1x2", "e": "2x3", "f": "L"},
	"pair": [
		{"name": "Crane", "layers": [
			["bcc.", "bcc.", ".cca", "aaaa"],
			["d...", "d...", ".eee", ".eee"],
			["..f.", "..f.", "..f.", "..ff"],
		]},
		{"name": "Lantern", "layers": [
			["aaaa", "a.bb", ".ccc", ".ccc"],
			[".d..", ".dee", "..ee", "..ee"],
			[".ff.", "..f.", "..f.", "..f."],
		]},
	]},
	{"pieces": {"a": "Z", "b": "2x2", "c": "1x4", "d": "1x4", "e": "Z", "f": "2x2"},
	"pair": [
		{"name": "Serpent", "layers": [
			["aa...", "caabb", "c..bb", "c....", "c...."],
			["...ff", "...ff", "dddd.", ".....", "....."],
			[".....", ".ee..", "..ee.", ".....", "....."],
		]},
		{"name": "Bridge", "layers": [
			[".a..bb", "aa..bb", "a.....", "......", "cccc.."],
			["......", ".dddd.", "......", "ff....", "ff...."],
			["..ee..", "...ee.", "......", "......", "......"],
		]},
	]},
	{"pieces": {"a": "Corner", "b": "2x4", "c": "1x1", "d": "Corner", "e": "1x1", "f": "2x4"},
	"pair": [
		{"name": "Nest", "layers": [
			["c.....", "bbbba.", "bbbbaa"],
			["......", "e.dd..", "..d..."],
			["......", "ffff..", "ffff.."],
		]},
		{"name": "Kiosk", "layers": [
			["aabb", ".abb", "..bb", "c.bb"],
			["..e.", "....", ".d..", "dd.."],
			["....", "....", "ffff", "ffff"],
		]},
	]},
]

const HIGH := [
	{"pieces": {"a": "2x4", "b": "2x3", "c": "1x4", "d": "1x2", "e": "2x2", "f": "T", "g": "1x3", "h": "1x1", "i": "Corner",
		"j": "1x3", "k": "1x2", "l": "1x4", "m": "2x4", "n": "2x3", "o": "2x2", "p": "T", "q": "Corner", "r": "1x1"},
	"pair": [
		{"name": "House", "layers": [
			["aaaaee", "aaaaee", "bbbggg", "bbbddh"],
			["c.fffk", "c..f.k", "c....i", "cjjjii"],
			["mmmm.l", "mmmm.l", "nnnool", "nnnool"],
			[".....r", "ppp...", ".p.qq.", "...q.."],
		]},
		{"name": "Spaceship", "layers": [
			["...aa...", "...aa...", "...aa...", "...aa...", "...bb...", "..dbbee.", "..dbbee."],
			["...f....", "..fff...", "...kk...", "..jjj...", "ccccllll", ".....ii.", "..gggih."],
			["........", "...mm...", "...mm...", "...mm...", "...mm...", "..nnnoo.", "..nnnoo."],
			["........", "...p....", "...pp...", "...p....", "........", "..qq.r..", "...q...."],
		]},
	]},
	{"pieces": {"a": "2x4", "b": "1x4", "c": "U", "d": "2x2", "e": "1x3", "f": "Corner", "g": "L", "h": "Z", "i": "1x2",
		"j": "2x4", "k": "1x2", "l": "U", "m": "2x2", "n": "1x4", "o": "Z", "p": "L", "q": "1x3", "r": "Corner"},
	"pair": [
		{"name": "Robot", "layers": [
			[".aa.b..", ".aa.b..", ".aa.b..", ".aa.b..", "......."],
			[".......", ".cccc..", ".c..c..", ".......", "......."],
			["...e...", ".ddef..", ".ddeff.", ".......", "......."],
			[".......", ".ggggi.", ".ghh.i.", "...hh..", "......."],
			[".......", ".jjjjkk", ".jjjj..", ".nnnn..", "......."],
			[".......", ".llllq.", ".l..lq.", ".oo..q.", "..oo..."],
			[".......", "..mm...", "..mm...", ".......", "......."],
			[".......", ".pppp..", ".p.....", ".......", "......."],
			[".......", ".r.....", ".rr....", ".......", "......."],
		]},
		{"name": "Castle", "layers": [
			["b.aaaadd", "b.aaaadd", "b......e", "b......e", "f.c..c.e", "ffcccc.."],
			["...hh.jj", "g...hhjj", "g.....jj", "g.....jj", "gg......", "...ii..."],
			["......mm", "k.nnnnmm", "k.......", "........", "..l..l..", "..llll.."],
			["p......o", "p.qqq.oo", "p.....o.", "pp......", ".....r..", "....rr.."],
		]},
	]},
]

## The tutorial builds a tiny two-part model with 2 bricks (B03 1x4, B05 2x2), 2 uses each.
const TUTORIAL := {
	"pieces": {"a": "1x4", "b": "2x2", "c": "1x4", "d": "2x2"},
	"T": {"name": "Totem", "layers": [
		[".a..", ".a..", ".a..", ".a.."],
		["....", ".bb.", ".bb.", "...."],
		["....", "cccc", "....", "...."],
		[".dd.", ".dd.", "....", "...."],
	]},
	"P": {"name": "Footbridge", "layers": [
		["a....", "a..bb", "a..bb", "a...."],
		[".....", "cccc.", ".....", "....."],
		[".....", ".dd..", ".dd..", "....."],
	]},
}


func _initialize() -> void:
	var errors := []
	var data := {
		"version": 4, "generated_by": "tools/generate_trials.gd",
		"bricks": PPConfig.SHELF_BRICKS.map(func(b): return b["id"]), "techniques": {},
	}
	for bank in 2:
		var technique: String = ["T", "P"][bank]
		var cell := {"practice": [_trial("%s-PR-01" % technique, "Low", PRACTICE, bank, true, errors)],
			"Low": [], "High": []}
		for i in LOW.size():
			cell["Low"].append(_trial("%s-Low-%02d" % [technique, i + 1], "Low", LOW[i], bank, false, errors))
		for i in HIGH.size():
			cell["High"].append(_trial("%s-High-%02d" % [technique, i + 1], "High", HIGH[i], bank, false, errors))
		data["techniques"][technique] = cell
	var tutorial := {}
	for technique in ["T", "P"]:
		var model: Dictionary = TUTORIAL[technique].duplicate()
		model["pieces"] = TUTORIAL["pieces"]
		var steps := _steps(model, errors)
		tutorial[technique] = {"pattern": model["name"], "steps": steps}
	data["tutorial"] = tutorial
	if not errors.is_empty():
		for e in errors:
			push_error(e)
		quit(1)
		return
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	if file == null:
		push_error("Could not write %s" % OUT)
		quit(1)
		return
	file.store_string(JSON.stringify(data, "  ") + "\n")
	file.close()
	print("wrote %s" % OUT)
	quit()


func _steps(model: Dictionary, errors: Array) -> Array:
	var steps := Blueprint.solve(model, errors)
	for p in Blueprint.validate(steps):
		errors.append("%s: %s" % [model["name"], p])
	var half := steps.size() / 2
	for i in steps.size():
		var st: Dictionary = steps[i]
		st.erase("letter")
		st.erase("shape")
		st["slot"] = "S%02d" % (i + 1)
		st["part"] = 1 if i < half else 2
	return steps


func _trial(id: String, clutter: String, group: Dictionary, bank: int, practice: bool, errors: Array) -> Dictionary:
	var model: Dictionary = group["pair"][bank].duplicate()
	model["pieces"] = group["pieces"]
	var steps := _steps(model, errors)
	var count := 3 if clutter == "Low" else 9
	var half := steps.size() / 2
	var first := steps.slice(0, half).map(func(s): return s["brick"])
	var second := steps.slice(half).map(func(s): return s["brick"])
	var distinct := {}
	for b in first:
		distinct[b] = true
	if steps.size() != count * 2 or distinct.size() != count:
		errors.append("%s: part 1 must use %d different bricks once each" % [model["name"], count])
	var a := first.duplicate()
	var b := second.duplicate()
	a.sort()
	b.sort()
	if a != b:
		errors.append("%s: part 2 must reuse exactly the part 1 bricks" % model["name"])
	return {"id": id, "clutter": clutter, "practice": practice, "working_set": first,
		"pattern": model["name"], "steps": steps}
