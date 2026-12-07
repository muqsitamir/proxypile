class_name StudyUI
extends Node3D
## World-locked panels: build status and elapsed timed-trial time above the table,
## a prompt panel in front of the seat, and a dimmer used during questionnaire breaks.

var study: Study
var camera: XRCamera3D
var status: Panel3D
var prompt: Panel3D
var dimmer: MeshInstance3D
var test_banner: Panel3D
var _hint := ""
var _hint_t := 0.0
var _prompt_text := ""
var _shown_second := -1
## Build part shown last (1 = base, 2 = finish); a change to 2 shows a short hint.
var _last_part := 0

func setup(p_study: Study, p_camera: XRCamera3D) -> void:
	study = p_study
	camera = p_camera
	status = Panel3D.new(Vector2(0.75, 0.39), 53)
	add_child(status)
	# Above the build table, facing the seat; scaled up because it is 3 m away.
	status.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.4),
		Vector3(0, PPConfig.TABLE_TOP + 0.62, -PPConfig.TABLE_DISTANCE))
	test_banner = Panel3D.new(Vector2(0.75, 0.085), 43)
	add_child(test_banner)
	test_banner.global_transform = status.global_transform.translated(Vector3(0, 0.35, 0))
	show_test_banner(false)
	prompt = Panel3D.new(Vector2(1.1, 0.46), 44)
	add_child(prompt)
	# Left of the line of sight to the table (the shelf is on the right), facing the seat.
	var ppos := Vector3(-0.85, 1.25, -1.7)
	prompt.global_transform = Transform3D(Basis.looking_at(Vector3(0, 1.2, 0) - ppos, Vector3.UP, true), ppos)
	_make_dimmer()
	study.state_changed.connect(refresh)
	refresh()


func _make_dimmer() -> void:
	# Inside-out dark sphere around the head; panels draw on top of it.
	dimmer = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.flip_faces = true
	s.radial_segments = 24
	s.rings = 12
	dimmer.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0, 0, 0, 0.78)
	m.no_depth_test = true
	m.render_priority = 5
	dimmer.material_override = m
	dimmer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dimmer.visible = false
	camera.add_child(dimmer)


func _process(delta: float) -> void:
	if study.state in [Study.State.STEP, Study.State.STEP_DONE] and not study.seg["practice"] \
			and int(study.trial_clock) != _shown_second:
		refresh()
	if _hint_t > 0.0:
		_hint_t -= delta
		if _hint_t <= 0.0:
			prompt.set_text(_prompt_text)


## "Press A when ready", with a line saying what part of the session is starting.
func _ready_text() -> String:
	var s := study.seg
	var steps: int = s["trial"]["steps"].size()
	var prev: Dictionary = study.plan.segments[study.seg_index - 1] if study.seg_index > 0 else {}
	var head := ""
	if not s["practice"] and prev.get("practice", false):
		head = "Practice done. Timed trials start now.\n"
	elif not s["practice"] and s["index"] == 1:
		head = "Next part: %d timed trials.\n" % s["count"]
	var kind := "Practice trial" if s["practice"] else "Trial"
	return "%s%s · build the %s\n%d placements in 2 parts: a base, then finish it with the same bricks\nPress A when ready" % [
		head, kind, s["trial"]["pattern"], steps]


## A short hint that temporarily replaces the prompt (e.g. wrong hand).
func show_hint(t: String, seconds := 3.0) -> void:
	_hint = t
	_hint_t = seconds
	prompt.set_text(_hint)


func clear_hint() -> void:
	_hint_t = 0.0
	prompt.set_text(_prompt_text)


func show_test_banner(visible_in_test: bool) -> void:
	test_banner.set_text("TEST MODE  ·  X: scenarios" if visible_in_test else "")


## Sets the prompt unless a hint is showing.
func set_prompt(t: String) -> void:
	_prompt_text = t
	if _hint_t <= 0.0:
		prompt.set_text(t)


func refresh() -> void:
	var s := study.seg
	var tech: String = PPConfig.TECHNIQUE_NAMES.get(s.get("technique", ""), "")
	var st := ""
	var pr := ""
	match study.state:
		Study.State.READY, Study.State.STEP, Study.State.STEP_DONE, Study.State.BUILD_DONE:
			var lines := [tech, s["trial"]["pattern"]]
			lines.append("Practice" if s["practice"] else "Trial %d of %d" % [s["index"], s["count"]])
			if study.state == Study.State.BUILD_DONE:
				lines.append("%s complete!" % s["trial"]["pattern"])
			elif study.state != Study.State.READY:
				var part := int(study.steps()[study.step_index].get("part", 1))
				lines.append("Part %d of 2 · step %d of %d" % [part, study.step_index + 1, study.steps().size()])
				if part == 2 and _last_part == 1 and study.state == Study.State.STEP:
					show_hint("Base done! Finish the %s with the same bricks." % s["trial"]["pattern"], 3.0)
				_last_part = part
				if not s["practice"]:
					_shown_second = int(study.trial_clock)
					lines.append("Time  %d:%02d" % [_shown_second / 60, _shown_second % 60])
			st = "\n".join(lines)
			if study.state == Study.State.READY:
				_last_part = 0
				pr = _ready_text()
		Study.State.BREAK:
			pr = "Take off the headset for a short questionnaire."
		Study.State.END:
			pr = "Session complete. Thank you!"
		Study.State.TUTORIAL:
			pass # the tutorial writes its own prompts
	if study.paused:
		pr = "Paused"
	status.set_text(st)
	if study.state != Study.State.TUTORIAL:
		set_prompt(pr)
	dimmer.visible = study.state == Study.State.BREAK or study.state == Study.State.END


