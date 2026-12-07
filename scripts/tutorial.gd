class_name Tutorial
extends Node
## Guided tutorial before each proxy block: the same room with only 2 bricks on the shelf
## and step-by-step prompts for select, create, manipulate and release.
## Permanent mode adds parking, touch regrab and fly-to-hand.

const BRICKS := ["B03", "B05"] # orange 1x4, purple 2x2: easy to tell apart
## A tiny two-part model per technique (data/trials.json "tutorial", drawn in
## tools/generate_trials.gd): 2 bricks x 2 placements, the first fully guided.
## Placement 3 reuses the orange 1x4 (in P, its parked copy flies back).

var study: Study
var workshop: Workshop
var proxies: ProxyManager
var ui: StudyUI
var technique := "T"
var stages: Array[String] = []
var stage := 0
var round := 0 # which placement (index into placements())
var _wait_t := 0.0
var _diag_t := 0.0
signal diag(row: Dictionary)


func placements(tech: String) -> Array:
	return study.trials["tutorial"][tech]["steps"]


func pattern(tech: String) -> String:
	return study.trials["tutorial"][tech]["pattern"]


func setup(p_study: Study, p_ui: StudyUI) -> void:
	study = p_study
	workshop = study.workshop
	proxies = study.proxies
	ui = p_ui
	study.tutorial = self


func begin(tech: String) -> void:
	technique = tech
	stages = ["anchor"]
	if tech == "P":
		stages.append_array(["park_anchor", "touch_anchor"])
	stages.append_array(["brick", "move", "release"])
	if tech == "P":
		# Placement 3 re-uses the orange brick: its parked copy flies back when selected.
		stages.append_array(["park_note", "place", "fly", "place", "place"])
	else:
		stages.append_array(["place", "place", "place"])
	stages.append("done")
	stage = 0
	round = 0
	proxies.clear_all()
	workshop.reset_bricks()
	workshop.house.clear_assembly()
	for b in workshop.bricks:
		b.visible = BRICKS.has(b.object_id)
	proxies.active = true
	_setup_round()


func _setup_round() -> void:
	for b in workshop.bricks:
		b.set_task_halo(Color(0, 0, 0, 0))
	var placement: Dictionary = placements(technique)[round]
	var brick: Brick = workshop.bricks_by_id[placement["brick"]]
	study.target = brick
	study.goal_local = House.goal_transform(placement)
	study.in_zone = false
	study._closest = Vector2(INF, INF)
	workshop.house.set_task_halo(PPConfig.HALO_ANCHOR)
	brick.set_task_halo(PPConfig.HALO_TARGET)
	workshop.ghost.show_at(brick.shape, study.goal_local)


func _process(delta: float) -> void:
	if study.state != Study.State.TUTORIAL or study.is_suspended():
		return
	var t := study.target
	if t != null and workshop.ghost.visible:
		study.update_zone()
	var name := stages[stage]
	if name == "move" and study.in_zone:
		_advance()
	if _wait_t > 0.0:
		_wait_t -= delta
		if _wait_t <= 0.0:
			_advance()
	var text := _prompt(name)
	if ["brick", "move", "release", "place"].has(name) and proxies.house_proxy() == null:
		text = "%s hand: point at the yellow baseplate and %s again.\nKeep the baseplate copy in your %s hand while you place the brick." % [
			proxies.other_hand().to_upper(), _grab_verb(), proxies.other_hand().to_upper()]
	ui.set_prompt(text)
	var done := name == "done"
	var count := placements(technique).size()
	ui.status.set_text("%s\nTutorial · %s\n%s" % [PPConfig.TECHNIQUE_NAMES[technique], pattern(technique),
		"%s complete!" % pattern(technique) if done else "Part %d of 2 · step %d of %d" % [
			1 if round < count / 2 else 2, round + 1, count]])
	_diag_t -= delta
	if _diag_t <= 0.0:
		_diag_t = 0.5
		_diagnose(name)


func _grab_verb() -> String:
	return "pinch and hold" if (study.hands["left"] as HandInput).mode == HandInput.Mode.HANDS else "hold the trigger"


func _prompt(name: String) -> String:
	var np := proxies.other_hand().to_upper()
	var pr := proxies.preferred_hand.to_upper()
	var grab := _grab_verb()
	var mode_name: String = PPConfig.TECHNIQUE_NAMES[technique]
	match name:
		"anchor":
			return "Tutorial: %s\n%s hand: point at the yellow baseplate on the table and %s.\nA small copy appears in your %s hand. Keep holding it." % [mode_name, np, grab, np]
		"park_anchor":
			return "Let go of the baseplate copy in your %s hand.\nIn this mode it stays floating in the air (cyan outline)." % np
		"touch_anchor":
			return "%s hand: reach to the floating baseplate copy and %s to take it again." % [np, grab]
		"brick":
			return "Keep holding the baseplate in your %s hand.\n%s hand: point at the red brick on the shelf and %s." % [np, pr, grab]
		"move":
			return "Move the small brick in your %s hand onto the white ghost on the small baseplate in your %s hand.\nThe real brick on the table follows. Release when the outline turns blue." % [pr, np]
		"release":
			return "Blue: release the brick in your %s hand now." % pr if study.in_zone else "Not blue yet: move the brick back onto the white ghost."
		"park_note":
			return "Move the plate aside. The snapped brick goes with it. The cyan proxy floats where you released it."
		"place":
			var t := "Now the %s brick to its new white ghost, on your own:\nbaseplate in your %s hand, brick in your %s hand, release when blue." % [
				study.target.shape, np, pr]
			if round == placements(technique).size() / 2:
				t = "Base done! Part 2 finishes the %s with the same two bricks.\n" % pattern(technique) + t
			if technique == "T" and round == 1:
				t += "\nCopies disappear when you let go: grab again as often as you like."
			return t
		"fly":
			return "With your %s hand, touch or point at the parked 1×4 proxy and %s.\nFind the cyan proxy where you last released it." % [pr, grab]
		"done":
			return "You built the %s!\nEvery build works like this: part 1 makes the base, part 2 reuses the same bricks to finish it.\nNext up: one practice build with 6 placements.\nPress A to continue." % pattern(technique)
	return ""


## Two lines a second into the session's tutorial.csv (diagnostics only, not study data).
func _diagnose(name: String) -> void:
	var l: Proxy = proxies.held["left"]
	var r: Proxy = proxies.held["right"]
	var e := study.last_errors
	diag.emit({
		"stage": name, "technique": technique,
		"left": l.source.object_id if l != null else "", "right": r.source.object_id if r != null else "",
		"house_proxy": proxies.house_proxy() != null,
		"target": study.target.object_id if study.target != null else "",
		"err_mm": e.x, "err_deg": e.y, "err_raw_deg": e.z,
		"closest_mm": study._closest.x, "closest_deg": study._closest.y, "in_zone": study.in_zone,
	})


func _advance() -> void:
	var prev := stages[stage]
	stage = mini(stage + 1, stages.size() - 1)
	_wait_t = 0.0
	if stages[stage] == "park_note":
		_wait_t = 3.0
	# A new placement starts with "place", or with "fly" (whose "place" continues the same placement).
	if stages[stage] == "fly" or (stages[stage] == "place" and prev != "fly"):
		round += 1
		_setup_round()
	if stages[stage] == "done":
		workshop.ghost.hide_ghost()
		study.cue.hide_cue()
		workshop.house.set_task_halo(Color(0, 0, 0, 0))
		for b in workshop.bricks:
			b.set_task_halo(Color(0, 0, 0, 0))


func _placed() -> void:
	proxies.commit_placement(study.target, study.goal_local)
	study.cue.hide_cue()
	study._click.play()
	for h in study.hands:
		(study.hands[h] as HandInput).haptic(0.8, 0.12)
	workshop.ghost.hide_ghost()
	study.target.set_task_halo(Color(0, 0, 0, 0))


func on_proxy_event(event: String, object_id: String, hand: String, path: String) -> void:
	var name := stages[stage]
	diag.emit({"stage": name, "technique": technique, "event": event, "object": object_id, "hand": hand, "path": path})
	match name:
		"anchor":
			if event == "grab" and object_id == "baseplate":
				_advance()
		"park_anchor":
			if event == "release" and object_id == "baseplate":
				_advance()
		"touch_anchor":
			if event == "grab" and object_id == "baseplate" and path == "touch":
				_advance()
		"brick":
			if event == "grab" and object_id == study.target.object_id:
				_advance()
		"move", "release":
			if event == "release" and object_id == study.target.object_id:
				study.update_zone()
				if study.in_zone:
					_placed()
					_advance()
				elif name == "release":
					stage = stages.find("move")
		"place":
			if event == "release" and object_id == study.target.object_id:
				study.update_zone()
				if study.in_zone:
					_placed()
					_advance()
		"fly":
			if event == "grab" and object_id == study.target.object_id:
				_advance()


func confirm() -> void:
	if stages[stage] != "done":
		return
	proxies.clear_all()
	study.cue.hide_cue()
	for b in workshop.bricks:
		b.visible = true
	workshop.reset_bricks()
	study.target = null
	study.tutorial_done()
