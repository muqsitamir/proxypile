class_name Tutorial
extends Node
## Guided tutorial before each proxy block: the same room with only 2 bricks on the shelf
## and step-by-step prompts for select, create, manipulate and release. Not logged.
## Permanent mode adds parking, touch regrab and fly-to-hand.

const BRICKS := ["B03", "B05"] # orange 1x4, purple 2x2: easy to tell apart
const SLOTS := ["T09", "W02"]

var study: Study
var workshop: Workshop
var proxies: ProxyManager
var ui: StudyUI
var technique := "T"
var stages: Array[String] = []
var stage := 0
var round := 0 # which of the 2 bricks
var _wait_t := 0.0
var _diag_t := 0.0
signal diag(row: Dictionary)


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
		stages.append_array(["park_note"])
	stages.append_array(["second"])
	if tech == "P":
		stages.append_array(["fly"])
	stages.append("done")
	stage = 0
	round = 0
	proxies.clear_all()
	workshop.reset_bricks()
	for b in workshop.bricks:
		b.visible = BRICKS.has(b.object_id)
	proxies.active = true
	_setup_round()


func _setup_round() -> void:
	for b in workshop.bricks:
		b.set_task_halo(Color(0, 0, 0, 0))
	var brick: Brick = workshop.bricks_by_id[BRICKS[round]]
	if round == 0 or study.target != brick:
		brick.reset_home()
	study.target = brick
	study.slot_id = SLOTS[round]
	study.in_zone = false
	study._closest = Vector2(INF, INF)
	workshop.house.set_task_halo(PPConfig.HALO_ANCHOR)
	brick.set_task_halo(PPConfig.HALO_TARGET)
	workshop.ghost.show_at(brick.shape, workshop.house.slot_by_id(study.slot_id)["xform"])


func _process(delta: float) -> void:
	if study.state != Study.State.TUTORIAL or study.paused:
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
	if ["brick", "move", "release", "second"].has(name) and proxies.house_proxy() == null:
		text = "%s hand: point at the yellow baseplate and %s again.\nKeep the baseplate copy in your %s hand while you place the brick." % [
			proxies.other_hand().to_upper(), _grab_verb(), proxies.other_hand().to_upper()]
	ui.set_prompt(text)
	_diag_t -= delta
	if _diag_t <= 0.0:
		_diag_t = 0.5
		_diagnose(name)


func _grab_verb() -> String:
	return "pinch and hold" if (study.hands["left"] as HandInput).mode == HandInput.Mode.HANDS else "hold grip"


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
			return "Placed! The brick copy also stays in the air.\nAll copies are cleared at the end of each trial."
		"second":
			var t := "Now the purple brick, on your own:\nbaseplate in your %s hand, brick in your %s hand, release when blue." % [np, pr]
			if technique == "T":
				t += "\nCopies disappear when you let go: grab again as often as you like."
			return t
		"fly":
			return "%s hand: point at the orange brick again and %s:\nits floating copy flies back to your hand." % [pr, grab]
		"done":
			return "Tutorial done.\nPress A to start the practice trials."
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
	stage = mini(stage + 1, stages.size() - 1)
	_wait_t = 0.0
	if stages[stage] == "park_note":
		_wait_t = 3.0
	if stages[stage] == "second":
		round = 1
		_setup_round()
	if stages[stage] == "done":
		workshop.ghost.hide_ghost()
		study.cue.hide_cue()
		workshop.house.set_task_halo(Color(0, 0, 0, 0))
		for b in workshop.bricks:
			b.set_task_halo(Color(0, 0, 0, 0))


func _placed() -> void:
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
				if study.in_zone:
					_placed()
					_advance()
				elif name == "release":
					stage = stages.find("move")
		"second":
			if event == "release" and object_id == study.target.object_id and study.in_zone:
				_placed()
				_advance()
		"fly":
			if event == "fly_to_hand" and object_id == BRICKS[0]:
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
