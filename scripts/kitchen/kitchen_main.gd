extends Node3D
## Entry point of the kitchen pilot: starts OpenXR, builds the kitchen and the proxy
## manager, and hands control to KitchenLab. The full study (scenes/main.tscn) is untouched.

@export var target_refresh_rate: float = 90.0

var xr_interface: OpenXRInterface
var lab: KitchenLab
var left_input: HandInput
var right_input: HandInput
var proxies: ProxyManager

@onready var origin: XROrigin3D = $XROrigin3D
@onready var camera: XRCamera3D = $XROrigin3D/XRCamera3D


func _ready() -> void:
	xr_interface = XRServer.find_interface("OpenXR") as OpenXRInterface
	if xr_interface and xr_interface.is_initialized():
		print("KitchenLab: OpenXR initialised")
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
		xr_interface.session_begun.connect(_on_session_begun)
		xr_interface.session_visible.connect(func(): print("KitchenLab: session visible (paused)"); get_tree().paused = true)
		xr_interface.session_focussed.connect(func(): print("KitchenLab: session focussed"); get_tree().paused = false)
		xr_interface.pose_recentered.connect(func(): print("KitchenLab: pose recentered"); recenter())
	else:
		push_warning("KitchenLab: OpenXR not initialised. Is a headset or simulator connected?")

	for side in ["Left", "Right"]:
		var ctrl := get_node("XROrigin3D/%sGrip" % side)
		var m := ctrl.get_node("Mesh") as MeshInstance3D
		m.mesh = controller_mesh(side == "Left")
		m.set_surface_override_material(0, null)
		# Keep the model's colours; the trigger still warms the tint (controller.gd).
		var mat: StandardMaterial3D = ctrl.get("_material")
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		mat.roughness = 0.55
		ctrl.set("idle_color", Color.WHITE)
		ctrl.set("pressed_color", Color(1.0, 0.8, 0.65))
	lab = KitchenLab.new()
	lab.name = "KitchenLab"
	lab.use_scene($Kitchen, $Island, $Island/Pot, $Pantry, $RecipeBoard, $ServingCounter)
	add_child(lab)
	left_input = HandInput.new()
	left_input.setup("left", $XROrigin3D/LeftAim, $XROrigin3D/LeftGrip, origin)
	add_child(left_input)
	right_input = HandInput.new()
	right_input.setup("right", $XROrigin3D/RightAim, $XROrigin3D/RightGrip, origin)
	add_child(right_input)
	left_input.joints_visual = $XROrigin3D/LeftHandJoints
	right_input.joints_visual = $XROrigin3D/RightHandJoints
	left_input.set_mode(HandInput.Mode.CONTROLLERS)
	right_input.set_mode(HandInput.Mode.CONTROLLERS)
	proxies = ProxyManager.new()
	proxies.name = "ProxyManager"
	add_child(proxies)
	proxies.setup(lab, left_input, right_input)
	lab.setup(proxies, left_input, right_input, camera)
	# Unattended headset checks: user://preview.txt names a debug_setup mode to open in.
	if FileAccess.file_exists("user://preview.txt"):
		var mode := FileAccess.get_file_as_string("user://preview.txt").strip_edges()
		print("KitchenLab: preview %s" % mode)
		debug_setup.call_deferred(mode)


func recenter() -> void:
	# Head at the seat (world origin), facing the pot.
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
	print("KitchenLab: session begun at %s Hz" % rate)
	recenter()


## Hook for tools/shot.gd on the desktop, and user://preview.txt on the headset (renders previews of the pilot's states).
## Modes: menu, brief:D (trial dish D, 0-3, fixed order seed 1), step:D:S, hold:D:S, wrong:D:S,
## zone:D:S, pour:D:S, parked:D:S, served:D, gallery; prefix "tut_" for the tutorial
## (tut, tut_step:D:S ...).
func debug_setup(what: String) -> void:
	if what == "":
		return
	var parts := what.split(":")
	var mode := parts[0]
	if what == "menu":
		return
	if what == "chef":
		lab.chef.say(ChefRat.QUIPS[0])
		return
	if what.begins_with("survey"):
		# Preview of the in-headset questions after dish 1 ("survey:end" for the preferences).
		lab.start_trial(1)
		lab._brief(0)
		lab.state = KitchenLab.State.SERVED
		lab._after_served()
		if what == "survey:end":
			lab._ask("end", "YOUR PREFERENCE", KitchenSurvey.END_QUESTIONS)
		lab.survey.choose(1 if what == "survey:end" else 4)
		lab.survey._advance_t = -1.0
		lab.survey._refresh()
		lab.chef.say(ChefRat.LINES["survey"][1])
		return
	if what == "critters":
		# Preview: mouse out, bird on the sill, the cat's heart.
		for n in get_tree().get_nodes_in_group("kitchen_cheer"):
			n.call("debug_show") if n.has_method("debug_show") else n.call("cheer")
		return
	# Previews use a fixed trial order (seed 1); "tut:..." modes use the tutorial instead.
	if mode.begins_with("tut"):
		lab.start_tutorial()
		mode = mode.substr(3).trim_prefix("_")
		if mode == "":
			mode = "brief"
	else:
		lab.start_trial(1)
	if mode == "gallery":
		# Permanent dish with a parked mini copy of every pantry item on an arc in front.
		var p_index := 0
		for k in lab.dishes.size():
			if lab.dishes[k]["technique"] == "P":
				p_index = k
				break
		lab._brief(p_index)
		lab.confirm()
		var rg := $XROrigin3D/RightGrip as Node3D
		for i in lab.items.size():
			var a := -0.9 + 0.2 * i
			rg.global_transform = Transform3D(Basis.IDENTITY, Vector3(sin(a) * 0.5, 0.95 + 0.1 * (i % 2), -cos(a) * 0.5))
			proxies.rays["right"]._set_hover(lab.items[i])
			proxies._on_grab_started("right")
			proxies._process(0.0)
			proxies._on_grab_ended("right")
		rg.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.3, 0.6, 0.2))
		return
	var d := int(parts[1]) if parts.size() > 1 else 0
	lab._brief(d)
	if mode == "brief":
		return
	lab.confirm() # brief -> first step
	if parts.size() > 2:
		lab.step_index = int(parts[2])
		lab._begin_step()
	if mode == "served":
		lab._served()
		return
	if mode in ["hold", "wrong", "zone", "parked", "pour"]:
		var lg := $XROrigin3D/LeftGrip as Node3D
		var rg := $XROrigin3D/RightGrip as Node3D
		lg.global_transform = Transform3D(Basis(Vector3.UP, 0.35), Vector3(-0.2, 0.92, -0.4))
		rg.global_transform = Transform3D(Basis(Vector3.BACK, 0.5), Vector3(0.1, 1.02, -0.4))
		proxies.rays["left"]._set_hover(lab.pot)
		proxies._on_grab_started("left")
		var pick: PantryItem = lab.target
		if mode == "wrong":
			for it in lab.items:
				if it != lab.target:
					pick = it
					break
		proxies.rays["right"]._set_hover(pick)
		proxies._on_grab_started("right")
		if mode == "wrong":
			return
		var ap: Proxy = proxies.anchor_proxy()
		var bp: Proxy = proxies.held_proxy("right")
		var off := Transform3D.IDENTITY if mode in ["zone", "pour"] else Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0.03, 0.06, 0.0))
		rg.global_transform = ap.global_transform * lab.goal * off * bp.grab_offset.affine_inverse()
	if mode == "pour":
		proxies._process(0.0)
		lab._process(0.0)
		proxies._on_grab_ended("right")
	if mode == "parked":
		proxies._on_grab_ended("right")
		proxies._on_grab_ended("left")
		$XROrigin3D/LeftGrip.global_transform = Transform3D(Basis.IDENTITY, Vector3(-0.3, 0.8, -0.3))
		$XROrigin3D/RightGrip.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.3, 0.8, -0.3))


## A simple controller: dark rounded grip (pointing along -Z), a light tracking ring over the
## top, a coloured trigger (teal left, coral right) and two thumb buttons.
static func controller_mesh(left: bool) -> ArrayMesh:
	var mb := MeshBatch.new()
	var body := Color(0.16, 0.16, 0.18)
	var accent := Color(0.3, 0.72, 0.72) if left else Color(0.95, 0.5, 0.42)
	var grip := Basis(Vector3.RIGHT, -PI / 2) # lathe axis Y -> forward (-Z)
	mb.lathe(Transform3D(grip, Vector3(0, -0.005, 0.055)), [Vector2(0.0, 0.0), Vector2(0.014, 0.004), Vector2(0.019, 0.03),
		Vector2(0.02, 0.07), Vector2(0.017, 0.1), Vector2(0.0, 0.108)], [body, body, body, body, body, body], 12, false)
	# Smooth tracking ring round the front of the grip, tilted forward (a torus from a lathe).
	var prof := []
	var cols := []
	for k in 13:
		var a := TAU * k / 12.0
		prof.append(Vector2(0.034 + cos(a) * 0.005, sin(a) * 0.005))
		cols.append(Color(0.84, 0.85, 0.88))
	mb.lathe(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-60.0)), Vector3(0, 0.012, -0.05)), prof, cols, 24, false)
	mb.box(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, -0.02, -0.035)), Vector3(0.012, 0.022, 0.01), accent, 0.95, false)
	for k in 2:
		mb.sphere(Transform3D(Basis.IDENTITY, Vector3((0.006 if left else -0.006) + (k - 0.5) * 0.012, 0.016, -0.02 + k * 0.012)),
			Vector3(0.005, 0.003, 0.005), accent.lightened(0.3) if k == 0 else Color(0.85, 0.85, 0.85), 6, 3, 1.0, false)
	return mb.to_mesh()
