class_name PilotLog
extends Node
## Writes one JSON file per pilot run to user://pilot_logs/: every proxy event, one record
## per step (time to select, total time, far selections, mini-copy regrabs, wrong grabs,
## misses, pose error) and a summary per part (dish).
## On the Quest that is the app's private storage (read it with adb run-as, see README).

## Parts in one run; a new file starts after this many.
var parts_per_run := 4
## Extra fields stored at the top of every file (pour tolerance, layout ...).
var meta := {}
var path := ""
var _data := {}
var _part := {}
var _t0 := 0


## `info` describes the part (technique, clutter, dish, preferred_hand ...).
func begin_part(info: Dictionary) -> void:
	if _data.is_empty() or _data["parts"].size() >= parts_per_run:
		_new_file()
	_part = info.duplicate()
	_part["start_ms"] = Time.get_ticks_msec() - _t0
	_part["steps"] = []
	_part["events"] = []
	_data["parts"].append(_part)
	_save()


func event(name: String, object_id: String, hand: String, path_kind: String) -> void:
	if _part.is_empty():
		return
	(_part["events"] as Array).append({"ms": Time.get_ticks_msec() - _t0, "event": name, "object": object_id,
		"hand": hand, "path": path_kind})


func step_done(record: Dictionary) -> void:
	if _part.is_empty():
		return
	var r := record.duplicate()
	r["start_ms"] = int(r["start_ms"]) - _t0
	(_part["steps"] as Array).append(r)
	print("Pilot: %s %s step %d %s %.2f s (select %.2f s), far=%d touch=%d parked_ray=%d wrong=%d misses=%d" % [
		r["technique"], r.get("clutter", ""), r["step"], r["item"], r["time_s"], r["selected_s"], r["far_selections"],
		r["touch_grabs"], r["parked_ray_grabs"], r["wrong_grabs"], r["misses"]])
	_save()


## Totals for the finished part (also stored in the file).
func end_part() -> Dictionary:
	var steps: Array = _part.get("steps", [])
	var sum := {"technique": _part.get("technique", ""), "clutter": _part.get("clutter", ""), "dish": _part.get("dish", ""),
		"steps": steps.size(), "time_s": 0.0, "select_s": 0.0, "far_selections": 0, "touch_grabs": 0,
		"parked_ray_grabs": 0, "wrong_grabs": 0, "misses": 0, "reuse_time_s": 0.0, "first_time_s": 0.0}
	for s: Dictionary in steps:
		sum["time_s"] += float(s["time_s"])
		sum["select_s"] += maxf(float(s["selected_s"]), 0.0)
		for k in ["far_selections", "touch_grabs", "parked_ray_grabs", "wrong_grabs", "misses"]:
			sum[k] += int(s[k])
		if s["reuse"]:
			sum["reuse_time_s"] += float(s["time_s"])
		else:
			sum["first_time_s"] += float(s["time_s"])
	_part["summary"] = sum
	print("Pilot: part done %s" % JSON.stringify(sum))
	_save()
	return sum


func _new_file() -> void:
	_t0 = Time.get_ticks_msec()
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	DirAccess.make_dir_recursive_absolute("user://pilot_logs")
	path = "user://pilot_logs/kitchen_%s.json" % stamp
	_data = {"app_version": PPConfig.BUILD_VERSION, "started": Time.get_datetime_string_from_system(), "parts": []}
	_data.merge(meta)


func _save() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("Pilot: could not write %s" % path)
		return
	f.store_string(JSON.stringify(_data, "  "))
	f.close()
