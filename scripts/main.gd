extends Node3D
## Entry point. Starts the OpenXR session, builds the workshop and runs the study.

## Preferred headset refresh rate. Quest 3S supports 72, 80, 90 and 120 Hz.
@export var target_refresh_rate: float = 90.0

var xr_interface: OpenXRInterface
var workshop: Workshop
var room: Room
var display: DisplayMode
var left_input: HandInput
var right_input: HandInput
var proxies: ProxyManager
var study: Study
var ui: StudyUI
var logger: SessionLogger
var start_screen: StartScreen
var menu: ExperimenterMenu
var _test_has_scenario := false
var _test_x_down := false

@onready var origin: XROrigin3D = $XROrigin3D
@onready var camera: XRCamera3D = $XROrigin3D/XRCamera3D


func _ready() -> void:
	xr_interface = XRServer.find_interface("OpenXR") as OpenXRInterface
	if xr_interface and xr_interface.is_initialized():
		print("ProxyPile: OpenXR initialised")
		# The headset drives frame timing, so desktop vsync must be off.
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
		xr_interface.session_begun.connect(_on_session_begun)
		xr_interface.session_visible.connect(_on_session_visible)
		xr_interface.session_focussed.connect(_on_session_focussed)
		xr_interface.session_stopping.connect(_on_session_stopping)
		xr_interface.pose_recentered.connect(_on_pose_recentered)
	else:
		push_warning("ProxyPile: OpenXR not initialised. Is a headset or simulator connected?")

	workshop = Workshop.new()
	workshop.name = "Workshop"
	add_child(workshop)
	room = workshop.room
	display = DisplayMode.new()
	display.name = "DisplayMode"
	add_child(display)
	display.setup(room, $WorldEnvironment.environment)

	left_input = HandInput.new()
	left_input.setup("left", $XROrigin3D/LeftAim, $XROrigin3D/LeftGrip, origin)
	add_child(left_input)
	right_input = HandInput.new()
	right_input.setup("right", $XROrigin3D/RightAim, $XROrigin3D/RightGrip, origin)
	add_child(right_input)
	left_input.joints_visual = $XROrigin3D/LeftHandJoints
	right_input.joints_visual = $XROrigin3D/RightHandJoints
	set_input_mode(HandInput.Mode.CONTROLLERS)
	proxies = ProxyManager.new()
	proxies.name = "ProxyManager"
	add_child(proxies)
	proxies.setup(workshop, left_input, right_input)

	study = Study.new()
	study.name = "Study"
	add_child(study)
	study.setup(workshop, proxies, left_input, right_input)
	ui = StudyUI.new()
	ui.name = "StudyUI"
	add_child(ui)
	ui.setup(study, camera)
	var tutorial := Tutorial.new()
	tutorial.name = "Tutorial"
	add_child(tutorial)
	tutorial.setup(study, ui)
	logger = SessionLogger.new()
	logger.name = "SessionLogger"
	add_child(logger)
	logger.setup(study, proxies, camera, left_input, right_input)
	tutorial.diag.connect(logger.on_tutorial_diag)
	study.wrong_hand_hint.connect(func(t: String): ui.show_hint(t, 3.0))
	display.changed.connect(func(_pt): _sync_log_modes())
	start_screen = StartScreen.new()
	start_screen.name = "StartScreen"
	add_child(start_screen)
	start_screen.started.connect(start_session)
	start_screen.test_requested.connect(_start_test)
	start_screen.scenario_selected.connect(_load_test_scenario)
	start_screen.test_exited.connect(_exit_test)
	menu = ExperimenterMenu.new()
	menu.name = "ExperimenterMenu"
	add_child(menu)
	menu.chosen.connect(_on_menu)
	left_input.confirmed.connect(_on_confirm.bind(false))
	right_input.confirmed.connect(_on_confirm.bind(true))
	proxies.active = false


func start_session(participant: int, handedness: String, participant_name: String) -> void:
	_sync_log_modes()
	if logger.begin(participant, PPConfig.group_for(participant), handedness, participant_name).is_empty():
		start_screen.show_error("Could not save session. Check app storage and try again.")
		return
	start_screen.dismiss()
	recenter()
	proxies.set_preferred_hand(handedness)
	study.start_session(participant)


func _start_test() -> void:
	study.test_mode = true
	_test_has_scenario = false
	# Use a fixed participant plan so the picker has the same scenarios on each run.
	study.plan.build(1, study.trials)
	start_screen.choose_test_scenario(study.plan.test_scenarios())
	start_screen.place_in_front(camera.global_transform, 1.35, 0.08)
	_update_proxy_activity()


func _load_test_scenario(index: int) -> void:
	if not _test_has_scenario:
		recenter()
		proxies.set_preferred_hand(start_screen.handedness)
	_test_has_scenario = true
	start_screen.dismiss()
	ui.clear_hint()
	study.load_test_scenario(index)
	_update_proxy_activity()


func _exit_test() -> void:
	study.test_mode = false
	_test_has_scenario = false
	ui.clear_hint()
	study.clear_test_scenario()
	study.tolerance = PPConfig.ACCEPT_POS_MM
	set_input_mode(HandInput.Mode.CONTROLLERS)
	if display.passthrough:
		display.set_passthrough(false)
	start_screen.show_launch()
	_update_proxy_activity()


func _sync_log_modes() -> void:
	if logger != null:
		logger.set_modes(left_input.mode_name(), "passthrough" if display.passthrough else "VR")


func _process(delta: float) -> void:
	var was_open := menu.is_open
	menu.handle(left_input, right_input, camera.global_transform, delta)
	if menu.is_open != was_open:
		_menu_labels()
		_update_proxy_activity()
	var x := left_input.button("ax_button")
	if study.test_mode and x and not _test_x_down and not was_open and not menu.is_open and _test_has_scenario:
		if start_screen.active:
			start_screen.dismiss()
		else:
			start_screen.show_test_picker(true)
			start_screen.place_in_front(camera.global_transform, 1.35, 0.08)
		_update_proxy_activity()
	_test_x_down = x
	start_screen.handle(left_input, right_input, delta, not was_open and not menu.is_open)


## A (or the left-hand pinch hold) goes to whichever screen is in front.
func _on_confirm(controller := true) -> void:
	if menu.is_open:
		if controller:
			menu.confirm()
	elif start_screen.active:
		if controller:
			start_screen.confirm()
	else:
		study.confirm()
		_update_proxy_activity()


func _on_menu(item: String) -> void:
	match item:
		"pause":
			study.set_paused(not study.paused)
		"restart":
			study.restart_trial()
		"skip":
			study.skip_trial()
		"display":
			display.toggle()
		"tolerance":
			study.cycle_tolerance()
		"input":
			set_input_mode(HandInput.Mode.HANDS if left_input.mode == HandInput.Mode.CONTROLLERS else HandInput.Mode.CONTROLLERS)
	_menu_labels()
	_update_proxy_activity()


func _menu_labels() -> void:
	menu.labels = {
		"pause": "Resume" if study.paused else "Pause",
		"restart": "Restart trial",
		"skip": "Skip trial",
		"display": "Switch to VR" if display.passthrough else "Switch to passthrough",
		"input": "Switch to controllers" if left_input.mode == HandInput.Mode.HANDS else "Switch to hands",
		"tolerance": "Tolerance: %d mm / %d deg" % [study.tolerance, study.tolerance],
		"close": "Close",
	}
	if menu.is_open:
		menu._refresh()


## Proxies can be grabbed only during a step, not paused, with the menu closed.
func _update_proxy_activity() -> void:
	study.menu_open = menu.is_open or (study.test_mode and start_screen.active)
	start_screen.set_process_unhandled_key_input(not menu.is_open)
	ui.show_test_banner(study.test_mode and not start_screen.active)
	proxies.active = not study.is_suspended() \
		and (study.state == Study.State.STEP or study.state == Study.State.STEP_DONE \
		or study.state == Study.State.TUTORIAL)


func set_input_mode(m: HandInput.Mode) -> void:
	left_input.set_mode(m)
	right_input.set_mode(m)
	print("ProxyPile: input mode %s" % left_input.mode_name())
	_sync_log_modes()


func recenter() -> void:
	# Put the participant's head at the seat (world origin), facing the table.
	XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, true)


func _on_session_begun() -> void:
	var rates: Array = xr_interface.get_available_display_refresh_rates()
	var rate := xr_interface.get_display_refresh_rate()
	if rates.has(target_refresh_rate):
		rate = target_refresh_rate
	elif not rates.is_empty():
		rate = rates.max()
	if rate > 0.0:
		xr_interface.display_refresh_rate = rate
		Engine.physics_ticks_per_second = int(rate)
	print("ProxyPile: session begun at %s Hz (available: %s)" % [rate, rates])
	print("ProxyPile: passthrough supported: %s" % display.is_supported())
	recenter()


func _on_session_visible() -> void:
	# The user opened the system menu or took the headset off.
	get_tree().paused = true


func _on_session_focussed() -> void:
	get_tree().paused = false


func _on_session_stopping() -> void:
	print("ProxyPile: session stopping")


func _on_pose_recentered() -> void:
	recenter()


## Desktop-only hook for tools/shot.gd. Not used in the study.
func debug_setup(what: String) -> void:
	if what in ["tutorial", "tutorial_hold", "ready", "step", "break", "menu"]:
		start_screen.dismiss()
		study.start_session(1)
	if what == "tutorial_hold":
		$XROrigin3D/LeftGrip.global_transform = Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.17, 0.95, -0.42))
		$XROrigin3D/RightGrip.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.12, 1.0, -0.38))
		proxies.rays["left"]._set_hover(workshop.house)
		proxies._on_grab_started("left")
		proxies.rays["right"]._set_hover(study.target)
		proxies._on_grab_started("right")
		var hp: Proxy = proxies.house_proxy()
		var bp: Proxy = proxies.held_proxy("right")
		var off := Transform3D(Basis(Vector3.UP, deg_to_rad(25.0)), Vector3(0.03, 0.01, 0.0))
		$XROrigin3D/RightGrip.global_transform = hp.global_transform * study.goal_local * off * bp.grab_offset.affine_inverse()
	if what == "ready" or what == "step" or what == "break" or what == "menu":
		study.tutorial_done()
		if what in ["step", "menu"]:
			study.confirm()
		if what == "break":
			study.seg = {"type": "break", "technique": "T"}
			study._set_state(Study.State.BREAK)
		if what == "menu":
			_menu_labels()
			menu.open(camera.global_transform)
			_update_proxy_activity()
	if what in ["halos", "proxies", "slots"]:
		start_screen.dismiss()
		proxies.active = true
	var preview_goal := House.goal_transform({"x": 1, "z": 3, "yaw": 90})
	if what == "halos":
		var w := workshop
		w.house.set_task_halo(PPConfig.HALO_ANCHOR)
		w.bricks_by_id["B05"].set_task_halo(PPConfig.HALO_TARGET)
		w.bricks_by_id["B06"].set_hovered(true)
		w.bricks_by_id["B08"].set_task_halo(PPConfig.HALO_IN_ZONE)
		w.bricks_by_id["B01"].set_task_halo(PPConfig.HALO_PARKED)
		w.ghost.show_at("2x2", preview_goal)
		var b: Brick = w.bricks_by_id["B05"]
		b.global_transform = (w.house.global_transform * preview_goal).translated_local(Vector3(0.015, 0.0, 0.01))
	if what == "proxies":
		var w := workshop
		w.house.set_task_halo(PPConfig.HALO_ANCHOR)
		var b: Brick = w.bricks_by_id["B05"]
		b.set_task_halo(PPConfig.HALO_TARGET)
		w.ghost.show_at("2x2", preview_goal)
		$XROrigin3D/LeftGrip.global_transform = Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.17, 0.95, -0.42))
		$XROrigin3D/RightGrip.global_transform = Transform3D(Basis(Vector3.RIGHT, -0.4), Vector3(0.12, 1.0, -0.38))
		proxies.rays["left"]._set_hover(w.house)
		proxies._on_grab_started("left")
		proxies.rays["right"]._set_hover(b)
		proxies._on_grab_started("right")
		proxies.held["right"].set_halo(PPConfig.HALO_TARGET)
		proxies.held["left"].set_halo(PPConfig.HALO_ANCHOR)
	if what.begins_with("build:") or what.begins_with("part1:"):
		# The finished model (or just its base) of any build, by pattern name.
		start_screen.dismiss()
		var pattern := what.get_slice(":", 1)
		var builds: Array = [study.trials["tutorial"]["T"], study.trials["tutorial"]["P"]]
		for technique in ["T", "P"]:
			for cell in ["practice", "Low", "High"]:
				builds.append_array(study.trials["techniques"][technique][cell])
		for build: Dictionary in builds:
			if build["pattern"] == pattern:
				for step: Dictionary in build["steps"]:
					if what.begins_with("build:") or int(step["part"]) == 1:
						workshop.house.place_brick(workshop.bricks_by_id[step["brick"]], House.goal_transform(step))
	if what == "slots":
		for step: Dictionary in study.trials["techniques"]["P"]["High"][1]["steps"]:
			workshop.house.place_brick(workshop.bricks_by_id[step["brick"]], House.goal_transform(step))
