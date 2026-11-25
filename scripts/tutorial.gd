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
	workshop.house.set_task_halo(PPConfig.HALO_ANCHOR)
	brick.set_task_halo(PPConfig.HALO_TARGET)
	workshop.ghost.show_at(brick.shape, workshop.house.slot_by_id(study.slot_id)["xform"])


func _process(delta: float) -> void:
	if study.state != Study.State.TUTORIAL or study.paused:
		return
	var t := study.target
	if t != null and workshop.ghost.visible:
		study.last_errors = Study.pose_errors(t, workshop.house.slot_world(study.slot_id))
		var z := study.last_errors.x < PPConfig.ACCEPT_POS_MM and study.last_errors.y < PPConfig.ACCEPT_ANGLE_DEG
		if z != study.in_zone:
			study.in_zone = z
			t.set_task_halo(PPConfig.HALO_IN_ZONE if z else PPConfig.HALO_TARGET)
	var name := stages[stage]
	if name == "move" and study.in_zone:
		_advance()
	if _wait_t > 0.0:
		_wait_t -= delta
		if _wait_t <= 0.0:
			_advance()
	ui.prompt.set_text(_prompt(name))


func _prompt(name: String) -> String:
	var nonpref := proxies.other_hand()
	var pref := proxies.preferred_hand
	var grab := "pinch" if (study.hands["left"] as HandInput).mode == HandInput.Mode.HANDS else "press grip"
	var mode_name: String = PPConfig.TECHNIQUE_NAMES[technique]
	match name:
		"anchor":
			return "Tutorial: %s\nPoint your %s-hand ray at the yellow baseplate on the table and %s.\nA small copy appears in your hand." % [mode_name, nonpref, grab]
		"park_anchor":
			return "Let go of the baseplate copy.\nIn this mode it stays in the air (cyan outline)."
		"touch_anchor":
			return "Grab the floating copy again by reaching to it and %s." % grab
		"brick":
			return "Point your %s-hand ray at the red brick on the shelf and %s." % [pref, grab]
		"move":
			return "Move the brick copy onto the grey ghost on the small baseplate.\nThe real brick follows. Its outline turns blue when it is close enough."
		"release":
			return "Let go of the brick to place it." if study.in_zone else "Bring it back until the outline is blue, then let go."
		"park_note":
			return "Placed! The brick copy also stays in the air.\nAll copies are cleared at the end of each trial."
		"second":
			if technique == "T":
				return "Now the purple brick, on your own.\nCopies disappear when you let go: grab again as often as you like."
			return "Now the purple brick, on your own."
		"fly":
			return "Point at the orange brick again and %s:\nits floating copy flies back to your hand." % grab
		"done":
			return "Tutorial done.\nPress A to start the practice trials."
	return ""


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
		workshop.house.set_task_halo(Color(0, 0, 0, 0))
		for b in workshop.bricks:
			b.set_task_halo(Color(0, 0, 0, 0))


func _placed() -> void:
	study._click.play()
	for h in study.hands:
		(study.hands[h] as HandInput).haptic(0.8, 0.12)
	workshop.ghost.hide_ghost()
	study.target.set_task_halo(Color(0, 0, 0, 0))


func on_proxy_event(event: String, object_id: String, hand: String, path: String) -> void:
	var name := stages[stage]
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
	for b in workshop.bricks:
		b.visible = true
	workshop.reset_bricks()
	study.target = null
	study.tutorial_done()
