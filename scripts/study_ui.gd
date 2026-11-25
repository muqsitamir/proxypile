class_name StudyUI
extends Node3D
## World-locked Label3D panels: the status panel above the build table and a prompt panel.

var study: Study
var status: Label3D
var prompt: Label3D


func _ready() -> void:
	status = _label(Vector3(0, PPConfig.TABLE_TOP + 0.55, -PPConfig.TABLE_DISTANCE), 48)
	prompt = _label(Vector3(0, 1.25, -2.0), 40)


func _label(pos: Vector3, size: int) -> Label3D:
	var l := Label3D.new()
	l.position = pos
	l.font_size = size
	l.pixel_size = 0.0012 * pos.length() / 2.0
	l.outline_size = 8
	l.modulate = Color(1, 1, 1)
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.width = 1200
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.shaded = false
	l.double_sided = true
	l.no_depth_test = true
	l.render_priority = 10
	l.outline_render_priority = 9
	add_child(l)
	return l


func setup(p_study: Study) -> void:
	study = p_study
	study.state_changed.connect(refresh)
	refresh()


func _process(_delta: float) -> void:
	# Step counter changes without a state change.
	if study != null and study.state == Study.State.STEP:
		refresh()


func refresh() -> void:
	var s := study.seg
	var tech: String = PPConfig.TECHNIQUE_NAMES.get(s.get("technique", ""), "")
	status.text = ""
	prompt.text = ""
	match study.state:
		Study.State.READY, Study.State.STEP, Study.State.STEP_DONE:
			var lines := [tech]
			lines.append(("Practice %d of %d" if s["practice"] else "Trial %d of %d") % [s["index"], s["count"]])
			if study.state != Study.State.READY:
				lines.append("Step %d of %d" % [study.step_index + 1, study.steps().size()])
			status.text = "\n".join(lines)
			if study.state == Study.State.READY:
				prompt.text = "Press A when ready"
		Study.State.BREAK:
			prompt.text = "Take off the headset for a short questionnaire.\n\n(Experimenter: press A to continue)"
		Study.State.END:
			prompt.text = "Session complete. Thank you!"
	if study.paused:
		prompt.text = "Paused"
