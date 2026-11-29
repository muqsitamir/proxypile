class_name SessionPlan
extends RefCounted
## Turns trials.json + participant ID into the ordered list of things to run.
##
## Group order (from the participant ID) gives four cells, two per proxy technique.
## Each technique block: tutorial, one six-placement practice build,
## then its two timed cells, each followed by a questionnaire break.
## Trial order within a timed cell is shuffled with a seed from the participant ID.

const TRIALS_PATH := "res://data/trials.json"

var participant := 1
var group := "A"
var segments: Array[Dictionary] = []


static func load_trials() -> Dictionary:
	var f := FileAccess.open(TRIALS_PATH, FileAccess.READ)
	if f == null:
		push_error("ProxyPile: cannot open %s" % TRIALS_PATH)
		return {}
	return JSON.parse_string(f.get_as_text())


func build(p_participant: int, trials: Dictionary) -> void:
	participant = p_participant
	group = PPConfig.group_for(participant)
	segments.clear()
	var order: Array = PPConfig.GROUP_ORDERS[group]
	var techs: Dictionary = trials["techniques"]
	for block in 2:
		var tech: String = order[block * 2][0]
		segments.append({"type": "tutorial", "technique": tech})
		# Swap pattern banks after each complete four-group order cycle.
		var bank := tech
		if trials.get("version", 0) >= 3 and ((participant - 1) / 4) % 2 == 1:
			bank = "P" if tech == "T" else "T"
		var practice: Array = techs[bank]["practice"]
		for i in practice.size():
			segments.append(_trial_seg(tech, "practice", practice[i], i + 1, practice.size(), true))
		for c in 2:
			var cell_index := block * 2 + c
			var clutter: String = order[cell_index][1]
			var list: Array = (techs[bank][clutter] as Array).duplicate()
			var rng := RandomNumberGenerator.new()
			rng.seed = participant * 1000 + cell_index
			for i in range(list.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var t = list[i]
				list[i] = list[j]
				list[j] = t
			for i in list.size():
				segments.append(_trial_seg(tech, clutter, list[i], i + 1, list.size(), false))
			segments.append({"type": "break", "technique": tech, "cell": "%s-%s" % [tech, clutter],
				"last": cell_index == 3})


func _trial_seg(tech: String, clutter: String, trial: Dictionary, index: int, count: int, practice: bool) -> Dictionary:
	trial = trial.duplicate()
	trial["id"] = tech + str(trial["id"]).substr(1)
	return {
		"type": "trial", "technique": tech, "cell": "%s-%s" % [tech, clutter],
		"clutter": trial["clutter"], "practice": practice, "trial": trial,
		"index": index, "count": count,
	}


## Group the real session segments for direct access from the Test picker.
func test_scenarios() -> Array[Dictionary]:
	var groups := {}
	for i in segments.size():
		var segment := segments[i]
		var technique: String = PPConfig.TECHNIQUE_NAMES[segment["technique"]]
		var title := ""
		var detail := ""
		match segment["type"]:
			"tutorial":
				title = "%s · Tutorial" % technique
			"trial":
				var trial: Dictionary = segment["trial"]
				if segment["practice"]:
					title = "%s · Practice" % technique
				else:
					title = "%s · Timed %s" % [technique, segment["clutter"]]
				detail = "%s · %d placements" % [trial["pattern"], trial["steps"].size()]
			"break":
				title = "Questionnaire break"
				detail = "After %s" % segment["cell"]
		if not groups.has(title):
			groups[title] = []
		groups[title].append({"index": i, "detail": detail})
	groups["Session complete"] = [{"index": segments.size(), "detail": ""}]
	var scenarios: Array[Dictionary] = []
	for title: String in groups:
		scenarios.append({"title": title, "options": groups[title]})
	return scenarios
