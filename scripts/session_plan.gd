class_name SessionPlan
extends RefCounted
## Turns trials.json + participant ID into the ordered list of things to run.
##
## Group order (from the participant ID) gives four cells, two per proxy technique.
## Each technique block: tutorial, practice (2 Low + 1 High, flagged practice),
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
		var practice: Array = techs[tech]["practice"]
		for i in practice.size():
			segments.append(_trial_seg(tech, "practice", practice[i], i + 1, practice.size(), true))
		for c in 2:
			var cell_index := block * 2 + c
			var clutter: String = order[cell_index][1]
			var list: Array = (techs[tech][clutter] as Array).duplicate()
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
	return {
		"type": "trial", "technique": tech, "cell": "%s-%s" % [tech, clutter],
		"clutter": trial["clutter"], "practice": practice, "trial": trial,
		"index": index, "count": count,
	}
