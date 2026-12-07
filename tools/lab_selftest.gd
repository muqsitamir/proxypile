extends SceneTree
## Headless self-test for the potion-lab pilot (scenes/potion_lab.tscn).
## Run: Godot --headless --path . --xr-mode off --script res://tools/lab_selftest.gd
##
## Checks the layout (sightlines, bottle sizes, pour poses), then plays both recipes with
## simulated hands: temporary copies (cauldron held throughout, every bottle pointed at)
## and permanent copies (cauldron parked, reused bottles grabbed from the air).

const EYE := Vector3(0, 1.2, 0)

var failures := 0
var main: Node3D
var lab: PotionLab
var pm: ProxyManager
var lg: XRController3D
var rg: XRController3D


func _initialize() -> void:
	main = load("res://scenes/potion_lab.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	lab = main.lab
	pm = main.proxies
	lg = main.get_node("XROrigin3D/LeftGrip")
	rg = main.get_node("XROrigin3D/RightGrip")
	_check_data()
	_check_layout()
	await _play()
	print("LAB SELFTEST %s (%d failures)" % ["PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func check(cond: bool, what: String) -> void:
	if not cond:
		failures += 1
		print("  FAIL: " + what)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check_data() -> void:
	var ids := {}
	for d: Dictionary in PotionData.INGREDIENTS:
		check(not ids.has(d["id"]), "ingredient ids are unique (%s)" % d["id"])
		ids[d["id"]] = true
		check(PotionData.KINDS.has(d["kind"]), "%s has a known bottle kind" % d["id"])
		var c: Color = d["liquid"]
		for reserved in [PPConfig.HALO_ANCHOR, PPConfig.HALO_TARGET, PPConfig.HALO_IN_ZONE, PPConfig.HALO_PARKED]:
			var dist := Vector3(c.r - reserved.r, c.g - reserved.g, c.b - reserved.b).length()
			check(dist > 0.25, "%s liquid is not a halo colour" % d["id"])
	for tech in PotionData.ORDER:
		var steps: Array = PotionData.RECIPES[tech]["steps"]
		check(steps.size() == PotionData.POURS.size(), "%s recipe has one pour spot per step" % tech)
		for id in steps:
			check(ids.has(id), "%s recipe ingredient %s exists" % [tech, id])
		# Same reuse structure in both parts: A B A C B.
		check(steps[2] == steps[0] and steps[4] == steps[1] and steps[3] != steps[0] and steps[3] != steps[1]
			and steps[0] != steps[1], "%s recipe reuses bottles as A B A C B" % tech)
	var t: Array = PotionData.RECIPES["T"]["steps"]
	var p: Array = PotionData.RECIPES["P"]["steps"]
	for id in t:
		check(not p.has(id), "the two recipes use different bottles (%s)" % id)


func _blocked(from: Vector3, to: Vector3, boxes: Array, ignore: AABB = AABB()) -> bool:
	for b: AABB in boxes:
		if b == ignore:
			continue
		if b.grow(-0.002).intersects_segment(from, to):
			return true
	return false


func _check_layout() -> void:
	var boxes: Array = lab.room.blockers.duplicate()
	var pot := lab.cauldron.global_transform * lab.cauldron.local_bounds
	for ing in lab.ingredients:
		var c := ing.home * ing.bounds_center
		var d := EYE.distance_to(c)
		var size_deg := rad_to_deg(2.0 * atan(ing.bounds_radius / d))
		check(size_deg < 8.0, "%s looks small (%.1f deg) so selecting it is hard" % [ing.object_id, size_deg])
		check(d > 3.0 and d < 4.5, "%s is out of reach in the cabinet (%.2f m)" % [ing.object_id, d])
		# Sightline to the bottle's upper half, not through any furniture or the cauldron.
		var top := ing.home * Vector3(0, ing.height * 0.7, 0)
		check(not _blocked(EYE, top, boxes + [pot]), "%s is visible from the seat" % ing.object_id)
	var cc := lab.cauldron.world_bounds_center()
	check(EYE.distance_to(cc) > 1.6, "cauldron is out of reach")
	check(not _blocked(EYE, cc, boxes), "cauldron is visible from the seat")
	check(not _blocked(EYE, LabRoom.SCROLL_POS, boxes), "recipe scroll is visible from the seat")
	# Every pour pose: mouth over the brew, bottle base above the rim, ghost visible.
	for tech in PotionData.ORDER:
		var recipe: Dictionary = PotionData.RECIPES[tech]
		for i in PotionData.POURS.size():
			var ing: Ingredient = lab.by_id[recipe["steps"][i]]
			var g := PotionData.pour_pose(PotionData.POURS[i], ing.height, recipe["mirror"])
			var mouth := g * ing.mouth_local()
			check(Vector2(mouth.x, mouth.z).length() < Cauldron.LIQUID_R - 0.06, "%s pour %d: mouth is over the brew" % [tech, i + 1])
			check(mouth.y > Cauldron.RIM_Y + 0.03, "%s pour %d: mouth is above the rim" % [tech, i + 1])
			check(g.origin.y > Cauldron.RIM_Y + 0.08, "%s pour %d: bottle base is clear of the rim" % [tech, i + 1])
			var axis := g.basis.y.normalized()
			check(axis.y < -0.3, "%s pour %d: bottle tips downward" % [tech, i + 1])
			var world := lab.cauldron.global_transform * g * ing.bounds_center
			check(not _blocked(EYE, world, boxes), "%s pour %d: goal is visible from the seat" % [tech, i + 1])


## Left hand takes the cauldron copy if there is none.
func _ensure_cauldron() -> void:
	if pm.anchor_proxy() == null:
		lg.global_transform = Transform3D(Basis.IDENTITY, Vector3(-0.2, 1.0, -0.35))
		(pm.rays["left"] as RayPointer)._set_hover(lab.cauldron)
		pm._on_grab_started("left")


## Right hand takes the target: by touching its parked copy, by pointing at the real bottle,
## or (wrong) by pointing at another bottle.
func _take(ing: Ingredient, how := "ray") -> void:
	var parked := pm.proxy_for(ing)
	if how == "touch":
		rg.global_transform = Transform3D(Basis.IDENTITY, parked.world_bounds_center())
		(pm.rays["right"] as RayPointer)._set_hover(null)
	else:
		rg.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.2, 1.0, -0.35))
		(pm.rays["right"] as RayPointer)._set_hover(ing)
	pm._on_grab_started("right")
	var bp := pm.held_proxy("right")
	if bp != null and bp.state == Proxy.State.FLYING:
		await _wait(0.35)


## Moves the held mini bottle to the goal on the mini cauldron (offset by `off`) and lets go.
func _pour(off := Transform3D.IDENTITY) -> void:
	var ap := pm.anchor_proxy()
	var bp := pm.held_proxy("right")
	rg.global_transform = ap.global_transform * lab.goal * off * bp.grab_offset.affine_inverse()
	await process_frame
	await process_frame
	pm._on_grab_ended("right")
	await process_frame


func _play() -> void:
	check(lab.state == PotionLab.State.INTRO, "starts at the intro card")
	check(not pm.active, "no grabbing on the intro card")
	lab.confirm()
	check(lab.state == PotionLab.State.BRIEF and lab.technique == "T", "intro -> temporary briefing")
	lab.confirm()
	check(lab.state == PotionLab.State.STEP and lab.step_index == 0 and pm.active, "briefing -> first pour")
	check(pm.mode == "T", "first potion uses temporary copies")

	# --- Temporary: the cauldron stays in the left hand; every bottle is pointed at. ---
	_ensure_cauldron()
	check(lab._hint().contains("RIGHT hand"), "hint asks for the bottle once the cauldron copy is held")
	# A wrong bottle first.
	var wrong: Ingredient = lab.by_id["coal_tar"]
	await _take(wrong)
	await process_frame
	check(lab._hint().begins_with("That is Coal Tar"), "hint names a wrong bottle")
	check(wrong.global_transform.origin.distance_to(wrong.home.origin) > 0.5, "the held wrong bottle leaves the cabinet")
	pm._on_grab_ended("right")
	await _wait(0.8)
	check(wrong.global_transform.is_equal_approx(wrong.home), "a let-go bottle floats back home")
	check(pm.proxy_for(wrong) == null, "temporary: a let-go copy vanishes")
	# A miss: let go well outside the outline.
	await _take(lab.target)
	await _pour(Transform3D(Basis(Vector3.RIGHT, 0.9), Vector3(0.1, 0.1, 0)))
	check(lab.state == PotionLab.State.STEP and lab.step_index == 0, "a miss does not pour")
	check(int(lab.step_record["misses"]) == 1, "a miss is counted")
	var brews: Array[Color] = []
	for i in 5:
		var ing := lab.target
		check(pm.proxy_for(ing) == null, "temporary step %d: no copy of the bottle left from before" % (i + 1))
		await _take(ing)
		check(pm.driven_target() == ing, "temporary step %d: holding the mini bottle moves the real one" % (i + 1))
		await _pour(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(5.0)), Vector3(0.004, 0, 0)))
		check(lab.state == PotionLab.State.POURING, "temporary step %d: letting go in the outline pours" % (i + 1))
		await _wait(PotionLab.POUR_TIME_S + 0.1)
		brews.append(lab.cauldron.brew_color)
		if i < 4:
			check(lab.state == PotionLab.State.STEP and lab.step_index == i + 1, "temporary step %d: next step starts" % (i + 1))
	await _wait(PotionLab.RETURN_S + 0.1)
	for ing in lab.ingredients:
		check(ing.global_transform.is_equal_approx(ing.home), "after potion 1, %s is home" % ing.object_id)
	check(brews[0] != Cauldron.START_BREW and brews[1] != brews[0], "each pour changes the brew colour")
	check(lab.state == PotionLab.State.BREWED, "five pours brew the potion")
	var t_sum: Dictionary = lab.part_summaries[0]
	# Cauldron once (held throughout), the wrong bottle, the missed pour, then all 5 pours.
	check(int(t_sum["far_selections"]) == 8, "temporary: every bottle use needs pointing (got %d)" % t_sum["far_selections"])
	await _wait(PotionLab.BREWED_PAUSE_S + 0.2)
	check(lab.state == PotionLab.State.BRIEF and lab.technique == "P", "then the permanent briefing")
	check(pm.proxies.is_empty(), "copies are cleared between potions")
	lab.confirm()
	check(pm.mode == "P", "second potion uses permanent copies")

	# --- Permanent: park the cauldron after step 1; grab reused bottles from the air. ---
	_ensure_cauldron()
	for i in 5:
		var ing := lab.target
		var parked := pm.proxy_for(ing)
		var reuse := i == 2 or i == 4
		check((parked != null) == reuse, "permanent step %d: a parked copy exists only for a reused bottle" % (i + 1))
		if reuse:
			check(lab._hint().contains("floating near you"), "permanent step %d: hint points to the floating copy" % (i + 1))
			check(parked.state == Proxy.State.PARKED, "permanent step %d: the copy waited in the air" % (i + 1))
		# Step 3 by touch, step 5 by pointing at the real bottle (the copy flies back).
		await _take(ing, "touch" if i == 2 else "ray")
		check(pm.held_proxy("right") != null and pm.held_proxy("right").source == ing, "permanent step %d: bottle copy in hand" % (i + 1))
		await _pour()
		check(lab.state == PotionLab.State.POURING, "permanent step %d: pours" % (i + 1))
		check(pm.proxy_for(ing) != null and pm.proxy_for(ing).state == Proxy.State.PARKED, "permanent step %d: copy stays after letting go" % (i + 1))
		if i == 0:
			pm._on_grab_ended("left")
			check(pm.anchor_proxy() != null and pm.anchor_proxy().state == Proxy.State.PARKED, "permanent: the cauldron copy parks")
		await _wait(PotionLab.POUR_TIME_S + 0.1)
	check(lab.state == PotionLab.State.BREWED, "second potion brewed")
	var p_sum: Dictionary = lab.part_summaries[1]
	check(int(p_sum["far_selections"]) == 4, "permanent: 1 cauldron + 3 bottles pointed at (got %d)" % p_sum["far_selections"])
	check(int(p_sum["touch_grabs"]) == 1 and int(p_sum["parked_ray_grabs"]) == 1, "permanent: one touch and one fly-back regrab")
	await _wait(PotionLab.BREWED_PAUSE_S + 0.2)
	check(lab.state == PotionLab.State.FINISHED, "finished card after both potions")
	check(lab._trophies.size() == 2, "two potions on the trophy stand")
	check(FileAccess.file_exists(lab.logger.path), "pilot log written to %s" % lab.logger.path)
	var data = JSON.parse_string(FileAccess.get_file_as_string(lab.logger.path))
	check(data is Dictionary and data["parts"].size() == 2 and data["parts"][0]["steps"].size() == 5, "log has 2 parts x 5 pours")
	lab.confirm()
	check(lab.state == PotionLab.State.INTRO and lab._trophies.is_empty(), "A restarts from the intro")
