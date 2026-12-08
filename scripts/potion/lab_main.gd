extends Node3D
## Entry point of the potion-lab pilot: starts OpenXR, builds the lab and the proxy
## manager, and hands control to PotionLab. The full study (scenes/main.tscn) is untouched.

@export var target_refresh_rate: float = 90.0

var xr_interface: OpenXRInterface
var lab: PotionLab
var left_input: HandInput
var right_input: HandInput
var proxies: ProxyManager

@onready var origin: XROrigin3D = $XROrigin3D
@onready var camera: XRCamera3D = $XROrigin3D/XRCamera3D


func _ready() -> void:
	xr_interface = XRServer.find_interface("OpenXR") as OpenXRInterface
	if xr_interface and xr_interface.is_initialized():
		print("PotionLab: OpenXR initialised")
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
		xr_interface.session_begun.connect(_on_session_begun)
		xr_interface.session_visible.connect(func(): print("PotionLab: session visible (paused)"); get_tree().paused = true)
		xr_interface.session_focussed.connect(func(): print("PotionLab: session focussed"); get_tree().paused = false)
		xr_interface.pose_recentered.connect(func(): print("PotionLab: pose recentered"); recenter())
	else:
		push_warning("PotionLab: OpenXR not initialised. Is a headset or simulator connected?")

	lab = PotionLab.new()
	lab.name = "PotionLab"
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


func recenter() -> void:
	# Head at the seat (world origin), facing the cauldron.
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
	print("PotionLab: session begun at %s Hz" % rate)
	recenter()


## Desktop-only hook for tools/shot.gd (renders previews of the pilot's states).
func debug_setup(what: String) -> void:
	if what == "":
		return
	var parts := what.split(":")
	var mode := parts[0]
	if mode == "intro":
		return
	lab.confirm() # intro -> brief T
	if mode == "brief_p":
		lab._brief(1)
		return
	if mode == "brief_t":
		return
	if mode == "step_p" or mode == "parked":
		lab._brief(1)
	lab.confirm() # brief -> first step
	if parts.size() > 1:
		lab.step_index = int(parts[1])
		lab._begin_step()
	if mode == "brewed":
		lab._brewed()
		return
	if mode in ["hold", "zone", "parked", "pour"]:
		var lg := $XROrigin3D/LeftGrip as Node3D
		var rg := $XROrigin3D/RightGrip as Node3D
		lg.global_transform = Transform3D(Basis(Vector3.UP, 0.35), Vector3(-0.2, 0.92, -0.4))
		rg.global_transform = Transform3D(Basis(Vector3.BACK, 0.5), Vector3(0.1, 1.02, -0.4))
		proxies.rays["left"]._set_hover(lab.cauldron)
		proxies._on_grab_started("left")
		proxies.rays["right"]._set_hover(lab.target)
		proxies._on_grab_started("right")
		var ap: Proxy = proxies.anchor_proxy()
		var bp: Proxy = proxies.held_proxy("right")
		var off := Transform3D.IDENTITY if mode in ["zone", "pour"] else Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0.03, 0.06, 0.0))
		# Mini bottle at the goal on the mini cauldron (or a little off it).
		rg.global_transform = ap.global_transform * lab.goal * off * bp.grab_offset.affine_inverse()
	if mode == "pour":
		proxies._process(0.0)
		lab._process(0.0)
		proxies._on_grab_ended("right")
	if mode == "parked":
		# Permanent: park the bottle copy and the cauldron copy, as after a first pour.
		proxies._on_grab_ended("right")
		proxies._on_grab_ended("left")
		$XROrigin3D/LeftGrip.global_transform = Transform3D(Basis.IDENTITY, Vector3(-0.3, 0.8, -0.3))
		$XROrigin3D/RightGrip.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.3, 0.8, -0.3))
