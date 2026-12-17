extends SceneTree
## Headless self-test for the kitchen pilot (scenes/kitchen.tscn).
## Run: Godot --headless --path . --xr-mode off --script res://tools/kitchen_selftest.gd
##
## Checks the data (5 vs 10 items, reuse, mirrored permanent dishes), the layout
## (sightlines, item sizes, pour poses), then plays all four dishes with simulated hands:
## temporary (pot held throughout, every item pointed at) and permanent (pot parked,
## reused items grabbed from the air).

const EYE := Vector3(0, 1.2, 0)

var failures := 0
var main: Node3D
var lab: KitchenLab
var pm: ProxyManager
var lg: XRController3D
var rg: XRController3D


func _initialize() -> void:
	main = load("res://scenes/kitchen.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	lab = main.lab
	pm = main.proxies
	if lab == null:
		print("KITCHEN SELFTEST FAILED (scene did not load)")
		quit(1)
		return
	lg = main.get_node("XROrigin3D/LeftGrip")
	rg = main.get_node("XROrigin3D/RightGrip")
	_check_data()
	_check_layout()
	await _play()
	print("KITCHEN SELFTEST %s (%d failures)" % ["PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func check(cond: bool, what: String) -> void:
	if not cond:
		failures += 1
		print("  FAIL: " + what)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check_data() -> void:
	var grid_ids := {}
	for row: Array in KitchenData.GRID:
		for id in row:
			check(not grid_ids.has(id), "pantry ids are unique (%s)" % id)
			grid_ids[id] = true
			check(KitchenData.ITEMS.has(id), "%s is defined" % id)
	check(grid_ids.size() == 10, "the pantry holds 10 items")
	for id: String in KitchenData.ITEMS:
		var d: Dictionary = KitchenData.ITEMS[id]
		for key in ["body", "food"]:
			var c: Color = d[key]
			for reserved in [PPConfig.HALO_ANCHOR, PPConfig.HALO_IN_ZONE, PPConfig.HALO_PARKED]:
				var dist := Vector3(c.r - reserved.r, c.g - reserved.g, c.b - reserved.b).length()
				check(dist > 0.25, "%s %s colour is not a halo colour" % [id, key])
		check(KitchenData.mirror_item(KitchenData.mirror_item(id)) == id, "mirror of the mirror of %s is itself" % id)
	# Recipes: per clutter level a recipe and its mirror image.
	var recipes := KitchenData.recipes()
	check(recipes.size() == 4, "four recipes")
	for r: Dictionary in recipes:
		_check_dish_shape(r)
	for k in [0, 2]:
		var t: Array = recipes[k]["steps"]
		var p: Array = recipes[k + 1]["steps"]
		for i in t.size():
			var st := KitchenData.spot(t[i])
			check(KitchenData.spot(p[i]) == Vector2i(4 - st.x, 1 - st.y), "%s step %d mirrors %s" % [recipes[k + 1]["name"], i + 1, recipes[k]["name"]])
	for id in recipes[0]["steps"]:
		check(not (recipes[1]["steps"] as Array).has(id), "the two easy recipes use different items (%s)" % id)
	# Mirrored items stand at similar distances, wherever they are in the scene.
	for id: String in KitchenData.ITEMS:
		var dt := EYE.distance_to((lab.by_id[id] as PantryItem).home.origin)
		var dp := EYE.distance_to((lab.by_id[KitchenData.mirror_item(id)] as PantryItem).home.origin)
		check(absf(dt - dp) < 0.35, "%s and its mirror are at similar distances (%.2f vs %.2f)" % [id, dt, dp])
	# Trials: every condition once, random order, shuffled steps, same seed = same plan.
	var orders := {}
	var first_items := {}
	for seed in range(1, 41):
		var plan := KitchenData.trial_plan(seed)
		var conds := []
		var names := {}
		for d: Dictionary in plan:
			conds.append("%s %s" % [d["technique"], d["clutter"]])
			names[d["name"]] = true
			_check_dish_shape(d)
		var sorted := conds.duplicate()
		sorted.sort()
		check(sorted == ["P easy", "P hard", "T easy", "T hard"], "seed %d: each condition once (%s)" % [seed, str(conds)])
		check(names.size() == 4, "seed %d: four different recipes" % seed)
		orders[str(conds)] = true
		first_items[plan[0]["steps"][0]] = true
	check(orders.size() >= 10, "trial orders vary between runs (%d different in 40)" % orders.size())
	check(first_items.size() >= 4, "step orders vary between runs")
	check(str(KitchenData.trial_plan(7)) == str(KitchenData.trial_plan(7)), "the same seed gives the same plan")
	# Tutorial: 2 temporary steps, then permanent steps that reuse an item.
	var tut := KitchenData.tutorial_plan()
	check(tut.size() == 2 and tut[0]["technique"] == "T" and tut[1]["technique"] == "P", "tutorial: temporary then permanent")
	check((tut[0]["steps"] as Array).size() == 2, "tutorial: two temporary steps")
	var tp: Array = tut[1]["steps"]
	check(tp.size() <= 3 and tp.slice(1).has(tp[0]), "tutorial: permanent part reuses an item")


func _check_dish_shape(d: Dictionary) -> void:
	var steps: Array = d["steps"]
	var used := {}
	for id in steps:
		used[id] = true
	var easy: bool = d["clutter"] == "easy"
	check(steps.size() == (8 if easy else 15), "%s has %d steps" % [d["name"], steps.size()])
	check(used.size() == (5 if easy else 10), "%s uses %d items" % [d["name"], used.size()])
	for i in steps.size() - 1:
		check(steps[i] != steps[i + 1], "%s never has the same item twice in a row" % d["name"])


func _blocked(from: Vector3, to: Vector3, boxes: Array, ignore: AABB = AABB()) -> bool:
	for b: AABB in boxes:
		if b == ignore:
			continue
		if b.grow(-0.002).intersects_segment(from, to):
			return true
	return false


func _board_box() -> AABB:
	return lab.board.world_box()


func _check_layout() -> void:
	var boxes: Array = []
	for piece: KitchenPiece in [lab.room, lab.island, lab.pantry, lab.counter]:
		boxes.append_array(piece.world_blockers())
	check(lab.items.size() == 10, "the scene's pantry holds 10 items (%d)" % lab.items.size())
	var ids := {}
	for it in lab.items:
		check(not ids.has(it.object_id), "each item appears once in the pantry (%s)" % it.object_id)
		ids[it.object_id] = true
	var pot := lab.pot.global_transform * lab.pot.local_bounds
	var board := _board_box()
	for it in lab.items:
		var c := it.home * it.bounds_center
		var d := EYE.distance_to(c)
		var size_deg := rad_to_deg(2.0 * atan(it.bounds_radius / d))
		check(size_deg < 7.0, "%s looks small (%.1f deg)" % [it.object_id, size_deg])
		check(d > 3.0 and d < 5.5, "%s is out of reach in the pantry (%.2f m)" % [it.object_id, d])
		var top := it.home * Vector3(0, it.height * 0.7, 0)
		check(not _blocked(EYE, top, boxes + [pot, board]), "%s is visible from the seat" % it.object_id)
		check(it.half_width < 0.15, "%s is narrower than its shelf spot" % it.object_id)
	var cc := lab.pot.world_bounds_center()
	check(EYE.distance_to(cc) > 1.6, "pot is out of reach")
	check(not _blocked(EYE, cc, boxes + [board]), "pot is visible from the seat")
	check(not _blocked(EYE, lab.board.global_position, boxes), "recipe board is visible from the seat")
	var to_seat := (EYE - lab.board.global_position).normalized()
	check(lab.board.global_transform.basis.z.normalized().dot(to_seat) > 0.8, "recipe board faces the seat")
	# Selection: only the item itself. A ray just past an item's edge selects nothing.
	var ray := pm.rays["right"] as RayPointer
	for it in lab.items:
		var c := it.world_bounds_center()
		var hit := ray.pick(EYE, (c - EYE).normalized())
		check(hit == it, "pointing at the middle of the %s selects it" % it.object_id)
		var edge := it.global_transform * Vector3(it.local_bounds.end.x + 0.025, it.bounds_center.y, it.bounds_center.z)
		check(ray.pick(EYE, (edge - EYE).normalized()) == null, "just beside the %s selects nothing" % it.object_id)
		# Inside the bounding box but off the item itself (an empty top corner) selects nothing.
		var b := it.local_bounds
		var corner := it.global_transform * Vector3(b.end.x - 0.004, b.end.y - 0.004, b.get_center().z)
		var corner_hit := ray.pick(EYE, (corner - EYE).normalized())
		var exact_box := it.object_id in ["pasta"] # a box fills its own corners
		check(corner_hit == null or exact_box, "the empty corner of the %s's box selects nothing" % it.object_id)
	# Picking cost: the exact-shape test runs only for items whose box the ray hits.
	var t0 := Time.get_ticks_usec()
	for k in 100:
		ray.pick(EYE, ((lab.by_id["onion"] as PantryItem).world_bounds_center() - EYE).normalized())
	var per_pick_ms := (Time.get_ticks_usec() - t0) / 100000.0
	print("  pick on an item: %.3f ms" % per_pick_ms)
	check(per_pick_ms < 2.0, "picking is cheap enough (%.3f ms)" % per_pick_ms)
	check(EYE.distance_to((lab.by_id["onion"] as PantryItem).home.origin) > 5.0, "the pantry is over 5 m away")
	# Every pour pose: steps are shuffled, so any item can meet any pour spot (both hands).
	for it in lab.items:
		for i in KitchenData.POURS.size():
			for mirror in [false, true]:
				var g := KitchenData.pour_pose(KitchenData.POURS[i], it.height, it.half_width, mirror)
				var side := (g * it.bounds_center).x * (-1.0 if mirror else 1.0)
				check(side > 0.05, "%s at pour %d: on the main hand's side of the pot" % [it.object_id, i + 1])
				check(g.basis.z.normalized().z > 0.6, "%s at pour %d: front turned to the seat" % [it.object_id, i + 1])
				var mouth := g * it.mouth_local()
				var tag := "%s at pour %d%s" % [it.object_id, i + 1, " (left-handed)" if mirror else ""]
				check(Vector2(mouth.x, mouth.z).length() < CookPot.CONTENT_R - 0.06, tag + ": mouth is over the pot")
				check(mouth.y > CookPot.RIM_Y + 0.03, tag + ": mouth is above the rim")
				var aabb := it.local_bounds
				var low := INF
				for k in 8:
					low = minf(low, (g * aabb.get_endpoint(k)).y)
				check(low > CookPot.RIM_Y - 0.005, tag + ": item clears the rim (low %.3f)" % low)
				check(g.basis.y.normalized().y < -0.3, tag + ": item tips downward")
				var world := lab.pot.global_transform * g * it.bounds_center
				check(not _blocked(EYE, world, boxes + [board]), tag + ": goal is visible from the seat")


func _ensure_pot() -> void:
	if pm.anchor_proxy() == null:
		lg.global_transform = Transform3D(Basis.IDENTITY, Vector3(-0.2, 1.0, -0.35))
		(pm.rays["left"] as RayPointer)._set_hover(lab.pot)
		pm._on_grab_started("left")


func _take(it: PantryItem, how := "ray") -> void:
	var parked := pm.proxy_for(it)
	if how == "touch":
		rg.global_transform = Transform3D(Basis.IDENTITY, parked.world_bounds_center())
		(pm.rays["right"] as RayPointer)._set_hover(null)
	else:
		# Pointing from low and close, clear of the parked copies' arc (so no touch grab).
		rg.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.25, 0.7, -0.1))
		(pm.rays["right"] as RayPointer)._set_hover(it)
	pm._on_grab_started("right")
	if how != "touch":
		check(pm.held_proxy("right") != null, "%s: pointing at it takes it at once" % it.object_id)
	var bp := pm.held_proxy("right")
	if bp != null and bp.state == Proxy.State.FLYING:
		await _wait(0.35)


func _pour(off := Transform3D.IDENTITY, inside := true) -> void:
	var ap := pm.anchor_proxy()
	var bp := pm.held_proxy("right")
	rg.global_transform = ap.global_transform * lab.goal * off * bp.grab_offset.affine_inverse()
	if inside:
		# In the outline: it pours in by itself, still in hand.
		await _wait(KitchenLab.AUTO_POUR_S + 0.1)
		check(lab.state == KitchenLab.State.POURING, "holding it in the outline pours it in without letting go")
		if lab.technique == "T":
			check(pm.held_proxy("right") == null, "temporary: the copy leaves the hand when it pours in")
			pm._on_grab_ended("right") # the trigger comes up later: nothing happens
			return
		check(pm.held_proxy("right") == bp, "permanent: the hand keeps the copy after it pours in")
		check(bp.spent and pm.driven_target() == null, "permanent: the kept copy no longer moves the real item")
		var it: PantryItem = bp.source
		# Move the copy out of the way while still holding it; the real item must not follow.
		var before := it.global_transform
		rg.global_transform = rg.global_transform.translated(Vector3(0.15, 0.1, 0.05))
		await process_frame
		await process_frame
		check(not lab.ghost.visible, "permanent: no outline for the used copy")
		pm._on_grab_ended("right")
		await process_frame
		check(bp.state == Proxy.State.PARKED and bp.spent, "permanent: the used copy parks where it is let go")
		check(lab.state == KitchenLab.State.POURING, "permanent: letting go of the used copy changes nothing")
		check(it.global_transform.origin.distance_to(before.origin) < 0.05 or lab._pour.get("item") == it,
			"permanent: the real item is left to the pour")
		return
	await process_frame
	await process_frame
	pm._on_grab_ended("right")
	await process_frame


## Cooks the current dish. Temporary: every item pointed at. Permanent: a parked copy is
## used whenever there is one (by touch on odd steps, by pointing on even ones).
var _clicks_checked := false


## Real trigger presses (HandInput.grab_started with a tracked aim): a press on nothing is an
## empty click with its miss angle; a press on the goldfish bowl panics the fish until the
## aim leaves the bowl; neither takes a copy.
func _check_clicks() -> void:
	var inp: HandInput = pm.hands["right"]
	var aim := main.get_node("XROrigin3D/RightAim") as Node3D
	var saved := aim.global_transform
	inp.simulate_tracking = true
	var before: int = lab.step_record["empty_clicks"]
	aim.global_transform = Transform3D(Basis.looking_at(Vector3(0.3, 1.0, 0.2)), Vector3(0.25, 0.9, 0.0))
	inp.grab_started.emit()
	check(lab.step_record["empty_clicks"] == before + 1, "a trigger press on nothing counts as an empty click")
	check((lab.step_record["empty_click_deg"] as Array).back() > 30.0, "the empty click keeps how far off the target it was")
	check(pm.held_proxy("right") == null, "an empty click takes nothing")
	inp.grab_ended.emit()
	var crit := main.get_node("Critters")
	var bowl: Vector4 = crit.fishbowl_sphere()
	var o := Vector3(0.25, 1.0, 0.0)
	aim.global_transform = Transform3D(Basis.looking_at(Vector3(bowl.x, bowl.y, bowl.z) - o), o)
	inp.grab_started.emit()
	check(lab._fish_panic and crit._panic, "pressing the trigger on the goldfish bowl panics the fish")
	check(lab.step_record["fish_clicks"] == 1 and lab.step_record["empty_clicks"] == before + 1,
		"a bowl press is counted as a fish click, not an empty click")
	check(pm.held_proxy("right") == null, "the bowl gives no copy")
	inp.grab_ended.emit()
	await process_frame
	check(crit._panic, "the fish keeps panicking while the bowl is aimed at")
	aim.global_transform = saved
	inp.simulate_tracking = false
	await process_frame
	check(not crit._panic, "the fish calms once the aim leaves the bowl")
	inp.simulate_tracking = true
	aim.global_transform = Transform3D(Basis.looking_at(Vector3(0.3, 1.0, 0.2)), Vector3(0.25, 0.9, 0.0))
	await process_frame
	check(not crit._panic, "the fish stays calm when the aim is elsewhere")
	print("  click checks ran")
	inp.simulate_tracking = false
	aim.global_transform = saved
	check(lab.step_record.has("shelf_distance_m") and float(lab.step_record["shelf_distance_m"]) > 5.0,
		"the step logs the distance to its target (%s m)" % str(lab.step_record.get("shelf_distance_m")))


func _cook(d: Dictionary) -> void:
	var steps: Array = d["steps"]
	var perm: bool = d["technique"] == "P"
	_ensure_pot()
	for i in steps.size():
		var it := lab.target
		check(it.object_id == steps[i], "%s step %d targets %s" % [d["name"], i + 1, steps[i]])
		if not _clicks_checked:
			_clicks_checked = true
			await _check_clicks()
		var parked := pm.proxy_for(it)
		var reuse := steps.slice(0, i).has(steps[i])
		if perm:
			check((parked != null) == reuse, "%s step %d: a parked copy exists only for a reused item" % [d["name"], i + 1])
			if reuse:
				check(lab._hint().contains("floating copy"), "%s step %d: hint mentions the floating copy" % [d["name"], i + 1])
		else:
			check(parked == null, "%s step %d: no copy left from before" % [d["name"], i + 1])
		check(not lab.ghost.visible, "%s step %d: no outline before the item is in hand" % [d["name"], i + 1])
		await _take(it, "touch" if perm and reuse and i % 2 == 1 else "ray")
		await process_frame
		await process_frame
		check(pm.driven_target() == it, "%s step %d: the mini copy moves the real item" % [d["name"], i + 1])
		check(lab.ghost.visible, "%s step %d: outline shows once the right item is held" % [d["name"], i + 1])
		await _pour(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(5.0)), Vector3(0.004, 0, 0)))
		check(lab.state == KitchenLab.State.POURING, "%s step %d: holding it in the outline adds it" % [d["name"], i + 1])
		check(lab.board_marks[i].text == "✓", "%s step %d: ticked on the board" % [d["name"], i + 1])
		if perm:
			# A person parks each copy somewhere of its own; spread them on an arc.
			var slots := {"pasta": 0, "lemon": 1, "onion": 2, "basil": 3, "salt": 4, "cheese": 5, "olive_oil": 6,
				"pepper": 7, "tomato": 8, "chicken": 9}
			var a := -1.2 + 0.27 * int(slots[it.object_id])
			var pp := pm.proxy_for(it)
			if pp != null and pp.state == Proxy.State.PARKED:
				pp.global_position = Vector3(sin(a) * 0.55, 0.95 + 0.12 * (int(slots[it.object_id]) % 2), -cos(a) * 0.55)
		if perm and i == 0:
			pm._on_grab_ended("left")
			check(pm.anchor_proxy() != null and pm.anchor_proxy().state == Proxy.State.PARKED, "permanent: the pot copy parks")
		await _wait(KitchenLab.POUR_TIME_S + 0.1)
	check(lab.state == KitchenLab.State.SERVED, "%s is served" % d["name"])


## Cooks every dish of the current run; checks far selections per dish. `extra_first`
## counts selections the caller already made on the first dish (wrong item, miss).
func _run_dishes(extra_first: int) -> void:
	var dishes := lab.dishes
	for k in dishes.size():
		var d: Dictionary = dishes[k]
		if k > 0:
			check(lab.state == KitchenLab.State.BRIEF and lab.dish_index == k, "%s: briefing for dish %d" % [lab.run_kind, k + 1])
			check(pm.proxies.is_empty(), "copies are cleared between dishes")
			lab.confirm()
		check(pm.mode == d["technique"], "%s dish %d uses %s copies" % [lab.run_kind, k + 1, d["technique"]])
		await _cook(d)
		var s: Dictionary = lab.part_summaries[k]
		var n: int = (d["steps"] as Array).size()
		var uniq := {}
		for id in d["steps"]:
			uniq[id] = true
		var expect := 1 + (n if d["technique"] == "T" else uniq.size()) + (extra_first if k == 0 else 0)
		check(int(s["far_selections"]) == expect, "%s: far selections %d (expected %d)" % [d["name"], s["far_selections"], expect])
		if d["technique"] == "P":
			check(int(s["touch_grabs"]) + int(s["parked_ray_grabs"]) == n - uniq.size(), "%s: every reuse came from a parked copy" % d["name"])
		await _wait(KitchenLab.SERVED_PAUSE_S + 0.2)
		if lab.run_kind == "trial":
			check(lab.state == KitchenLab.State.SURVEY and lab.survey.visible, "trial dish %d: questions in the headset" % (k + 1))
			check(lab.target_candidates().is_empty(), "nothing on the shelf can be picked during the questions")
			await _answer_survey(k)
	if lab.run_kind == "trial":
		check(lab.state == KitchenLab.State.SURVEY and lab.survey.questions == KitchenSurvey.END_QUESTIONS,
			"trial: preference questions after the last dish")
		await _answer_survey(10)
	await _wait(KitchenLab.RETURN_S)
	check(lab.state == KitchenLab.State.FINISHED, "%s: finished card" % lab.run_kind)
	check(lab._plates.size() == dishes.size(), "%s: a plate per dish on the counter" % lab.run_kind)
	var stamped := 0
	for t in lab.counter._tickets:
		stamped += 1 if t.get_child_count() > 3 else 0
	check(stamped == dishes.size(), "%s: every ticket is stamped served (%d)" % [lab.run_kind, stamped])
	var data = JSON.parse_string(FileAccess.get_file_as_string(lab.logger.path))
	check(data is Dictionary and data["kind"] == lab.run_kind and data["parts"].size() == dishes.size(),
		"%s log has %d dishes (%s)" % [lab.run_kind, dishes.size(), lab.logger.path])
	# Every promised measure is in each step record and in the steps table.
	var total_steps := 0
	if data is Dictionary:
		for part: Dictionary in data["parts"]:
			for st: Dictionary in part["steps"]:
				total_steps += 1
				for key in ["time_s", "selected_s", "manip_s", "first_hover_s", "target_path", "far_selections",
						"wrong_grabs", "empty_clicks", "wrong_hand", "misses", "pos_error_mm", "angle_error_deg",
						"shelf_distance_m", "target_span_deg", "fps_mean", "tracking_lost_s", "copies_standing"]:
					if not st.has(key):
						check(false, "%s log step lacks %s" % [lab.run_kind, key])
				if st["target_path"] == "":
					check(false, "%s log step %s has no target path" % [lab.run_kind, st["step"]])
			check(part.has("summary") and part["summary"].has("empty_clicks"), "%s part has a summary" % lab.run_kind)
	var base: String = lab.logger.path.trim_suffix(".json")
	var csv := FileAccess.get_file_as_string(base + "_steps.csv").strip_edges().split("\n")
	check(csv.size() == total_steps + 1 and csv[0].begins_with("run,position"),
		"%s steps table has a header and %d rows (%d lines)" % [lab.run_kind, total_steps, csv.size()])
	var poses := FileAccess.get_file_as_string(base + "_poses.csv").strip_edges().split("\n")
	check(poses.size() > 10 and poses[1].contains(",head,"), "%s pose stream is written (%d lines)" % [lab.run_kind, poses.size()])


## Answers every question on the survey panel (option picked from `k`), once going back.
func _answer_survey(k: int) -> void:
	var sv := lab.survey
	var n := sv.questions.size()
	# A ray through an option's tile picks it, and the trigger answers.
	var labels: Array = sv.questions[0]["labels"]
	var pick_i := k % labels.size()
	var p := sv.global_transform * Vector3(KitchenSurvey.tile_x(pick_i, labels.size()), KitchenSurvey.TILE_Y, 0)
	var o := sv.global_transform * Vector3(0, 0, 1.0)
	check(sv.pick(o, (p - o).normalized())[0] == pick_i, "a ray at option %d picks it" % (pick_i + 1))
	check(sv.pick(o, (sv.global_transform * Vector3(0, 0.4, 0) - o).normalized())[0] == -1, "a ray off the panel picks nothing")
	for i in n:
		var count: int = (sv.questions[i]["labels"] as Array).size()
		if i == 1 and k == 0:
			sv.back()
			await process_frame
			check(sv.index == 0 and sv._tile_mats[k % count].albedo_color == KitchenSurvey.C_CHOSEN, "back shows the earlier answer marked")
			sv.choose(k % count)
			await _wait(KitchenSurvey.ADVANCE_S + 0.1)
		check(sv.index == i, "survey shows question %d (%d)" % [i + 1, sv.index + 1])
		sv.choose((k + i) % count)
		await _wait(KitchenSurvey.ADVANCE_S + 0.1)
	var data = JSON.parse_string(FileAccess.get_file_as_string(lab.logger.path))
	if k < 10:
		var part: Dictionary = data["parts"][k]
		check(part.has("survey") and part["survey"].size() == 6, "dish %d answers are in the log" % (k + 1))
		if k == 0:
			check(int(part["survey"]["mental"]["changes"]) == 1, "a changed answer is counted")
	else:
		check(data.has("preferences") and data["preferences"].size() == 3, "preferences are in the log")
		var csv := FileAccess.get_file_as_string(lab.logger.path.trim_suffix(".json") + "_survey.csv").strip_edges().split("\n")
		check(csv.size() == 1 + 4 * 6 + 3 and csv[0].begins_with("run,position"), "survey table has %d lines" % csv.size())


func _play() -> void:
	check(lab.state == KitchenLab.State.MENU, "starts at the menu")
	check(not pm.active, "no grabbing on the menu")
	check(lab.card.label.text.contains("Tutorial") and lab.card.label.text.contains("Trial"), "menu offers tutorial and trial")
	# Chef Ratatouille beside the board, facing the seat, clear of the shelf and pot sightlines.
	var chef := lab.chef
	check(chef != null and chef.global_position.distance_to(lab.board.global_position * Vector3(1, 0, 1)) < 1.0, "the chef rat stands by the board")
	check((chef.global_basis.z * Vector3(1, 0, 1)).normalized().dot((-chef.global_position * Vector3(1, 0, 1)).normalized()) > 0.95, "the chef faces the seat")
	var head := Vector3(0, 1.2, 0)
	var chef_box := AABB(chef.global_position - Vector3(0.25, 0, 0.25), Vector3(0.5, 1.0, 0.5))
	for it in lab.items:
		check(not _blocked(head, it.home.origin, [chef_box]), "the chef does not hide the %s" % it.object_id)
	check(not _blocked(head, lab.pot.global_position, [chef_box]), "the chef does not hide the pot")
	check(chef.say_for("served") != "" and chef.bubble_text() != "", "the chef talks in a bubble")
	for it in lab.items:
		check(it.task_halo.a == 0.0, "%s has no highlight" % it.object_id)

	# --- Tutorial (A on the menu) ---
	lab.confirm()
	check(lab.run_kind == "tutorial" and lab.state == KitchenLab.State.BRIEF and lab.technique == "T", "A -> tutorial, temporary first")
	check(lab.counter._tickets.size() == 2, "an order ticket per tutorial dish")
	check(lab.card.label.text.split("\n").size() <= 16, "tutorial card is short")
	lab.confirm()
	check(lab.state == KitchenLab.State.STEP and lab.step_index == 0 and pm.active, "briefing -> first step")
	for it in lab.items:
		check(it.task_halo.a == 0.0, "%s is not highlighted during a step" % it.object_id)
	check(lab.pot.task_halo.a == 0.0, "the pot is not highlighted during a step")
	# Wrong item first: message names both, no outline, then a miss.
	_ensure_pot()
	check(lab._hint().contains("Find the"), "hint names the item without saying where it is")
	var wrong: PantryItem = lab.by_id["lemon"] if lab.target.object_id != "lemon" else lab.by_id["salt"]
	await _take(wrong)
	await process_frame
	await process_frame
	check(lab._hint().begins_with("That's the %s" % wrong.display_name.to_lower()), "hint names a wrong item: " + lab._hint())
	check(not lab.ghost.visible, "no outline while the wrong item is held")
	pm._on_grab_ended("right")
	await _wait(0.8)
	check(wrong.global_transform.is_equal_approx(wrong.home), "a let-go item floats back to the shelf")
	check(pm.proxy_for(wrong) == null, "temporary: a let-go copy vanishes")
	await _take(lab.target)
	await _pour(Transform3D(Basis(Vector3.RIGHT, 0.9), Vector3(0.1, 0.1, 0)), false)
	check(lab.state == KitchenLab.State.STEP and lab.step_index == 0, "a miss does not add the item")
	check(int(lab.step_record["misses"]) == 1 and int(lab.step_record["wrong_grabs"]) == 1, "miss and wrong grab are counted")
	await _run_dishes(2)
	var tut_log := lab.logger.path
	lab.confirm()
	check(lab.state == KitchenLab.State.MENU and lab._plates.is_empty(), "A after the tutorial returns to the menu")

	# --- Trial (B on the menu) with a fixed seed ---
	lab.start_trial(1234)
	check(lab.run_kind == "trial" and lab.state == KitchenLab.State.BRIEF and lab.dishes.size() == 4, "B -> trial of four dishes")
	check(lab.logger.path != tut_log, "the trial gets its own log file")
	check(str(lab.dishes) == str(KitchenData.trial_plan(1234)), "the trial follows the plan for its seed")
	lab.confirm()
	await _run_dishes(0)
	var data = JSON.parse_string(FileAccess.get_file_as_string(lab.logger.path))
	check(data is Dictionary and int(data["seed"]) == 1234 and data["order"].size() == 4, "trial log stores the seed and order")
	check(lab.card.label.text.split("\n").size() <= 6, "end card is short")
	lab.confirm()
	check(lab.state == KitchenLab.State.MENU and lab._plates.is_empty(), "A returns to the menu")
