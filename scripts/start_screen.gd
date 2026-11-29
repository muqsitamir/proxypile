class_name StartScreen
extends Panel3D
## Launch mode, participant setup, and the unrecorded scenario picker.

signal started(participant: int, handedness: String, participant_name: String)
signal test_requested
signal scenario_selected(index: int)
signal test_exited

enum Page { LAUNCH, PARTICIPANT, NAME, SCENARIOS }

const KEYS := ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L",
	"M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z", "-", "'", "Space", "Done"]
const COLUMNS := 6
const MAX_NAME_LENGTH := 48

var participant := 1
var participant_name := ""
var handedness := "right"
var active := true
var page := Page.LAUNCH
var _test_choice := false
var _scenarios: Array[Dictionary] = []
var _scenario := 0
var _option := 0
var _can_resume := false
var _key := 0
var _horizontal := StickNav.new()
var _vertical := StickNav.new()
var _b_down := false
var _x_down := false
var _y_down := false
var _error := ""


func _init() -> void:
	super(Vector2(1.04, 0.66), 38)
	backing.material_override.render_priority = 12
	label.render_priority = 13


func _ready() -> void:
	global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.4, -1.5))
	_refresh()


func handle(left: HandInput, right: HandInput, delta: float, controls_enabled: bool) -> void:
	if not active:
		return
	var b := right.button("by_button")
	var x := left.button("ax_button")
	var y := left.button("by_button")
	var b_pressed := b and not _b_down
	var x_pressed := x and not _x_down
	var y_pressed := y and not _y_down
	_b_down = b
	_x_down = x
	_y_down = y
	if not controls_enabled or left.stick_clicked() or right.stick_clicked():
		return
	var stick := right.thumbstick()
	if left.thumbstick().length_squared() > stick.length_squared():
		stick = left.thumbstick()
	var dx := _horizontal.update(stick.x if absf(stick.x) >= absf(stick.y) else 0.0, delta)
	var dy := _vertical.update(-stick.y if absf(stick.y) > absf(stick.x) else 0.0, delta)
	match page:
		Page.LAUNCH:
			if dx != 0 or dy != 0:
				_test_choice = dx > 0 or dy > 0
				_refresh()
		Page.PARTICIPANT:
			if y_pressed:
				show_launch()
				return
			if dx != 0:
				participant = clampi(participant + dx, 1, 99)
				_refresh()
			if b_pressed:
				handedness = "left" if handedness == "right" else "right"
				_refresh()
			if x_pressed:
				_edit_name()
		Page.NAME:
			if dx != 0 or dy != 0:
				var column := wrapi(_key % COLUMNS + dx, 0, COLUMNS)
				var row := wrapi(_key / COLUMNS + dy, 0, KEYS.size() / COLUMNS)
				_key = row * COLUMNS + column
				_refresh()
			if b_pressed:
				_backspace()
		Page.SCENARIOS:
			if b_pressed:
				test_exited.emit()
			elif dx != 0:
				_scenario = wrapi(_scenario + dx, 0, _scenarios.size())
				_option = 0
				_refresh()
			elif dy != 0:
				_option = wrapi(_option + dy, 0, _scenarios[_scenario]["options"].size())
				_refresh()


func confirm() -> void:
	if not active:
		return
	match page:
		Page.LAUNCH:
			if _test_choice:
				test_requested.emit()
			else:
				page = Page.PARTICIPANT
				_refresh()
		Page.PARTICIPANT:
			if participant_name.is_empty():
				_edit_name()
			else:
				started.emit(participant, handedness, participant_name)
		Page.NAME:
			var key: String = KEYS[_key]
			if key == "Done":
				_finish_name()
			else:
				_append_name(" " if key == "Space" else key)
		Page.SCENARIOS:
			scenario_selected.emit(_scenarios[_scenario]["options"][_option]["index"])


func choose_test_scenario(scenarios: Array[Dictionary]) -> void:
	_scenarios = scenarios
	_scenario = 0
	_option = 0
	show_test_picker(false)


func show_test_picker(can_resume: bool) -> void:
	page = Page.SCENARIOS
	active = true
	_can_resume = can_resume
	_horizontal.update(0, 0)
	_vertical.update(0, 0)
	_refresh()


func show_launch() -> void:
	page = Page.LAUNCH
	active = true
	_test_choice = false
	_error = ""
	_refresh()


func dismiss() -> void:
	active = false
	visible = false


func show_error(message: String) -> void:
	_error = message
	_refresh()


func _edit_name() -> void:
	page = Page.NAME
	_key = 0
	_error = ""
	_refresh()


func _finish_name() -> void:
	participant_name = participant_name.strip_edges()
	if participant_name.is_empty():
		show_error("Enter a participant name.")
		return
	page = Page.PARTICIPANT
	_error = ""
	_refresh()


func _append_name(character: String) -> void:
	if participant_name.length() < MAX_NAME_LENGTH:
		participant_name += character
		_error = ""
		_refresh()


func _backspace() -> void:
	participant_name = participant_name.left(-1)
	_refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	if not active or page != Page.NAME or not (event is InputEventKey) or not event.pressed:
		return
	match event.keycode:
		KEY_BACKSPACE:
			_backspace()
		KEY_ENTER, KEY_KP_ENTER:
			_finish_name()
		_:
			if event.unicode >= 32 and event.unicode != 127 and not event.ctrl_pressed and not event.meta_pressed:
				_append_name(String.chr(event.unicode))


func _refresh() -> void:
	var lines := PackedStringArray()
	if page == Page.LAUNCH:
		lines.append("ProxyPile\n")
		lines.append("  Participant" if _test_choice else "> Participant <")
		lines.append("> Test <" if _test_choice else "  Test")
		lines.append("\nStick: choose   A: select")
	elif page == Page.SCENARIOS:
		var scenario := _scenarios[_scenario]
		var options: Array = scenario["options"]
		lines.append("Test mode · Results are not saved\n")
		lines.append("‹ %s ›" % scenario["title"])
		lines.append("Scenario %d of %d" % [_scenario + 1, _scenarios.size()])
		var detail: String = options[_option]["detail"]
		if options.size() > 1:
			lines.append("%s (%d/%d)" % [detail, _option + 1, options.size()])
		elif not detail.is_empty():
			lines.append(detail)
		lines.append("\nStick ←/→: scenario   ↑/↓: option")
		lines.append("A: load   B: launch menu" + ("   X: resume" if _can_resume else ""))
	elif page == Page.NAME:
		lines.append("Participant name")
		lines.append("%s▏\n" % participant_name)
		for row in KEYS.size() / COLUMNS:
			var cells := PackedStringArray()
			for column in COLUMNS:
				var i := row * COLUMNS + column
				cells.append("[%s]" % KEYS[i] if i == _key else " %s " % KEYS[i])
			lines.append("   ".join(cells))
		lines.append("\nStick: move   A: select   B: delete")
	else:
		lines.append("ProxyPile\n")
		lines.append("Participant %s · Group %s" % [PPConfig.participant_label(participant), PPConfig.group_for(participant)])
		lines.append("Name: %s" % (participant_name if not participant_name.is_empty() else "—"))
		lines.append("Preferred hand: %s\n" % handedness)
		lines.append("Stick left/right: participant   B: hand")
		lines.append("A: enter name" if participant_name.is_empty() else "X: edit name   A: start")
		lines.append("Y: launch menu")
	if not _error.is_empty():
		lines.append(_error)
	set_text("\n".join(lines))
