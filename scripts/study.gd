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

enum State { IDLE, TUTORIAL, READY, STEP, STEP_DONE, BREAK, END }

var workshop: Workshop
var proxies: ProxyManager
var hands := {}
var state := State.IDLE
var paused := false

var plan := SessionPlan.new()
var trials := {}
var seg_index := -1
var seg: Dictionary = {}
var step_index := -1 # 0-based within the trial
var target: Brick
var slot_id := ""
var in_zone := false
var last_errors := Vector2.ZERO # x = mm, y = deg

## Clocks in seconds. session_clock runs always; trial_clock stops while paused.
var session_clock := 0.0
var trial_clock := 0.0
var _step: Dictionary = {}
var _done_timer := 0.0
var _click: ClickSound
## Set by Tutorial while it runs; Study then only routes events.
var tutorial: Node = null


func setup(p_workshop: Workshop, p_proxies: ProxyManager, left: HandInput, right: HandInput) -> void:
	workshop = p_workshop
	proxies = p_proxies
	hands = {"left": left, "right": right}
	proxies.proxy_event.connect(_on_proxy_event)
	proxies.halo_rule = _proxy_halo
	_click = ClickSound.new()
	add_child(_click)
	trials = SessionPlan.load_trials()


func start_session(participant: int) -> void:
	plan.build(participant, trials)
	seg_index = -1
	session_clock = 0.0
	_next_segment()


func current_technique() -> String:
	return seg.get("technique", "")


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
	step_index = -1
	trial_clock = 0.0
	_reset_scene()
	proxies.active = false
	_set_state(State.READY)


func confirm() -> void:
	if paused:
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
	workshop.ghost.hide_ghost()
	workshop.house.set_task_halo(Color(0, 0, 0, 0))
	for b in workshop.bricks:
		b.set_task_halo(Color(0, 0, 0, 0))
	target = null
	in_zone = false


# ------------------------------------------------------------------ steps

func steps() -> Array:
	return seg["trial"]["steps"]


func _begin_step(i: int) -> void:
	step_index = i
	var st: Dictionary = steps()[i]
	workshop.reset_bricks()
	for b in workshop.bricks:
		b.set_task_halo(Color(0, 0, 0, 0))
	target = workshop.bricks_by_id[st["brick"]]
	slot_id = st["slot"]
	workshop.house.set_task_halo(PPConfig.HALO_ANCHOR)
	target.set_task_halo(PPConfig.HALO_TARGET)
	workshop.ghost.show_at(target.shape, workshop.house.slot_by_id(slot_id)["xform"])
	in_zone = false
	_step = {
		"start": trial_clock, "selection_time": -1.0, "wrong_grabs": 0, "regrabs": 0,
		"created": 0, "grabs": {},
	}
	_set_state(State.STEP)


func _process(delta: float) -> void:
	session_clock += delta
	if paused:
		return
	if state in [State.STEP, State.STEP_DONE, State.READY]:
		trial_clock += delta if state != State.READY else 0.0
	if state == State.STEP:
		_update_zone()
		_check_selection_done()
	elif state == State.STEP_DONE:
		_done_timer -= delta
		if _done_timer <= 0.0:
			if step_index + 1 < steps().size():
				_begin_step(step_index + 1)
			else:
				_end_trial(true)


## Position error (mm) and angle error (deg) of a brick against a slot.
## The angle is the smallest over the brick's yaw symmetries (180 deg, or 90 for square bricks).
static func pose_errors(brick: Brick, goal: Transform3D) -> Vector2:
	var cur := brick.global_transform
	var dist_mm := cur.origin.distance_to(goal.origin) * 1000.0
	var q := cur.basis.orthonormalized().get_rotation_quaternion()
	var best := INF
	var sym := brick.yaw_symmetry()
	for k in sym:
		var g := goal.basis.orthonormalized() * Basis(Vector3.UP, TAU * k / sym)
		best = minf(best, rad_to_deg(q.angle_to(g.get_rotation_quaternion())))
	return Vector2(dist_mm, best)


func _update_zone() -> void:
	last_errors = pose_errors(target, workshop.house.slot_world(slot_id))
	var z := last_errors.x < PPConfig.ACCEPT_POS_MM and last_errors.y < PPConfig.ACCEPT_ANGLE_DEG
	if z != in_zone:
		in_zone = z
		target.set_task_halo(PPConfig.HALO_IN_ZONE if z else PPConfig.HALO_TARGET)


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
		"grab":
			if object_id != "baseplate" and object_id != target.object_id:
				_step["wrong_grabs"] += 1
				_log("wrong_grab", object_id, hand, path)
			else:
				var n: int = _step["grabs"].get(object_id, 0)
				if n > 0:
					_step["regrabs"] += 1
				_step["grabs"][object_id] = n + 1
		"release":
			if object_id == target.object_id:
				_update_zone()
				if in_zone:
					_finish_step()


func _finish_step() -> void:
	var step_time: float = trial_clock - _step["start"]
	var sel: float = _step["selection_time"]
	if sel < 0.0:
		sel = step_time
	var row := {
		"trial_id": seg["trial"]["id"], "step": step_index + 1,
		"brick": target.object_id, "slot": slot_id,
		"step_time": step_time, "selection_time": sel, "manipulation_time": step_time - sel,
		"wrong_grabs": _step["wrong_grabs"], "regrabs": _step["regrabs"],
		"proxies_created": _step["created"], "proxies_standing": proxies.standing_count(),
		"distance_mm": last_errors.x, "angle_deg": last_errors.y,
	}
	_click.play()
	for h in hands:
		(hands[h] as HandInput).haptic(0.8, 0.12)
	_log("step_done", target.object_id, proxies.preferred_hand, "")
	print("ProxyPile: step %d done in %.2f s (%.1f mm, %.1f deg)" % [step_index + 1, step_time, last_errors.x, last_errors.y])
	step_finished.emit(row)
	target.set_task_halo(Color(0, 0, 0, 0))
	workshop.ghost.hide_ghost()
	_done_timer = PPConfig.NEXT_STEP_DELAY_S
	_set_state(State.STEP_DONE)


func _end_trial(completed: bool) -> void:
	_log("trial_end" if completed else "trial_abort", "", "", "")
	_reset_scene()
	trial_finished.emit(seg, completed)
	_next_segment()


# ------------------------------------------------------------------ experimenter controls

func set_paused(p: bool) -> void:
	paused = p
	_log("pause" if p else "resume", "", "", "")
	state_changed.emit()


func restart_trial() -> void:
	if seg.get("type", "") != "trial":
		return
	_log("trial_restart", "", "", "")
	trial_finished.emit(seg, false)
	_prepare_trial()


func skip_trial() -> void:
	if seg.get("type", "") != "trial":
		return
	_log("trial_skip", "", "", "")
	_end_trial(false)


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
	})
