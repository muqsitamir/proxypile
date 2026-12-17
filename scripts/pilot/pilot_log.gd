class_name PilotLog
extends Node
## Writes the files of one pilot run to user://pilot_logs/ (kitchen_<time>_<kind>...):
## - .json: run info, every event, one record per step and a summary per part (dish),
## - _steps.csv: the step records as a table (STEP_COLUMNS),
## - _poses.csv: head, both controllers and the target item at 30 Hz while a step runs.
## On the Quest that is the app's private storage (tools/pull_logs.sh copies it off).

## Extra fields stored at the top of every file (pour tolerance, layout ...).
var meta := {}
var path := ""
var _data := {}
var _part := {}
var _t0 := 0
var _steps_csv: FileAccess
var _poses_csv: FileAccess
var _survey_csv: FileAccess

## Columns of _survey.csv: one row per answered question.
const SURVEY_COLUMNS := ["run", "position", "dish", "technique", "clutter", "question", "value", "label", "seconds",
	"changes"]

## Columns of _steps.csv (missing values are left empty).
const STEP_COLUMNS := ["run", "position", "technique", "clutter", "dish", "step", "item", "reuse", "start_ms",
	"time_s", "selected_s", "manip_s", "first_hover_s", "target_path", "far_selections", "parked_ray_grabs",
	"touch_grabs", "target_grabs", "pot_grabs", "wrong_grabs", "empty_clicks", "empty_click_deg_mean",
	"pot_empty_clicks", "wrong_hand", "misses", "auto_pour", "pos_error_mm", "angle_error_deg", "copies_standing",
	"target_had_copy", "pot_had_copy", "shelf_distance_m", "target_span_deg", "tracking_lost_s", "fps_mean",
	"fps_min", "fish_clicks"]


## `info` describes the part (technique, clutter, dish, preferred_hand ...).
func begin_part(info: Dictionary) -> void:
	if _data.is_empty():
		_new_file()
	_part = info.duplicate()
	_part["start_ms"] = Time.get_ticks_msec() - _t0
	_part["steps"] = []
	_part["events"] = []
	_data["parts"].append(_part)
	_save()


## Starts a new file for a run (tutorial or trial); `info` is stored at the top (kind,
## seed, order ...).
func new_run(info: Dictionary) -> void:
	_new_file(info)


## `extra` adds fields to the event (step, target, miss angle ...).
func event(name: String, object_id: String, hand: String, path_kind: String, extra := {}) -> void:
	if _part.is_empty():
		return
	var e := {"ms": Time.get_ticks_msec() - _t0, "event": name, "object": object_id, "hand": hand, "path": path_kind}
	e.merge(extra)
	(_part["events"] as Array).append(e)


## One long-format row per tracked thing (head, left, right, target ...) while a step runs.
func pose(step_info: String, what: String, xf: Transform3D) -> void:
	if _poses_csv == null:
		return
	var q := xf.basis.orthonormalized().get_rotation_quaternion()
	var o := xf.origin
	_poses_csv.store_line("%d,%s,%s,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f" % [Time.get_ticks_msec() - _t0, step_info, what,
		o.x, o.y, o.z, q.x, q.y, q.z, q.w])


func step_done(record: Dictionary) -> void:
	if _part.is_empty():
		return
	var r := record.duplicate()
	r["start_ms"] = int(r["start_ms"]) - _t0
	(_part["steps"] as Array).append(r)
	if _steps_csv != null:
		var row := []
		for c in STEP_COLUMNS:
			var v = r.get(c, "")
			if v is float:
				v = snappedf(v, 0.001)
			elif v is bool:
				v = 1 if v else 0
			row.append(str(v).replace(",", ";"))
		_steps_csv.store_line(",".join(row))
	print("Pilot: %s %s step %d %s %.2f s (select %.2f s), far=%d touch=%d parked_ray=%d wrong=%d misses=%d" % [
		r["technique"], r.get("clutter", ""), r["step"], r["item"], r["time_s"], r["selected_s"], r["far_selections"],
		r["touch_grabs"], r["parked_ray_grabs"], r["wrong_grabs"], r["misses"]])
	_save()


## Totals for the finished part (also stored in the file).
func end_part() -> Dictionary:
	var steps: Array = _part.get("steps", [])
	var sum := {"technique": _part.get("technique", ""), "clutter": _part.get("clutter", ""), "dish": _part.get("dish", ""),
		"steps": steps.size(), "time_s": 0.0, "select_s": 0.0, "far_selections": 0, "touch_grabs": 0,
		"parked_ray_grabs": 0, "wrong_grabs": 0, "misses": 0, "empty_clicks": 0, "pot_empty_clicks": 0,
		"wrong_hand": 0, "pot_grabs": 0, "target_grabs": 0, "manip_s": 0.0, "tracking_lost_s": 0.0,
		"reuse_time_s": 0.0, "first_time_s": 0.0, "reuse_select_s": 0.0, "first_select_s": 0.0}
	for s: Dictionary in steps:
		sum["time_s"] += float(s["time_s"])
		sum["select_s"] += maxf(float(s["selected_s"]), 0.0)
		for k in ["far_selections", "touch_grabs", "parked_ray_grabs", "wrong_grabs", "misses", "empty_clicks",
				"pot_empty_clicks", "wrong_hand", "pot_grabs", "target_grabs"]:
			sum[k] += int(s.get(k, 0))
		sum["manip_s"] += float(s.get("manip_s", 0.0))
		sum["tracking_lost_s"] += float(s.get("tracking_lost_s", 0.0))
		if s["reuse"]:
			sum["reuse_time_s"] += float(s["time_s"])
			sum["reuse_select_s"] += maxf(float(s["selected_s"]), 0.0)
		else:
			sum["first_time_s"] += float(s["time_s"])
			sum["first_select_s"] += maxf(float(s["selected_s"]), 0.0)
	_part["summary"] = sum
	print("Pilot: part done %s" % JSON.stringify(sum))
	_save()
	return sum


## In-headset questionnaire answers for the dish at `position` (1-based), stored in that
## part as "survey" and as rows of _survey.csv. `answers`: key -> {value, label, seconds, changes}.
func survey(position: int, answers: Dictionary) -> void:
	var part := {}
	for pt: Dictionary in _data.get("parts", []):
		if int(pt.get("position", -1)) == position:
			part = pt
	part["survey"] = answers
	_survey_rows(str(position), part, answers)
	_save()


## Answers to the end-of-trial preference questions (stored at the top as "preferences").
func preferences(answers: Dictionary) -> void:
	_data["preferences"] = answers
	_survey_rows("end", {}, answers)
	_save()


func _survey_rows(position: String, part: Dictionary, answers: Dictionary) -> void:
	if _survey_csv == null and path != "":
		_survey_csv = FileAccess.open(path.trim_suffix(".json") + "_survey.csv", FileAccess.WRITE)
		if _survey_csv != null:
			_survey_csv.store_line(",".join(SURVEY_COLUMNS))
	if _survey_csv == null:
		return
	for key: String in answers:
		var a: Dictionary = answers[key]
		_survey_csv.store_line(",".join([_data.get("kind", ""), position, part.get("dish", ""), part.get("technique", ""),
			part.get("clutter", ""), key, a["value"], a["label"], a["seconds"], a["changes"]].map(func(v) -> String: return str(v))))
	_survey_csv.flush()


func _new_file(info := {}) -> void:
	_steps_csv = null
	_poses_csv = null
	_survey_csv = null
	_t0 = Time.get_ticks_msec()
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	DirAccess.make_dir_recursive_absolute("user://pilot_logs")
	path = "user://pilot_logs/kitchen_%s%s.json" % [stamp, "_" + str(info["kind"]) if info.has("kind") else ""]
	_data = {"app_version": PPConfig.BUILD_VERSION, "started": Time.get_datetime_string_from_system(),
		"device": OS.get_model_name(), "os": OS.get_name(), "parts": []}
	_data.merge(meta)
	_data.merge(info)
	var base := path.trim_suffix(".json")
	_steps_csv = FileAccess.open(base + "_steps.csv", FileAccess.WRITE)
	if _steps_csv != null:
		_steps_csv.store_line(",".join(STEP_COLUMNS))
	_poses_csv = FileAccess.open(base + "_poses.csv", FileAccess.WRITE)
	if _poses_csv != null:
		_poses_csv.store_line("ms,run_step,what,px,py,pz,qx,qy,qz,qw")


func _save() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("Pilot: could not write %s" % path)
		return
	f.store_string(JSON.stringify(_data, "  "))
	f.close()
	if _steps_csv != null:
		_steps_csv.flush()
	if _poses_csv != null:
		_poses_csv.flush()
