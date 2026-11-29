class_name SessionLogger
extends Node
## Writes one folder per session:
##   user://sessions/<name>_<pid>_<yyyymmdd-hhmmss>/results.json, session.json, and CSV logs
## On the Quest user:// is the app's internal files folder. The Quest runs apps as Android
## user 10, whose external storage adb cannot read, so pull logs from a debug build with
## tools/pull_logs.sh (adb run-as). Buffers are flushed after every trial.
const EVENTS_HEADER := "t,trial_t,trial,step,practice,event,object,hand,path,attempt"
const STEPS_HEADER := "participant,group,technique,clutter,cell,trial,trial_index,practice,step,brick,slot,step_time_s,selection_time_s,manipulation_time_s,wrong_grabs,regrabs,proxies_created,proxies_standing,distance_mm,angle_deg,angle_raw_deg,tolerance_mm_deg,input_mode,display_mode,attempt,use,target_path,wrong_selections,nontarget_touches,outside_releases,tracking_lost_s,fps_mean,fps_min,shelf_distance_m,shelf_pick_span_deg,trial_completed"
const POSES_HEADER := "t,trial,step,practice,object,px,py,pz,qx,qy,qz,qw"
const RESULTS_FILE := "results.json"

var dir := ""
var session := {}
var study: Study
var proxies: ProxyManager
var camera: XRCamera3D
var hands := {}
var input_mode := "controllers"
var display_mode := "VR"
var enabled := false

var _events := PackedStringArray()
var _steps := PackedStringArray()
## Step rows of the running trial; trial_completed is added when the trial ends.
var _pending_steps := PackedStringArray()
var _results: Dictionary = {}
var _active_trial: Dictionary = {}
var _poses := PackedStringArray()
var _pose_timer := 0.0


func setup(p_study: Study, p_proxies: ProxyManager, p_camera: XRCamera3D, left: HandInput, right: HandInput) -> void:
	study = p_study
	proxies = p_proxies
	camera = p_camera
	hands = {"left": left, "right": right}
	study.logged_event.connect(_on_event)
	study.trial_started.connect(_on_trial_started)
	study.step_finished.connect(_on_step)
	study.trial_finished.connect(_on_trial_finished)
	study.tolerance_changed.connect(_on_tolerance)


## Tutorial diagnostics (not study data): stage, which hand holds what, live and closest errors.
func on_tutorial_diag(r: Dictionary) -> void:
	if not enabled:
		return
	var path := dir.path_join("tutorial.csv")
	var keys := ["stage", "technique", "event", "object", "hand", "path", "left", "right", "house_proxy",
		"target", "err_mm", "err_deg", "err_raw_deg", "closest_mm", "closest_deg", "in_zone"]
	var cells := PackedStringArray(["%.3f" % study.session_clock])
	for k in keys:
		var v = r.get(k, "")
		cells.append("%.1f" % v if v is float else str(v))
	var exists := FileAccess.file_exists(path)
	_write(path, ("" if exists else "t," + ",".join(keys) + "\n") + ",".join(cells) + "\n", exists)


func _on_tolerance(v: float) -> void:
	if not enabled:
		return
	session["accept_pos_mm"] = v
	session["accept_angle_deg"] = v
	(session["tolerance_changes"] as Array).append({"t": study.session_clock, "tolerance": v})
	_write_session()


## Creates the session folder and the initial results checkpoint. Returns the folder path.
func begin(participant: int, group: String, handedness: String, participant_name: String) -> String:
	var stamp := Time.get_datetime_string_from_system(false, false).replace("-", "").replace(":", "").replace("T", "-")
	var safe_name := participant_name.validate_filename().replace(" ", "_")
	var name := "%s_%s_%s" % [safe_name, PPConfig.participant_label(participant), stamp]
	var session_path := ProjectSettings.globalize_path("user://sessions").path_join(name)
	var candidate := session_path
	var suffix := 2
	while DirAccess.dir_exists_absolute(candidate):
		candidate = "%s_%d" % [session_path, suffix]
		suffix += 1
	var new_dir := _try_dir(candidate)
	if new_dir.is_empty():
		return ""
	var metadata := {
		"participant": PPConfig.participant_label(participant),
		"participant_name": participant_name,
		"group": group,
		"build_version": PPConfig.BUILD_VERSION,
		"date": Time.get_datetime_string_from_system(false, true),
		"handedness": handedness,
		"input_mode": input_mode,
		"display_mode": display_mode,
		"device": OS.get_model_name(),
		"godot": Engine.get_version_info()["string"],
		"accept_pos_mm": study.tolerance,
		"accept_angle_deg": study.tolerance,
		"tolerance_changes": [],
		"proxy_scale": PPConfig.PROXY_SCALE,
		"shelf_bricks": PPConfig.SHELF_BRICKS,
		"shelf_assist_radius_m": PPConfig.SHELF_ASSIST_RADIUS_M,
		"mode_changes": [],
	}
	var new_results := {"schema_version": 1, "session": metadata, "trials": [], "in_progress": null}
	if not _write_results(new_dir.path_join(RESULTS_FILE), new_results):
		return ""
	if enabled:
		_close_attempt()
		flush()
	dir = new_dir
	session = metadata
	_results = new_results
	_active_trial = {}
	_pose_timer = 0.0
	_write(dir.path_join("events.csv"), EVENTS_HEADER + "\n", false)
	_write(dir.path_join("steps.csv"), STEPS_HEADER + "\n", false)
	_write(dir.path_join("poses.csv"), POSES_HEADER + "\n", false)
	_write_session()
	enabled = true
	print("ProxyPile: logging to %s" % dir)
	return dir


func _try_dir(path: String) -> String:
	if DirAccess.make_dir_recursive_absolute(path) != OK:
		return ""
	var f := FileAccess.open(path.path_join(".probe"), FileAccess.WRITE)
	if f == null:
		return ""
	f.close()
	DirAccess.remove_absolute(path.path_join(".probe"))
	return path


func set_modes(p_input: String, p_display: String) -> void:
	if p_input == input_mode and p_display == display_mode:
		return
	input_mode = p_input
	display_mode = p_display
	if enabled:
		session["input_mode"] = input_mode
		session["display_mode"] = display_mode
		(session["mode_changes"] as Array).append({"t": study.session_clock, "input_mode": input_mode, "display_mode": display_mode})
		_write_session()


func _write_session() -> void:
	_write(dir.path_join("session.json"), JSON.stringify(session, "  ") + "\n", false)


func _on_event(r: Dictionary) -> void:
	if not enabled:
		return
	_events.append("%.4f,%.4f,%s,%d,%d,%s,%s,%s,%s,%d" % [r["t"], r["trial_t"], r["trial"], r["step"],
		1 if r["practice"] else 0, r["event"], r["object"], r["hand"], r["path"], r["attempt"]])


func _trial_record(s: Dictionary, started: bool) -> Dictionary:
	var trial: Dictionary = s["trial"]
	return {
		"trial_id": trial["id"], "trial_index": s["index"], "attempt": study.attempt,
		"technique": s["technique"], "clutter": s["clutter"], "cell": s["cell"], "practice": s["practice"],
		"pattern": trial["pattern"], "working_set": trial["working_set"], "planned_steps": trial["steps"].size(),
		"started": started, "completed": false, "elapsed_s": 0.0, "steps": [],
	}


func _on_trial_started(s: Dictionary) -> void:
	if enabled:
		_active_trial = _trial_record(s, true)


func _on_step(r: Dictionary) -> void:
	if not enabled:
		return
	var s := study.seg
	var step := r.duplicate()
	for key in ["step_time", "selection_time", "manipulation_time"]:
		step[key + "_s"] = step[key]
		step.erase(key)
	step["tolerance_mm_deg"] = step["tolerance"]
	step.erase("tolerance")
	step["input_mode"] = input_mode
	step["display_mode"] = display_mode
	(_active_trial["steps"] as Array).append(step)
	_active_trial["elapsed_s"] = study.trial_clock
	_pending_steps.append(",".join(PackedStringArray([
		session["participant"], session["group"], s["technique"], s["clutter"], s["cell"],
		r["trial_id"], str(s["index"]), "1" if s["practice"] else "0", str(r["step"]), r["brick"], r["slot"],
		"%.4f" % r["step_time"], "%.4f" % r["selection_time"], "%.4f" % r["manipulation_time"],
		str(r["wrong_grabs"]), str(r["regrabs"]), str(r["proxies_created"]), str(r["proxies_standing"]),
		"%.2f" % r["distance_mm"], "%.2f" % r["angle_deg"], "%.2f" % r["angle_raw_deg"], "%d" % int(r["tolerance"]),
		input_mode, display_mode,
		str(r["attempt"]), str(r["use"]), r["target_path"],
		str(r["wrong_selections"]), str(r["nontarget_touches"]), str(r["outside_releases"]),
		"%.3f" % r["tracking_lost_s"], "%.1f" % r["fps_mean"], "%.1f" % r["fps_min"],
		"%.4f" % r["shelf_distance_m"], "%.4f" % r["shelf_pick_span_deg"],
	])))


## Restarted, skipped and aborted trials keep their finished steps, marked trial_completed = 0.
func _on_trial_finished(s: Dictionary, completed: bool) -> void:
	if not enabled:
		return
	if _active_trial.is_empty():
		# An experimenter can skip or restart from the ready screen, before the clock starts.
		_active_trial = _trial_record(s, false)
	_close_attempt(completed)
	flush()


func _close_attempt(completed := false) -> void:
	if not _active_trial.is_empty():
		_update_elapsed()
		_active_trial["completed"] = completed
		(_results["trials"] as Array).append(_active_trial)
		_active_trial = {}
	_settle_pending(completed)


func _update_elapsed() -> void:
	if not _active_trial.is_empty() and is_instance_valid(study):
		_active_trial["elapsed_s"] = study.trial_clock


func _settle_pending(completed: bool) -> void:
	for row in _pending_steps:
		_steps.append(row + ("," + ("1" if completed else "0")))
	_pending_steps.clear()


func _process(delta: float) -> void:
	if not enabled or study.is_suspended():
		return
	if study.state != Study.State.STEP and study.state != Study.State.STEP_DONE:
		return
	_pose_timer += delta
	var period := 1.0 / PPConfig.POSE_RATE_HZ
	if _pose_timer < period:
		return
	_pose_timer = fmod(_pose_timer, period)
	_pose("head", camera.global_transform)
	for h in hands:
		_pose(h + "_hand", (hands[h] as HandInput).grab_transform())
	for p in proxies.proxies:
		if is_instance_valid(p):
			_pose("proxy_" + p.source.object_id, p.global_transform)


func _pose(obj: String, xf: Transform3D) -> void:
	var q := xf.basis.orthonormalized().get_rotation_quaternion()
	var o := xf.origin
	_poses.append("%.4f,%s,%d,%d,%s,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f" % [study.session_clock,
		study.seg.get("trial", {}).get("id", ""), study.step_index + 1, 1 if study.seg.get("practice", false) else 0,
		obj, o.x, o.y, o.z, q.x, q.y, q.z, q.w])


## Checkpoint the results and append buffered diagnostic rows.
func flush() -> void:
	if not enabled:
		return
	_update_elapsed()
	_results["in_progress"] = null if _active_trial.is_empty() else _active_trial
	_write_results(dir.path_join(RESULTS_FILE), _results)
	_append("events.csv", _events)
	_append("steps.csv", _steps)
	_append("poses.csv", _poses)
	_events.clear()
	_steps.clear()
	_poses.clear()


## Replace the checkpoint only after the complete JSON has been written next to it.
func _write_results(path: String, data: Dictionary) -> bool:
	var temporary_path := path + ".tmp"
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		push_error("ProxyPile: cannot open results checkpoint %s (%s)" % [temporary_path, error_string(FileAccess.get_open_error())])
		return false
	var stored := file.store_string(JSON.stringify(data, "  ") + "\n")
	file.flush()
	var error := file.get_error()
	file.close()
	if not stored or error != OK:
		push_error("ProxyPile: could not write results checkpoint %s" % temporary_path)
		return false
	error = DirAccess.rename_absolute(temporary_path, path)
	if error != OK:
		push_error("ProxyPile: could not replace results checkpoint %s (%s)" % [path, error_string(error)])
	return error == OK


func _append(file: String, rows: PackedStringArray) -> void:
	if rows.is_empty():
		return
	_write(dir.path_join(file), "\n".join(rows) + "\n", true)


func _write(path: String, text: String, append: bool) -> void:
	var f: FileAccess
	if append and FileAccess.file_exists(path):
		f = FileAccess.open(path, FileAccess.READ_WRITE)
		if f != null:
			f.seek_end()
	else:
		f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("ProxyPile: cannot write %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return
	f.store_string(text)
	f.close()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		# A paused trial may continue after resume. Checkpoint its pending step results separately.
		flush()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		# A trial cut off by closing the app never completed.
		if enabled:
			_close_attempt()
		flush()
