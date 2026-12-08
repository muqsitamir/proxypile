class_name PotionLog
extends Node
## Writes one JSON file per pilot run to user://potion_logs/: every proxy event and one
## record per pour (time, far selections, mini-copy regrabs, errors), plus a summary per part.
## On the Quest that is the app's private storage (read it with adb run-as, see README).

var path := ""
var _data := {}
var _part := {}
var _t0 := 0


func begin_part(technique: String, recipe: String, preferred_hand: String) -> void:
	if _data.is_empty() or _data["parts"].size() >= PotionData.ORDER.size():
		_new_file()
	_part = {"technique": technique, "recipe": recipe, "preferred_hand": preferred_hand,
		"start_ms": Time.get_ticks_msec() - _t0, "steps": [], "events": []}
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
	print("PotionLab: %s step %d %s %.2f s, far=%d touch=%d parked_ray=%d misses=%d" % [r["technique"], r["step"],
		r["ingredient"], r["time_s"], r["far_selections"], r["touch_grabs"], r["parked_ray_grabs"], r["misses"]])
	_save()


## Totals for the finished part (also stored in the file).
func end_part() -> Dictionary:
	var steps: Array = _part.get("steps", [])
	var sum := {"technique": _part.get("technique", ""), "recipe": _part.get("recipe", ""), "time_s": 0.0,
		"far_selections": 0, "touch_grabs": 0, "parked_ray_grabs": 0, "reuse_time_s": 0.0, "first_time_s": 0.0}
	for s: Dictionary in steps:
		sum["time_s"] += float(s["time_s"])
		sum["far_selections"] += int(s["far_selections"])
		sum["touch_grabs"] += int(s["touch_grabs"])
		sum["parked_ray_grabs"] += int(s["parked_ray_grabs"])
		if s["reuse"]:
			sum["reuse_time_s"] += float(s["time_s"])
		else:
			sum["first_time_s"] += float(s["time_s"])
	_part["summary"] = sum
	print("PotionLab: part %s done %s" % [sum["technique"], JSON.stringify(sum)])
	_save()
	return sum


func _new_file() -> void:
	_t0 = Time.get_ticks_msec()
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	DirAccess.make_dir_recursive_absolute("user://potion_logs")
	path = "user://potion_logs/pilot_%s.json" % stamp
	_data = {"app_version": PPConfig.BUILD_VERSION, "started": Time.get_datetime_string_from_system(),
		"pour_tolerance": {"mm": PotionLab.POUR_POS_MM, "deg": PotionLab.POUR_ANGLE_DEG}, "parts": []}


func _save() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("PotionLab: could not write %s" % path)
		return
	f.store_string(JSON.stringify(_data, "  "))
	f.close()
