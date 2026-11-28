extends SceneTree
## Headless self-test for study logic that needs no headset.
## Run: Godot --headless --path . --xr-mode off --script res://tools/selftest.gd

var failures := 0
var main: Node3D


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	await _run()
	print("SELFTEST %s (%d failures)" % ["PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func check(cond: bool, what: String) -> void:
	if not cond:
		failures += 1
		print("  FAIL: " + what)


func _run() -> void:
	var w: Workshop = main.workshop
	var pm: ProxyManager = main.proxies
	var eye := Vector3(0, 1.2, 0)
	# --- Ray selection ---
	var ray: RayPointer = pm.rays["right"]
	for b in w.bricks:
		var dir := (b.world_bounds_center() - eye).normalized()
		check(ray.pick(eye, dir) == b, "ray straight at %s picks it" % b.object_id)
		# Subtended angle must stay under 8 degrees.
		var ang := rad_to_deg(2.0 * atan(b.world_bounds_radius() / (b.world_bounds_center() - eye).length()))
		check(ang < 8.0, "%s subtends %.1f deg" % [b.object_id, ang])
	var b0: Brick = w.bricks[0]
	var d0 := (b0.world_bounds_center() - eye).normalized()
	var off := d0.rotated(Vector3.UP, deg_to_rad(6.0))
	check(ray.pick(eye, off) != b0, "6 deg off B01 does not pick B01")
	var left: RayPointer = pm.rays["left"]
	var dh := (w.house.world_bounds_center() - eye).normalized()
	check(left.pick(eye, dh) == w.house, "left ray picks the baseplate")
	check(left.pick(eye, dh.rotated(Vector3.UP, deg_to_rad(15))) == null, "left ray 15 deg off picks nothing")
	var plate_ang := rad_to_deg(2.0 * atan(0.384 * 0.5 / (w.house.global_position - eye).length()))
	check(plate_ang < 8.0, "baseplate subtends %.1f deg" % plate_ang)
	print("  ray selection checked")
	if has_method("_run_more"):
		await call("_run_more")


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _hover_and_grab(pm: ProxyManager, hand: String, target: Node3D) -> void:
	(pm.rays[hand] as RayPointer)._set_hover(target)
	pm._on_grab_started(hand)


func _run_more() -> void:
	var w: Workshop = main.workshop
	var pm: ProxyManager = main.proxies
	var lg: XRController3D = main.get_node("XROrigin3D/LeftGrip")
	var rg: XRController3D = main.get_node("XROrigin3D/RightGrip")
	lg.global_transform = Transform3D(Basis.IDENTITY, Vector3(-0.2, 1.0, -0.35))
	rg.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.2, 1.0, -0.35))
	pm.active = true
	var events: Array = []
	pm.proxy_event.connect(func(e, o, h, p): events.append("%s:%s:%s" % [e, o, h]))
	# --- Temporary mode ---
	pm.mode = "T"
	_hover_and_grab(pm, "left", w.house)
	var hp := pm.house_proxy()
	check(hp != null and pm.held["left"] == hp, "baseplate proxy created in left hand")
	check(is_equal_approx(hp.global_transform.basis.get_scale().x, PPConfig.PROXY_SCALE), "proxy at 0.6 scale")
	# Baseplate held like a tray: centre forward and toward the right hand, near edge ~4 cm ahead, level.
	var grip := lg.global_transform.origin
	var plate_c := hp.global_transform * hp.hold_anchor()
	var o: Vector3 = PPConfig.BASEPLATE_HOLD_OFFSET
	check(plate_c.distance_to(grip + Vector3(o.x, o.y, -o.z)) < 0.002, "baseplate proxy centre at the hold offset (%s)" % (plate_c - grip))
	var half_depth: float = 0.384 * PPConfig.PROXY_SCALE / 2.0
	check(absf((o.z - half_depth) - 0.04) < 0.005, "near edge about 4 cm beyond the grip (%.3f)" % (o.z - half_depth))
	check(hp.global_transform.basis.y.normalized().dot(Vector3.UP) > 0.999, "baseplate proxy is level")
	var brick: Brick = w.bricks_by_id["B05"]
	_hover_and_grab(pm, "right", brick)
	var bp := pm.proxy_for(brick)
	check(bp != null and pm.held["right"] == bp, "brick proxy created in right hand")
	var ahead := bp.world_bounds_center() - rg.global_transform.origin
	check(absf(ahead.length() - PPConfig.BRICK_HOLD_OFFSET) < 0.002 and ahead.z < 0.0, "brick proxy 6 cm ahead of the grip")
	# Move the right hand so the brick proxy sits at slot W02 relative to the baseplate proxy.
	var slot: Transform3D = w.house.slot_by_id("W02")["xform"]
	var want_proxy := hp.global_transform * slot
	rg.global_transform = want_proxy * bp.grab_offset.affine_inverse()
	await process_frame
	await process_frame
	var goal := w.house.slot_world("W02")
	check(brick.global_position.distance_to(goal.origin) < 0.001, "brick follows proxy to slot (%.4f m)" % brick.global_position.distance_to(goal.origin))
	check(brick.global_transform.basis.get_scale().is_equal_approx(Vector3.ONE), "real brick keeps scale 1")
	var ang := rad_to_deg(brick.global_transform.basis.get_rotation_quaternion().angle_to(goal.basis.get_rotation_quaternion()))
	check(ang < 0.1, "brick orientation matches slot (%.2f deg)" % ang)
	# 30 mm of hand motion at proxy scale moves the brick 30/0.6 = 50 mm.
	var before := brick.global_position
	rg.global_transform = rg.global_transform.translated(Vector3(0.03, 0, 0))
	await process_frame
	check(absf(brick.global_position.distance_to(before) - 0.05) < 0.001, "proxy motion is scaled by 1/0.6")
	pm._on_grab_ended("right")
	check(bp.state == Proxy.State.FADING, "temporary proxy fades on release")
	await _wait(0.3)
	check(not is_instance_valid(bp) or bp.is_queued_for_deletion(), "temporary proxy destroyed after fade")
	check(pm.proxy_for(brick) == null, "no brick proxy left")
	pm.clear_all()
	print("  temporary proxies checked")
	if has_method("_run_more2"):
		await call("_run_more2")


func _run_more2() -> void:
	var w: Workshop = main.workshop
	var pm: ProxyManager = main.proxies
	var rg: XRController3D = main.get_node("XROrigin3D/RightGrip")
	pm.set_mode("P")
	var brick: Brick = w.bricks_by_id["B02"]
	rg.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.2, 1.0, -0.35))
	_hover_and_grab(pm, "right", brick)
	var p := pm.proxy_for(brick)
	pm._on_grab_ended("right")
	await process_frame
	await process_frame
	check(p.state == Proxy.State.PARKED, "permanent proxy parks on release")
	check(p.halo.color == PPConfig.HALO_PARKED, "parked proxy halo is cyan")
	check(pm.standing_count() == 1, "one standing proxy")
	# Ray-select the far brick again: the parked proxy flies in, no duplicate.
	rg.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.35, 1.1, -0.2))
	_hover_and_grab(pm, "right", brick)
	check(pm.proxies.size() == 1 and pm.held["right"] == p, "reselect flies the same proxy to the hand")
	check(p.state == Proxy.State.FLYING, "proxy is flying")
	await _wait(0.3)
	check(p.state == Proxy.State.HELD, "proxy arrived in hand after 0.2 s")
	check(p.world_bounds_center().distance_to(pm._hold_point(pm.hands["right"], brick)) < 0.005, "proxy arrives at the hold point")
	pm._on_grab_ended("right")
	# Touch regrab: trigger within 6 cm of the parked proxy.
	rg.global_transform = Transform3D(Basis.IDENTITY, p.world_bounds_center() + Vector3(0.04, 0, 0))
	(pm.rays["right"] as RayPointer)._set_hover(null)
	pm._on_grab_started("right")
	check(pm.held["right"] == p, "touch regrab within 6 cm")
	pm._on_grab_ended("right")
	rg.global_transform = Transform3D(Basis.IDENTITY, p.world_bounds_center() + Vector3(0.2, 0, 0))
	pm._on_grab_started("right")
	check(pm.held["right"] == null, "no touch regrab at 20 cm")
	pm.clear_all()
	check(pm.proxies.is_empty(), "clear_all removes parked proxies")
	print("  permanent proxies checked")
	if has_method("_run_more3"):
		await call("_run_more3")


func _set_joint(t: XRHandTracker, j: XRHandTracker.HandJoint, pos: Vector3) -> void:
	t.set_hand_joint_transform(j, Transform3D(Basis.IDENTITY, pos))
	t.set_hand_joint_flags(j, XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID | XRHandTracker.HAND_JOINT_FLAG_ORIENTATION_VALID)


func _run_more3() -> void:
	var li: HandInput = main.left_input
	var t := XRHandTracker.new()
	t.name = &"/user/hand_tracker/left"
	t.hand = XRPositionalTracker.TRACKER_HAND_LEFT
	t.has_tracking_data = true
	XRServer.add_tracker(t)
	_set_joint(t, XRHandTracker.HAND_JOINT_PALM, Vector3(-0.2, 1.0, -0.3))
	_set_joint(t, XRHandTracker.HAND_JOINT_INDEX_FINGER_PHALANX_PROXIMAL, Vector3(-0.2, 1.0, -0.38))
	_set_joint(t, XRHandTracker.HAND_JOINT_THUMB_TIP, Vector3(-0.17, 1.0, -0.4))
	_set_joint(t, XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP, Vector3(-0.2, 1.0, -0.42))
	main.set_input_mode(HandInput.Mode.HANDS)
	var starts := [0]
	var ends := [0]
	var confirms := [0]
	li.grab_started.connect(func(): starts[0] += 1)
	li.grab_ended.connect(func(): ends[0] += 1)
	li.confirmed.connect(func(): confirms[0] += 1)
	await process_frame
	await process_frame
	check(li.is_tracking(), "hand mode tracks the fake hand")
	var dir := -li.aim_transform().basis.z
	check(dir.distance_to(Vector3(0, 0, -1)) < 0.01, "hand aim points palm -> index knuckle")
	# Pinch at 1.5 cm: press.
	_set_joint(t, XRHandTracker.HAND_JOINT_THUMB_TIP, Vector3(-0.2, 1.0, -0.4))
	_set_joint(t, XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP, Vector3(-0.2, 1.0, -0.415))
	await process_frame
	await process_frame
	check(starts[0] == 1 and li.grab_pressed, "pinch < 2 cm presses")
	# 2.5 cm: still held (hysteresis).
	_set_joint(t, XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP, Vector3(-0.2, 1.0, -0.425))
	await process_frame
	await process_frame
	check(li.grab_pressed and ends[0] == 0, "pinch 2.5 cm stays held")
	await _wait(1.1)
	check(confirms[0] == 1, "left pinch held 1 s confirms once")
	_set_joint(t, XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP, Vector3(-0.2, 1.0, -0.435))
	await process_frame
	await process_frame
	check(not li.grab_pressed and ends[0] == 1, "pinch > 3 cm releases")
	main.set_input_mode(HandInput.Mode.CONTROLLERS)
	XRServer.remove_tracker(t)
	print("  hand tracking input checked")
	if has_method("_run_more4"):
		await call("_run_more4")


func _run_more4() -> void:
	var w: Workshop = main.workshop
	var pm: ProxyManager = main.proxies
	var st: Study = main.study
	var lg: XRController3D = main.get_node("XROrigin3D/LeftGrip")
	var rg: XRController3D = main.get_node("XROrigin3D/RightGrip")
	var rows: Array = []
	st.step_finished.connect(func(r): rows.append(r))
	main.start_session(1, "right")
	check(st.plan.group == "A", "P01 is group A")
	check(st.state == Study.State.TUTORIAL, "session starts with the tutorial")
	await _do_tutorial(w, pm, st, lg, rg)
	check(st.state == Study.State.READY and st.seg["practice"], "tutorial leads to the first practice trial")
	for b in w.bricks:
		check(b.visible, "%s visible after tutorial" % b.object_id)
	check(st.seg["technique"] == "T" and pm.mode == "T", "group A starts with temporary proxies")
	st.confirm()
	check(st.state == Study.State.STEP and st.step_index == 0, "A starts step 1")
	var n: int = st.steps().size()
	lg.global_transform = Transform3D(Basis.IDENTITY, Vector3(-0.2, 1.0, -0.35))
	for i in n:
		var target := st.target
		rg.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.2, 1.0, -0.35))
		if i == 0:
			# A wrong grab first: a brick that is not the target.
			var wrong: Brick = w.bricks_by_id["B11"] if target.object_id != "B11" else w.bricks_by_id["B12"]
			_hover_and_grab(pm, "right", wrong)
			pm._on_grab_ended("right")
			await _wait(0.2)
		if pm.house_proxy() == null:
			_hover_and_grab(pm, "left", w.house)
		_hover_and_grab(pm, "right", target)
		var hp := pm.house_proxy()
		var bp := pm.held_proxy("right")
		var slot: Transform3D = w.house.slot_by_id(st.slot_id)["xform"]
		if i == 1:
			# Release far from the goal: the step must not end.
			pm._on_grab_ended("right")
			await process_frame
			check(st.state == Study.State.STEP and st.step_index == 1, "release outside the zone keeps the step")
			await _wait(0.2)
			_hover_and_grab(pm, "right", target)
			bp = pm.held_proxy("right")
		# Place 3 mm and 4 deg off the slot (baseplate space = world units): inside the zone.
		var off := Transform3D(Basis(Vector3.UP, deg_to_rad(4.0)), Vector3(0.003, 0, 0))
		rg.global_transform = hp.global_transform * slot * off * bp.grab_offset.affine_inverse()
		await process_frame
		await process_frame
		check(st.in_zone, "step %d in zone" % (i + 1))
		pm._on_grab_ended("right")
		await _wait(0.65)
	check(rows.size() == n, "%d step rows (got %d)" % [n, rows.size()])
	if rows.size() == n:
		check(rows[0]["wrong_grabs"] == 1, "wrong grab counted in step 1")
		check(rows[1]["regrabs"] == 1, "regrab counted in step 2")
		check(rows[0]["wrong_selections"] == 1 and rows[0]["nontarget_touches"] == 0,
			"step 1 wrong grab is a wrong selection, not a touch")
		check(rows[1]["outside_releases"] == 1, "release outside the zone counted in step 2")
		check(rows[0]["outside_releases"] == 0, "no outside release in step 1")
		var seen := {}
		for k in n:
			var r: Dictionary = rows[k]
			seen[r["brick"]] = seen.get(r["brick"], 0) + 1
			check(r["use"] == seen[r["brick"]], "step %d use = %d (got %d)" % [k + 1, seen[r["brick"]], r["use"]])
			check(r["attempt"] == 1, "step %d attempt 1" % (k + 1))
			check(r["target_path"] == "create", "T mode target path is create (step %d: %s)" % [k + 1, r["target_path"]])
			check(r["fps_mean"] > 0.0 and r["fps_min"] > 0.0 and r["fps_min"] <= r["fps_mean"] + 0.01,
				"step %d frame rate %.1f / %.1f" % [k + 1, r["fps_mean"], r["fps_min"]])
			check(r["tracking_lost_s"] >= 0.0, "tracking loss logged")
		for r in rows:
			check(absf(r["distance_mm"] - 3.0) < 0.2 and absf(r["angle_deg"] - 4.0) < 0.2,
				"errors %.2f mm %.2f deg" % [r["distance_mm"], r["angle_deg"]])
	check(st.state == Study.State.READY and st.seg["index"] == 2, "next practice trial is ready")
	check(pm.proxies.is_empty(), "proxies cleared at trial end")
	# Symmetry: a 2x4 rotated 180 deg about its up axis has 0 angle error.
	var b: Brick = w.bricks_by_id["B01"]
	var goal := w.house.slot_world("T01")
	b.global_transform = goal * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	check(Study.pose_errors(b, goal).y < 0.01, "180 deg yaw symmetry")
	b.reset_home()
	print("  step runner checked")
	if has_method("_run_more5"):
		await call("_run_more5")


func _run_more5() -> void:
	var lg: SessionLogger = main.logger
	var d := lg.dir
	check(d != "" and FileAccess.file_exists(d.path_join("session.json")), "session.json written")
	var steps := FileAccess.get_file_as_string(d.path_join("steps.csv")).strip_edges().split("\n")
	check(steps.size() == 7, "steps.csv has header + 6 rows (%d lines)" % steps.size())
	var head := steps[0].split(",")
	for col in ["attempt", "use", "target_path", "wrong_selections", "nontarget_touches",
			"outside_releases", "tracking_lost_s", "fps_mean", "fps_min", "trial_completed"]:
		check(head.has(col), "steps.csv has column %s" % col)
	for k in range(1, steps.size()):
		var cells := steps[k].split(",")
		check(cells.size() == head.size(), "steps.csv row %d has %d cells" % [k, cells.size()])
		check(cells[cells.size() - 1] == "1", "completed trial rows marked trial_completed = 1")
	var events := FileAccess.get_file_as_string(d.path_join("events.csv"))
	for e in ["select", "create", "grab", "release", "destroy", "wrong_grab", "step_done", "hover"]:
		check(events.contains("," + e + ","), "events.csv has %s" % e)
	var poses := FileAccess.get_file_as_string(d.path_join("poses.csv")).strip_edges().split("\n")
	check(poses.size() > 10, "poses.csv has rows (%d)" % poses.size())
	check(poses[poses.size() - 1].contains("head") or poses[poses.size() - 1].contains("hand") or poses[poses.size() - 1].contains("proxy"), "pose rows name objects")
	var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(d.path_join("session.json")))
	check(js["participant"] == "P01" and js["group"] == "A" and js["handedness"] == "right", "session.json fields")
	check(FileAccess.file_exists(d.path_join("tutorial.csv")), "tutorial diagnostics written")
	print("  logging checked: " + d)
	if has_method("_run_more6"):
		await call("_run_more6")


func _run_more6() -> void:
	# Menu actions through main.
	var st: Study = main.study
	main.menu.is_open = true
	main._update_proxy_activity()
	check(not main.proxies.active, "menu open blocks grabbing")
	main.menu.close()
	main._on_menu("pause")
	check(st.paused and not main.proxies.active, "pause stops the study")
	var t0: float = st.trial_clock
	await _wait(0.2)
	check(st.trial_clock == t0, "trial clock stops while paused")
	main._on_menu("pause")
	check(not st.paused, "resume")
	main._on_menu("input")
	check(main.left_input.mode == HandInput.Mode.HANDS, "menu switches to hands")
	main._on_menu("input")
	main._on_menu("display")
	check(not main.display.passthrough, "passthrough falls back to VR without XR")
	# Restart: finished steps of the abandoned attempt are kept, marked trial_completed = 0,
	# and the new attempt is numbered 2.
	var rg: XRController3D = main.get_node("XROrigin3D/RightGrip")
	var lgc: XRController3D = main.get_node("XROrigin3D/LeftGrip")
	lgc.global_transform = Transform3D(Basis.IDENTITY, Vector3(-0.2, 1.0, -0.35))
	if st.state == Study.State.READY:
		st.confirm()
	check(st.state == Study.State.STEP and st.attempt == 1, "practice trial 2 runs as attempt 1")
	await _place_current(main.workshop, main.proxies, st, rg)
	await _wait(0.65)
	check(st.step_index == 1, "one step done before the restart")
	var seg_before: int = st.seg_index
	main._on_menu("restart")
	check(st.attempt == 2 and st.seg_index == seg_before, "restart keeps the trial and counts attempt 2")
	var lines := FileAccess.get_file_as_string(main.logger.dir.path_join("steps.csv")).strip_edges().split("\n")
	var last := lines[lines.size() - 1].split(",")
	check(last[last.size() - 1] == "0" and last[24] == "1", "abandoned attempt row: attempt 1, trial_completed 0")
	main.proxies._on_grab_ended("left")
	var idx: int = st.seg_index
	main._on_menu("skip")
	check(st.seg_index == idx + 1, "skip moves to the next segment")
	print("  experimenter menu checked")
	await _run_zone()


## Places the current target brick 3 mm / 4 deg off its slot via the proxies and releases it.
func _place_current(w: Workshop, pm: ProxyManager, st: Study, rg: XRController3D) -> void:
	if pm.house_proxy() == null:
		_hover_and_grab(pm, "left", w.house)
	if pm.held_proxy("right") == null:
		rg.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.2, 1.0, -0.35))
		_hover_and_grab(pm, "right", st.target)
	var hp := pm.house_proxy()
	var bp := pm.held_proxy("right")
	if bp.state == Proxy.State.FLYING:
		await _wait(0.3) # a parked copy flying back to the hand
	var slot: Transform3D = w.house.slot_by_id(st.slot_id)["xform"]
	var off := Transform3D(Basis(Vector3.UP, deg_to_rad(4.0)), Vector3(0.003, 0, 0))
	rg.global_transform = hp.global_transform * slot * off * bp.grab_offset.affine_inverse()
	await process_frame
	await process_frame
	pm._on_grab_ended("right")
	await process_frame


func _do_tutorial(w: Workshop, pm: ProxyManager, st: Study, lg: XRController3D, rg: XRController3D) -> void:
	var tut: Tutorial = st.tutorial
	check(tut.technique == "T", "tutorial in temporary mode")
	var visible_bricks := w.bricks.filter(func(b): return b.visible).size()
	check(visible_bricks == 2, "tutorial shows 2 bricks (%d)" % visible_bricks)
	lg.global_transform = Transform3D(Basis.IDENTITY, Vector3(-0.2, 1.0, -0.35))
	_hover_and_grab(pm, "left", w.house)
	check(tut.stages[tut.stage] == "brick", "tutorial: after baseplate comes brick")
	_hover_and_grab(pm, "right", st.target)
	check(tut.stages[tut.stage] == "move", "tutorial: then move")
	for k in 4:
		check(tut.round == k, "tutorial placement %d of 4 (round %d)" % [k + 1, tut.round])
		await _place_current(w, pm, st, rg)
		await _wait(0.3)
	check(tut.stages[tut.stage] == "done", "tutorial: all 4 placements done (%s)" % tut.stages[tut.stage])
	pm._on_grab_ended("left")
	main._on_confirm()
	await process_frame


func _run_zone() -> void:
	var w: Workshop = main.workshop
	var st: Study = main.study
	# Symmetric equivalents about the brick's own up axis read as 0 deg (raw keeps the turn).
	for id in ["B04", "B03", "B05", "B06", "B01"]: # 1x2, 1x4, 2x2, 2x3, 2x4
		var b: Brick = w.bricks_by_id[id]
		for slot in w.house.slots:
			var goal := w.house.slot_world(slot["id"])
			var turns := [0.0, 90.0, 180.0, 270.0] if b.shape == "2x2" else [0.0, 180.0]
			for deg in turns:
				b.global_transform = goal * Transform3D(Basis(Vector3.UP, deg_to_rad(deg)), Vector3.ZERO)
				var e := Study.pose_errors(b, goal)
				check(e.y < 0.1 and e.x < 0.01, "%s %s turned %d: %.2f deg" % [id, slot["id"], deg, e.y])
				check(absf(e.z - deg if deg <= 180.0 else e.z - (360.0 - deg)) < 0.1, "raw angle keeps the turn")
		# A 90 deg turn is NOT equivalent for a 2x4.
		if b.shape == "2x4":
			var goal := w.house.slot_world("R03")
			b.global_transform = goal * Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO)
			check(Study.pose_errors(b, goal).y > 89.0, "2x4 turned 90 deg is 90 deg off")
		b.reset_home()
	# Random small offsets (<= 15 mm, <= 15 deg about a random axis, plus symmetric turns) are in the zone.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	st.tolerance = 20.0
	var misses := 0
	for i in 200:
		var b: Brick = w.bricks[rng.randi_range(0, w.bricks.size() - 1)]
		var slot: Dictionary = w.house.slots[rng.randi_range(0, w.house.slots.size() - 1)]
		var goal := w.house.slot_world(slot["id"])
		var sym := b.yaw_symmetry()
		var turn := Basis(Vector3.UP, TAU * rng.randi_range(0, sym - 1) / sym)
		var axis := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		var tilt := Basis(axis, deg_to_rad(rng.randf_range(0.0, 15.0)))
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		var off := goal.basis * dir * rng.randf_range(0.0, 0.015)
		b.global_transform = Transform3D(goal.basis * turn * tilt, goal.origin + off)
		if not st.is_in_zone(Study.pose_errors(b, goal)):
			misses += 1
		b.reset_home()
	check(misses == 0, "random offsets within 15 mm / 15 deg are all in the zone (%d misses)" % misses)
	# Tolerance cycling.
	var seen := []
	for i in 3:
		st.cycle_tolerance()
		seen.append(st.tolerance)
	check(seen == [30.0, 40.0, 20.0], "tolerance cycles 20 -> 30 -> 40 -> 20 (%s)" % [seen])
	print("  acceptance zone checked")
	# Wrong hand: right hand points at the baseplate and pulls the trigger -> hint, no proxy.
	var pm: ProxyManager = main.proxies
	var ri: HandInput = main.right_input
	var ra: XRController3D = main.get_node("XROrigin3D/RightAim")
	var hints := []
	st.wrong_hand_hint.connect(func(t): hints.append(t))
	ri.simulate_tracking = true
	pm.active = true
	pm.clear_all()
	var eye := Vector3(0.2, 1.0, -0.3)
	ra.global_transform = Transform3D(Basis.looking_at(w.house.world_bounds_center() - eye), eye)
	(pm.rays["right"] as RayPointer)._set_hover(null)
	pm._on_grab_started("right")
	ri.simulate_tracking = false
	check(hints.size() == 1 and hints[0].contains("LEFT hand for the baseplate"), "wrong-hand hint shown (%s)" % [hints])
	check(pm.proxies.is_empty(), "no proxy from the wrong hand")
	print("  wrong-hand hint checked")
	await _run_tutorial_p()


func _run_tutorial_p() -> void:
	var w: Workshop = main.workshop
	var pm: ProxyManager = main.proxies
	var st: Study = main.study
	var tut: Tutorial = st.tutorial
	var lg: XRController3D = main.get_node("XROrigin3D/LeftGrip")
	var rg: XRController3D = main.get_node("XROrigin3D/RightGrip")
	st._set_state(Study.State.TUTORIAL)
	pm.set_mode("P")
	tut.begin("P")
	lg.global_transform = Transform3D(Basis.IDENTITY, Vector3(-0.2, 1.0, -0.35))
	_hover_and_grab(pm, "left", w.house)
	pm._on_grab_ended("left")
	check(tut.stages[tut.stage] == "touch_anchor", "P tutorial: parked baseplate (%s)" % tut.stages[tut.stage])
	var hp := pm.house_proxy()
	lg.global_transform = Transform3D(Basis.IDENTITY, hp.global_transform * hp.hold_anchor() + Vector3(0, 0.02, 0))
	(pm.rays["left"] as RayPointer)._set_hover(null)
	pm._on_grab_started("left")
	check(tut.stages[tut.stage] == "brick", "P tutorial: touch regrab (%s)" % tut.stages[tut.stage])
	check(hp.global_transform.basis.y.normalized().dot(Vector3.UP) > 0.999, "regrabbed baseplate is level")
	_hover_and_grab(pm, "right", st.target)
	await _place_current(w, pm, st, rg)
	await _wait(3.3) # park note
	check(tut.stages[tut.stage] == "place" and tut.round == 1, "P tutorial: placement 2 (%s, %d)" % [tut.stages[tut.stage], tut.round])
	await _place_current(w, pm, st, rg)
	await _wait(0.3)
	check(tut.stages[tut.stage] == "fly" and tut.round == 2, "P tutorial: fly stage for placement 3 (%s, %d)" % [tut.stages[tut.stage], tut.round])
	rg.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.2, 1.0, -0.35))
	_hover_and_grab(pm, "right", st.target)
	check(tut.stages[tut.stage] == "place" and tut.round == 2, "P tutorial: parked brick flew back (%s)" % tut.stages[tut.stage])
	await _wait(0.3)
	await _place_current(w, pm, st, rg)
	await _wait(0.3)
	await _place_current(w, pm, st, rg)
	await _wait(0.3)
	check(tut.stages[tut.stage] == "done", "P tutorial: all 4 placements done (%s)" % tut.stages[tut.stage])
	print("  permanent-mode tutorial checked")
	await _run_trigger()


## Controller mode: the index-finger trigger selects/grabs (press > 0.6, release < 0.4); grip does nothing.
func _run_trigger() -> void:
	var li: HandInput = main.left_input
	main.set_input_mode(HandInput.Mode.CONTROLLERS)
	var t := XRControllerTracker.new()
	t.name = &"left_hand"
	t.hand = XRPositionalTracker.TRACKER_HAND_LEFT
	XRServer.add_tracker(t)
	var starts := [0]
	var ends := [0]
	li.grab_started.connect(func(): starts[0] += 1)
	li.grab_ended.connect(func(): ends[0] += 1)
	var steps := [["grip", 1.0, 0, 0, "full grip squeeze does not grab"],
		["grip", 0.0, 0, 0, "grip released"],
		["trigger", 0.65, 1, 0, "trigger > 0.6 grabs"],
		["trigger", 0.5, 1, 0, "trigger at 0.5 keeps holding"],
		["trigger", 0.3, 1, 1, "trigger < 0.4 releases"]]
	for st in steps:
		t.set_input(st[0], st[1])
		await process_frame
		await process_frame
		check(starts[0] == st[2] and ends[0] == st[3], "%s (starts %d, ends %d)" % [st[4], starts[0], ends[0]])
	XRServer.remove_tracker(t)
	print("  trigger input checked")
