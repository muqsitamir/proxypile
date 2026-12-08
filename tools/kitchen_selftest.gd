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
	var dishes := KitchenData.dishes()
	check(dishes.size() == 4, "four dishes")
	var order := []
	for d: Dictionary in dishes:
		order.append("%s %s" % [d["technique"], d["clutter"]])
	check(order == ["T easy", "T hard", "P easy", "P hard"], "dish order is T easy, T hard, P easy, P hard (%s)" % str(order))
	for d: Dictionary in dishes:
		var steps: Array = d["steps"]
		var used := {}
		for id in steps:
			used[id] = true
		var easy: bool = d["clutter"] == "easy"
		check(steps.size() == (8 if easy else 15), "%s has %d steps" % [d["name"], steps.size()])
		check(used.size() == (5 if easy else 10), "%s uses %d items" % [d["name"], used.size()])
		check(steps.size() <= KitchenData.POURS.size(), "%s has a pour spot per step" % d["name"])
		for i in steps.size() - 1:
			check(steps[i] != steps[i + 1], "%s never repeats an item twice in a row" % d["name"])
	# The permanent dishes mirror the temporary ones, so both face the same distances.
	for k in 2:
		var t: Array = dishes[k]["steps"]
		var p: Array = dishes[k + 2]["steps"]
		for i in t.size():
			var st := KitchenData.spot(t[i])
			var sp := KitchenData.spot(p[i])
			check(sp == Vector2i(4 - st.x, 1 - st.y), "P step %d mirrors T step %d" % [i + 1, i + 1])
			var dt := EYE.distance_to(KitchenRoom.item_home(st.x, st.y))
			var dp := EYE.distance_to(KitchenRoom.item_home(sp.x, sp.y))
			check(absf(dt - dp) < 0.35, "mirrored steps are at similar distances (%.2f vs %.2f)" % [dt, dp])
	# Easy dishes of T and P use different items, so P easy does not reuse what T easy taught.
	var te: Array = dishes[0]["steps"]
	var pe: Array = dishes[2]["steps"]
	for id in te:
		check(not pe.has(id), "easy dishes use different items (%s)" % id)


func _blocked(from: Vector3, to: Vector3, boxes: Array, ignore: AABB = AABB()) -> bool:
	for b: AABB in boxes:
		if b == ignore:
			continue
		if b.grow(-0.002).intersects_segment(from, to):
			return true
	return false


func _board_box() -> AABB:
	var p := KitchenRoom.BOARD_POS
	var s := KitchenRoom.BOARD_SIZE
	var yaw := atan2(-p.x, -p.z)
	var b := Basis(Vector3.UP, yaw)
	var box := AABB(p + b * Vector3(-s.x / 2 - 0.04, -s.y / 2 - 0.05, -0.02), Vector3.ZERO)
	box = box.expand(p + b * Vector3(s.x / 2 + 0.04, s.y / 2 + 0.05, 0.02))
	box = box.expand(p + b * Vector3(-s.x / 2 - 0.04, s.y / 2 + 0.05, 0.02))
	return box.expand(p + b * Vector3(s.x / 2 + 0.04, -s.y / 2 - 0.05, -0.02))


func _check_layout() -> void:
	var boxes: Array = lab.room.blockers.duplicate()
	var pot := lab.pot.global_transform * lab.pot.local_bounds
	var board := _board_box()
	for it in lab.items:
		var c := it.home * it.bounds_center
		var d := EYE.distance_to(c)
		var size_deg := rad_to_deg(2.0 * atan(it.bounds_radius / d))
		check(size_deg < 7.0, "%s looks small (%.1f deg)" % [it.object_id, size_deg])
		check(d > 3.0 and d < 4.5, "%s is out of reach in the pantry (%.2f m)" % [it.object_id, d])
		var top := it.home * Vector3(0, it.height * 0.7, 0)
		check(not _blocked(EYE, top, boxes + [pot, board]), "%s is visible from the seat" % it.object_id)
		check(it.half_width < 0.15, "%s is narrower than its shelf spot" % it.object_id)
	var cc := lab.pot.world_bounds_center()
	check(EYE.distance_to(cc) > 1.6, "pot is out of reach")
	check(not _blocked(EYE, cc, boxes + [board]), "pot is visible from the seat")
	check(not _blocked(EYE, KitchenRoom.BOARD_POS, boxes), "recipe board is visible from the seat")
	# Every pour pose: mouth over the pot, item clear of the rim, goal visible.
	for d: Dictionary in KitchenData.dishes():
		var steps: Array = d["steps"]
		for i in steps.size():
			var it: PantryItem = lab.by_id[steps[i]]
			var g := KitchenData.pour_pose(KitchenData.POURS[i], it.height, it.half_width, d["mirror"])
			var mouth := g * it.mouth_local()
			var tag := "%s pour %d (%s)" % [d["name"], i + 1, it.object_id]
			check(Vector2(mouth.x, mouth.z).length() < CookPot.CONTENT_R - 0.06, tag + ": mouth is over the pot")
			check(mouth.y > CookPot.RIM_Y + 0.03, tag + ": mouth is above the rim")
			# Lowest corner of the item's box stays above the rim.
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
		rg.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.2, 1.0, -0.35))
		(pm.rays["right"] as RayPointer)._set_hover(it)
	pm._on_grab_started("right")
	var bp := pm.held_proxy("right")
	if bp != null and bp.state == Proxy.State.FLYING:
		await _wait(0.35)


func _pour(off := Transform3D.IDENTITY) -> void:
	var ap := pm.anchor_proxy()
	var bp := pm.held_proxy("right")
	rg.global_transform = ap.global_transform * lab.goal * off * bp.grab_offset.affine_inverse()
	await process_frame
	await process_frame
	pm._on_grab_ended("right")
	await process_frame


## Cooks the current dish. Temporary: every item pointed at. Permanent: a parked copy is
## used whenever there is one (by touch on odd steps, by pointing on even ones).
func _cook(d: Dictionary) -> void:
	var steps: Array = d["steps"]
	var perm: bool = d["technique"] == "P"
	_ensure_pot()
	for i in steps.size():
		var it := lab.target
		check(it.object_id == steps[i], "%s step %d targets %s" % [d["name"], i + 1, steps[i]])
		var parked := pm.proxy_for(it)
		var reuse := steps.slice(0, i).has(steps[i])
		if perm:
			check((parked != null) == reuse, "%s step %d: a parked copy exists only for a reused item" % [d["name"], i + 1])
			if reuse:
				check(lab._hint().contains("floating near you"), "%s step %d: hint mentions the floating copy" % [d["name"], i + 1])
		else:
			check(parked == null, "%s step %d: no copy left from before" % [d["name"], i + 1])
		check(not lab.ghost.visible, "%s step %d: no outline before the item is in hand" % [d["name"], i + 1])
		await _take(it, "touch" if perm and reuse and i % 2 == 1 else "ray")
		await process_frame
		await process_frame
		check(pm.driven_target() == it, "%s step %d: the mini copy moves the real item" % [d["name"], i + 1])
		check(lab.ghost.visible, "%s step %d: outline shows once the right item is held" % [d["name"], i + 1])
		await _pour(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(5.0)), Vector3(0.004, 0, 0)))
		check(lab.state == KitchenLab.State.POURING, "%s step %d: letting go in the outline adds it" % [d["name"], i + 1])
		check(lab.board_marks[i].text == "✓", "%s step %d: ticked on the board" % [d["name"], i + 1])
		if perm and i == 0:
			pm._on_grab_ended("left")
			check(pm.anchor_proxy() != null and pm.anchor_proxy().state == Proxy.State.PARKED, "permanent: the pot copy parks")
		await _wait(KitchenLab.POUR_TIME_S + 0.1)
	check(lab.state == KitchenLab.State.SERVED, "%s is served" % d["name"])


func _play() -> void:
	check(lab.state == KitchenLab.State.INTRO, "starts at the intro card")
	check(not pm.active, "no grabbing on the intro card")
	for it in lab.items:
		check(it.task_halo.a == 0.0, "%s has no highlight" % it.object_id)
	lab.confirm()
	check(lab.state == KitchenLab.State.BRIEF and lab.technique == "T", "intro -> temporary briefing")
	lab.confirm()
	check(lab.state == KitchenLab.State.STEP and lab.step_index == 0 and pm.active, "briefing -> first step")
	check(pm.mode == "T", "first dish uses temporary copies")
	for it in lab.items:
		check(it.task_halo.a == 0.0, "%s is not highlighted during a step" % it.object_id)
	check(lab.pot.task_halo.a == 0.0, "the pot is not highlighted during a step")

	# Wrong item first: message names both, no outline, then a miss.
	_ensure_pot()
	check(lab._hint().contains("Find the"), "hint names the item without saying where it is")
	var wrong: PantryItem = lab.by_id["paprika"] if lab.target.object_id != "paprika" else lab.by_id["salt"]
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
	await _pour(Transform3D(Basis(Vector3.RIGHT, 0.9), Vector3(0.1, 0.1, 0)))
	check(lab.state == KitchenLab.State.STEP and lab.step_index == 0, "a miss does not add the item")
	check(int(lab.step_record["misses"]) == 1 and int(lab.step_record["wrong_grabs"]) == 1, "miss and wrong grab are counted")

	var dishes := lab.dishes
	for k in dishes.size():
		var d: Dictionary = dishes[k]
		if k > 0:
			check(lab.state == KitchenLab.State.BRIEF and lab.dish_index == k, "briefing for dish %d" % (k + 1))
			check(pm.proxies.is_empty(), "copies are cleared between dishes")
			lab.confirm()
			check(pm.mode == d["technique"], "dish %d uses %s copies" % [k + 1, d["technique"]])
		await _cook(d)
		var s: Dictionary = lab.part_summaries[k]
		var n: int = (d["steps"] as Array).size()
		var uniq := {}
		for id in d["steps"]:
			uniq[id] = true
		if d["technique"] == "T":
			# Pot once, plus every step (dish 1 also the wrong item and the missed pour).
			var expect := 1 + n + (2 if k == 0 else 0)
			check(int(s["far_selections"]) == expect, "%s: far selections %d (expected %d)" % [d["name"], s["far_selections"], expect])
		else:
			var expect := 1 + uniq.size()
			check(int(s["far_selections"]) == expect, "%s: far selections %d (expected %d)" % [d["name"], s["far_selections"], expect])
			check(int(s["touch_grabs"]) + int(s["parked_ray_grabs"]) == n - uniq.size(), "%s: every reuse came from a parked copy" % d["name"])
		await _wait(KitchenLab.SERVED_PAUSE_S + 0.2)
	await _wait(KitchenLab.RETURN_S)
	for it in lab.items:
		check(it.global_transform.is_equal_approx(it.home), "at the end, %s is back on the shelf" % it.object_id)
	check(lab.state == KitchenLab.State.FINISHED, "finished card after four dishes")
	check(lab._plates.size() == 4, "four plates on the serving counter")
	check(FileAccess.file_exists(lab.logger.path), "pilot log written to %s" % lab.logger.path)
	var data = JSON.parse_string(FileAccess.get_file_as_string(lab.logger.path))
	check(data is Dictionary and data["parts"].size() == 4 and data["parts"][1]["steps"].size() == 15, "log has 4 dishes")
	lab.confirm()
	check(lab.state == KitchenLab.State.INTRO and lab._plates.is_empty(), "A restarts from the intro")
