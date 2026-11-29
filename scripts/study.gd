class_name Study
extends Node
## Runs the session: trials and their steps, timing, acceptance and step results.
##
## A step: the baseplate glows yellow, the target brick red, the ghost shows the goal.
## The brick halo turns blue inside the acceptance zone. The step ends only when the
## target's brick proxy is released inside the zone: click + haptics, errors recorded,
## next ghost after 0.5 s. A release outside the zone does not end the step.

signal logged_event(row: Dictionary)
signal step_finished(row: Dictionary)
signal trial_started(seg: Dictionary)
signal trial_finished(seg: Dictionary, completed: bool)
signal state_changed
signal wrong_hand_hint(text: String)

enum State { IDLE, TUTORIAL, READY, STEP, STEP_DONE, BUILD_DONE, BREAK, END }

var workshop: Workshop
var proxies: ProxyManager
var hands := {}
var state := State.IDLE
var paused := false
var menu_open := false
var test_mode := false

var plan := SessionPlan.new()
var trials := {}
var seg_index := -1
var seg: Dictionary = {}
var step_index := -1 # 0-based within the trial
var target: Brick
var slot_id := ""
var goal_local := Transform3D.IDENTITY
var in_zone := false
## x = distance mm, y = angle deg (smallest over the brick's yaw symmetries), z = raw angle deg.
var last_errors := Vector3.ZERO
## Acceptance zone in mm and deg (same number for both). Default PPConfig; the
## experimenter menu cycles it through PPConfig.TOLERANCE_STEPS for piloting.
var tolerance := PPConfig.ACCEPT_POS_MM
signal tolerance_changed(value: float)

## Clocks in seconds. session_clock runs always; trial_clock stops while paused.
var session_clock := 0.0
var trial_clock := 0.0
var _step: Dictionary = {}
## 1 for the first run of the current trial, +1 for each restart (logged with every step).
var attempt := 1
## True while the head or either hand has no tracking (edges are logged as events).
var _tracking_ok := true
var _done_timer := 0.0
## Smallest distance / angle reached in the current step or tutorial round (diagnostics).
var _closest := Vector2(INF, INF)
var _click: ClickSound
var cue: GoalCue
## Set by Tutorial while it runs; Study then only routes events.
var tutorial: Node = null
var _restarting := false


func setup(p_workshop: Workshop, p_proxies: ProxyManager, left: HandInput, right: HandInput) -> void:
	workshop = p_workshop
	proxies = p_proxies
	hands = {"left": left, "right": right}
	proxies.proxy_event.connect(_on_proxy_event)
	proxies.halo_rule = _proxy_halo
	_click = ClickSound.new()
	add_child(_click)
	cue = GoalCue.new()
	cue.name = "GoalCue"
	workshop.add_child(cue)
	trials = SessionPlan.load_trials()


func start_session(participant: int) -> void:
	plan.build(participant, trials)
	seg_index = -1
	session_clock = 0.0
	_next_segment()


func clear_test_scenario() -> void:
	paused = false
	_restarting = false
	_tracking_ok = true
	session_clock = 0.0
	trial_clock = 0.0
	step_index = -1
	seg_index = -1
	seg = {}
	proxies.active = false
	_set_state(State.IDLE)
	_reset_scene()


func load_test_scenario(index: int) -> void:
	clear_test_scenario()
	seg_index = index - 1
	_next_segment()


func current_technique() -> String:
	return seg.get("technique", "")


func is_suspended() -> bool:
	return paused or menu_open


# ------------------------------------------------------------------ segments

func _next_segment() -> void:
	seg_index += 1
	if seg_index >= plan.segments.size():
		_set_state(State.END)
		return
	seg = plan.segments[seg_index]
	proxies.set_mode(seg.get("technique", "T"))
	match seg["type"]:
		"tutorial":
			if tutorial != null:
				_set_state(State.TUTORIAL)
				tutorial.call("begin", seg["technique"])
			else:
				_next_segment()
		"trial":
			_prepare_trial()
		"break":
			_set_state(State.BREAK)


## Called by the tutorial when it is finished.
func tutorial_done() -> void:
	_next_segment()


func _prepare_trial() -> void:
	if not _restarting:
		attempt = 1
	_restarting = false
	step_index = -1
	trial_clock = 0.0
	_reset_scene()
	proxies.active = false
	_set_state(State.READY)


func confirm() -> void:
	if is_suspended():
		return
	match state:
		State.TUTORIAL:
			if tutorial != null:
				tutorial.call("confirm")
		State.READY:
			proxies.active = true
			trial_started.emit(seg)
			_log("trial_start", "", "", "")
			_begin_step(0)
		State.BREAK:
			if seg.get("last", false):
				_set_state(State.END)
			else:
				_next_segment()


func _reset_scene() -> void:
	proxies.clear_all()
	workshop.reset_bricks()
	workshop.house.clear_assembly()
	workshop.ghost.hide_ghost()
	cue.hide_cue()
	workshop.house.set_task_halo(Color(0, 0, 0, 0))
	for b in workshop.bricks:
		b.visible = true
		b.set_task_halo(Color(0, 0, 0, 0))
	target = null
	in_zone = false


# ------------------------------------------------------------------ steps

func steps() -> Array:
	return seg["trial"]["steps"]


func _begin_step(i: int) -> void:
	step_index = i
	var st: Dictionary = steps()[i]
	for b in workshop.bricks:
		b.set_task_halo(Color(0, 0, 0, 0))
	target = workshop.bricks_by_id[st["brick"]]
	slot_id = st["slot"]
	goal_local = House.goal_transform(st)
	workshop.house.set_task_halo(PPConfig.HALO_ANCHOR)
	target.set_task_halo(PPConfig.HALO_TARGET)
	workshop.ghost.show_at(target.shape, goal_local)
	in_zone = false
	_closest = Vector2(INF, INF)
	var use := 1
	for k in i:
		if steps()[k]["brick"] == st["brick"]:
			use += 1
	_step = {
		"start": trial_clock, "selection_time": -1.0, "wrong_grabs": 0, "regrabs": 0,
		"created": 0, "grabs": {}, "use": use, "target_path": "",
		"wrong_selections": 0, "nontarget_touches": 0, "outside_releases": 0,
		"tracking_lost": 0.0, "frames": 0, "frame_time": 0.0, "max_delta": 0.0,
	}
	_step["shelf_geometry"] = target.shelf_geometry_from(get_viewport().get_camera_3d().global_position)
	var already := proxies.held_proxy(proxies.preferred_hand)
	if already != null and already.source == target:
		_step["target_path"] = "held"
	_set_state(State.STEP)


func _process(delta: float) -> void:
	session_clock += delta
	if is_suspended():
		return
	if state in [State.STEP, State.STEP_DONE]:
		trial_clock += delta
	if state == State.STEP:
		update_zone()
		_check_selection_done()
		_track_step_quality(delta)
	elif state in [State.STEP_DONE, State.BUILD_DONE]:
		_done_timer -= delta
		if _done_timer <= 0.0:
			if state == State.STEP_DONE:
				_begin_step(step_index + 1)
			else:
				_reset_scene()
				_next_segment()


## Errors of a brick against a goal pose: x = position error (mm), y = angle error (deg)
## as the smallest over the brick's symmetric equivalents about its own up axis
## (1x2, 1x4, 2x3, 2x4: 0/180 deg; 2x2: 0/90/180/270 deg), z = raw angle error (deg).
static func pose_errors(brick: Brick, goal: Transform3D) -> Vector3:
	var cur := brick.global_transform
	var dist_mm := cur.origin.distance_to(goal.origin) * 1000.0
	var q := cur.basis.orthonormalized().get_rotation_quaternion()
	var g0 := goal.basis.orthonormalized()
	var raw := rad_to_deg(q.angle_to(g0.get_rotation_quaternion()))
	var best := raw
	var sym := brick.yaw_symmetry()
	for k in range(1, sym):
		var g := g0 * Basis(Vector3.UP, TAU * k / sym)
		best = minf(best, rad_to_deg(q.angle_to(g.get_rotation_quaternion())))
	return Vector3(dist_mm, best, raw)


func is_in_zone(e: Vector3) -> bool:
	return e.x < tolerance and e.y < tolerance


func cycle_tolerance() -> void:
	var steps: Array = PPConfig.TOLERANCE_STEPS
	tolerance = steps[(steps.find(tolerance) + 1) % steps.size()]
	print("ProxyPile: tolerance %d mm / %d deg" % [tolerance, tolerance])
	_log("tolerance_%d" % int(tolerance), "", "", "")
	tolerance_changed.emit(tolerance)


## Updates last_errors / in_zone for the current target and recolours its halo.
func update_zone() -> void:
	last_errors = pose_errors(target, workshop.house.global_transform * goal_local)
	var z := is_in_zone(last_errors)
	if z != in_zone:
		in_zone = z
		target.set_task_halo(PPConfig.HALO_IN_ZONE if z else PPConfig.HALO_TARGET)
	_closest = Vector2(minf(_closest.x, last_errors.x), minf(_closest.y, last_errors.y))
	# Live readout only while learning: tutorial and practice, never timed trials.
	var learning: bool = state == State.TUTORIAL or seg.get("practice", false)
	cue.update_cue(target.world_bounds_center(), workshop.ghost.center(), last_errors, tolerance,
		in_zone, learning, workshop.house)


## Per-step frame rate and tracking loss. Loss = the head or either hand has no pose.
func _track_step_quality(delta: float) -> void:
	_step["frames"] += 1
	_step["frame_time"] += delta
	_step["max_delta"] = maxf(_step["max_delta"], delta)
	var ok := _head_tracked() and (hands["left"] as HandInput).is_tracking() \
		and (hands["right"] as HandInput).is_tracking()
	if not ok:
		_step["tracking_lost"] += delta
	if ok != _tracking_ok:
		_tracking_ok = ok
		_log("tracking_back" if ok else "tracking_lost", "", "", "")


func _head_tracked() -> bool:
	var t := XRServer.get_tracker(&"head") as XRPositionalTracker
	if t == null:
		return true # no XR (desktop runs, self-test)
	var pose := t.get_pose(&"default")
	return pose != null and pose.has_tracking_data


## Selection is done once the target's brick proxy is held and a baseplate proxy exists
## (held, or parked in permanent mode): from then on the brick is being placed.
func _check_selection_done() -> void:
	if _step["selection_time"] >= 0.0:
		return
	var bp := proxies.held_proxy(proxies.preferred_hand)
	if bp != null and bp.source == target and proxies.house_proxy() != null:
		_step["selection_time"] = trial_clock - _step["start"]


func _proxy_halo(p: Proxy) -> Color:
	if p.state == Proxy.State.PARKED:
		return PPConfig.HALO_PARKED
	if p.source is House:
		return PPConfig.HALO_ANCHOR
	if state in [State.STEP, State.STEP_DONE, State.TUTORIAL] and p.source == target:
		return PPConfig.HALO_IN_ZONE if in_zone else PPConfig.HALO_TARGET
	return PPConfig.HALO_PROXY


func _on_proxy_event(event: String, object_id: String, hand: String, path: String) -> void:
	if is_suspended():
		return
	if event == "wrong_hand":
		var right_hand := "LEFT" if hand == "right" else "RIGHT"
		var what := "baseplate" if object_id == "baseplate" else "bricks"
		wrong_hand_hint.emit("Use your %s hand for the %s." % [right_hand, what])
	if tutorial != null and state == State.TUTORIAL:
		tutorial.call("on_proxy_event", event, object_id, hand, path)
		return
	if state != State.STEP and state != State.STEP_DONE:
		return
	_log(event, object_id, hand, path)
	if state != State.STEP:
		return
	match event:
		"create":
			_step["created"] += 1
			if object_id == target.object_id and _step["target_path"] == "":
				_step["target_path"] = "create"
		"fly_to_hand":
			if object_id == target.object_id and _step["target_path"] == "":
				_step["target_path"] = "fly_to_hand" if path == "ray" else path
		"grab":
			if object_id == target.object_id and _step["target_path"] == "":
				_step["target_path"] = path # "touch"; a ray grab follows create or fly_to_hand
			if object_id != "baseplate" and object_id != target.object_id:
				# wrong_grabs = wrong_selections + nontarget_touches. A touch grab of another
				# parked proxy (P) may be a mistake or deliberate tidying; a ray pick of the
				# wrong brick is a selection error.
				_step["wrong_grabs"] += 1
				if path in ["touch", "plate_touch"]:
					_step["nontarget_touches"] += 1
					_log("nontarget_touch", object_id, hand, path)
				else:
					_step["wrong_selections"] += 1
					_log("wrong_grab", object_id, hand, path)
			else:
				var n: int = _step["grabs"].get(object_id, 0)
				if n > 0:
					_step["regrabs"] += 1
				_step["grabs"][object_id] = n + 1
		"release":
			if object_id == target.object_id:
				update_zone()
				if in_zone:
					_finish_step()
				else:
					_step["outside_releases"] += 1


func _finish_step() -> void:
	var step_time: float = trial_clock - _step["start"]
	var sel: float = _step["selection_time"]
	if sel < 0.0:
		sel = step_time
	var row := {
		"trial_id": seg["trial"]["id"], "step": step_index + 1,
		"shelf_distance_m": _step["shelf_geometry"].x, "shelf_pick_span_deg": _step["shelf_geometry"].y,
		"brick": target.object_id, "slot": slot_id,
		"step_time": step_time, "selection_time": sel, "manipulation_time": step_time - sel,
		"wrong_grabs": _step["wrong_grabs"], "regrabs": _step["regrabs"],
		"proxies_created": _step["created"], "proxies_standing": proxies.standing_count(),
		"distance_mm": last_errors.x, "angle_deg": last_errors.y, "angle_raw_deg": last_errors.z,
		"tolerance": tolerance,
		"attempt": attempt, "use": _step["use"], "target_path": _step["target_path"],
		"wrong_selections": _step["wrong_selections"], "nontarget_touches": _step["nontarget_touches"],
		"outside_releases": _step["outside_releases"], "tracking_lost_s": _step["tracking_lost"],
		"fps_mean": _step["frames"] / _step["frame_time"] if _step["frame_time"] > 0.0 else 0.0,
		"fps_min": 1.0 / _step["max_delta"] if _step["max_delta"] > 0.0 else 0.0,
	}
	_click.play()
	for h in hands:
		(hands[h] as HandInput).haptic(0.8, 0.12)
	_log("step_done", target.object_id, proxies.preferred_hand, "")
	if not test_mode:
		print("ProxyPile: step %d done in %.2f s (%.1f mm, %.1f deg, raw %.1f deg)" % [step_index + 1, step_time, last_errors.x, last_errors.y, last_errors.z])
	step_finished.emit(row)
	proxies.commit_placement(target, goal_local)
	target.set_task_halo(Color(0, 0, 0, 0))
	workshop.ghost.hide_ghost()
	cue.hide_cue()
	if step_index + 1 < steps().size():
		_done_timer = PPConfig.NEXT_STEP_DELAY_S
		_set_state(State.STEP_DONE)
	else:
		_done_timer = PPConfig.FINAL_BUILD_DELAY_S
		proxies.active = false
		_set_state(State.BUILD_DONE)
		_log("trial_end", "", "", "")
		trial_finished.emit(seg, true)


# ------------------------------------------------------------------ experimenter controls

func set_paused(p: bool) -> void:
	paused = p
	_log("pause" if p else "resume", "", "", "")
	state_changed.emit()


func restart_trial() -> void:
	if seg.get("type", "") != "trial" or state == State.BUILD_DONE:
		return
	_log("trial_restart", "", "", "")
	trial_finished.emit(seg, false)
	attempt += 1
	_restarting = true
	_prepare_trial()


func skip_trial() -> void:
	if seg.get("type", "") != "trial" or state == State.BUILD_DONE:
		return
	_log("trial_skip", "", "", "")
	_log("trial_abort", "", "", "")
	_reset_scene()
	trial_finished.emit(seg, false)
	_next_segment()


# ------------------------------------------------------------------ helpers

func _set_state(s: State) -> void:
	state = s
	state_changed.emit()


func _log(event: String, object_id: String, hand: String, path: String) -> void:
	logged_event.emit({
		"t": session_clock, "trial_t": trial_clock,
		"trial": seg.get("trial", {}).get("id", ""), "step": step_index + 1,
		"practice": seg.get("practice", false),
		"event": event, "object": object_id, "hand": hand, "path": path,
		"attempt": attempt,
	})
