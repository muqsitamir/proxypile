class_name HandInput
extends Node
## Input abstraction for one hand. The rest of the study only asks this for:
## aim transform, grab transform, grab pressed, and confirm, in controller or hand-tracking mode.
## Experimenter inputs (thumbstick, stick click, A/B) always come from the controllers.

signal grab_started
signal grab_ended
signal confirmed

enum Mode { CONTROLLERS, HANDS }

@export_enum("left", "right") var hand: String = "left"
var mode := Mode.CONTROLLERS
var aim_node: XRController3D
var grip_node: XRController3D
var origin: XROrigin3D

var grab_pressed := false
## Hand-joint visual for this hand (scripts/hand_joints.gd), shown in hand mode.
var joints_visual: Node3D
var _confirm_down := false
var _pinch_held_s := 0.0
var _pinch_confirmed := false
var _tracker: XRHandTracker


func setup(p_hand: String, p_aim: XRController3D, p_grip: XRController3D, p_origin: XROrigin3D) -> void:
	hand = p_hand
	aim_node = p_aim
	grip_node = p_grip
	origin = p_origin
	name = "HandInput_" + hand


func set_mode(m: Mode) -> void:
	mode = m
	if grab_pressed:
		grab_pressed = false
		grab_ended.emit()
	if "show_model" in grip_node:
		grip_node.set("show_model", m == Mode.CONTROLLERS)
	if joints_visual != null:
		joints_visual.set("enabled", m == Mode.HANDS)


func mode_name() -> String:
	return "controllers" if mode == Mode.CONTROLLERS else "hands"


func _hand_tracker() -> XRHandTracker:
	if _tracker == null or not is_instance_valid(_tracker):
		_tracker = XRServer.get_tracker("/user/hand_tracker/" + hand) as XRHandTracker
	return _tracker


func _joint_valid(t: XRHandTracker, j: XRHandTracker.HandJoint) -> bool:
	return t.get_hand_joint_flags(j) & XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID != 0


## A hand joint in world space (joint poses are given in XROrigin3D space).
func joint(j: XRHandTracker.HandJoint) -> Transform3D:
	return origin.global_transform * _hand_tracker().get_hand_joint_transform(j)


func _hands_tracking() -> bool:
	var t := _hand_tracker()
	return t != null and t.has_tracking_data \
		and _joint_valid(t, XRHandTracker.HAND_JOINT_PALM) \
		and _joint_valid(t, XRHandTracker.HAND_JOINT_INDEX_FINGER_PHALANX_PROXIMAL) \
		and _joint_valid(t, XRHandTracker.HAND_JOINT_THUMB_TIP) \
		and _joint_valid(t, XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP)


func pinch_distance() -> float:
	return joint(XRHandTracker.HAND_JOINT_THUMB_TIP).origin.distance_to(
		joint(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP).origin)


## True when a pose for this hand is available in the current mode.
## Test hook: treat the controller as tracked (tools/selftest.gd).
var simulate_tracking := false


func is_tracking() -> bool:
	if simulate_tracking:
		return true
	if mode == Mode.HANDS:
		return _hands_tracking()
	return aim_node.get_has_tracking_data()


## Ray origin and direction (-Z) in world space.
## Hands: from the palm toward the index finger's proximal joint.
func aim_transform() -> Transform3D:
	if mode == Mode.HANDS and _hands_tracking():
		var palm := joint(XRHandTracker.HAND_JOINT_PALM)
		var knuckle := joint(XRHandTracker.HAND_JOINT_INDEX_FINGER_PHALANX_PROXIMAL)
		var dir := (knuckle.origin - palm.origin).normalized()
		var up := palm.basis.y.normalized()
		if absf(dir.dot(up)) > 0.98:
			up = Vector3.UP
		return Transform3D(Basis.looking_at(dir, up), palm.origin)
	return aim_node.global_transform


## Where a held proxy is attached, in world space.
## Hands: between thumb tip and index tip, oriented like the palm.
func grab_transform() -> Transform3D:
	if mode == Mode.HANDS and _hands_tracking():
		var palm := joint(XRHandTracker.HAND_JOINT_PALM)
		var mid := (joint(XRHandTracker.HAND_JOINT_THUMB_TIP).origin + joint(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP).origin) / 2.0
		return Transform3D(palm.basis.orthonormalized(), mid)
	return grip_node.global_transform


func _process(delta: float) -> void:
	if mode == Mode.HANDS:
		_update_hand(delta)
	else:
		_update_controller()
	# Confirm = A button (right controller's "ax_button"; X on the left is ignored),
	# in both modes so the experimenter can always use a controller.
	var a := hand == "right" and grip_node.is_button_pressed("ax_button")
	if a and not _confirm_down:
		confirmed.emit()
	_confirm_down = a


func _update_hand(delta: float) -> void:
	if not _hands_tracking():
		# Lost tracking counts as letting go.
		if grab_pressed:
			grab_pressed = false
			grab_ended.emit()
		_pinch_held_s = 0.0
		return
	var d := pinch_distance()
	if not grab_pressed and d < PPConfig.PINCH_PRESS:
		grab_pressed = true
		_pinch_held_s = 0.0
		_pinch_confirmed = false
		grab_started.emit()
	elif grab_pressed and d > PPConfig.PINCH_RELEASE:
		grab_pressed = false
		grab_ended.emit()
	# Confirm = left-hand pinch held for 1 s.
	if hand == "left" and grab_pressed:
		_pinch_held_s += delta
		if _pinch_held_s >= PPConfig.PINCH_CONFIRM_S and not _pinch_confirmed:
			_pinch_confirmed = true
			confirmed.emit()


## Controller mode: select, grab and touch regrab use the index-finger trigger; letting go
## releases. The side grip button is not used.
func _update_controller() -> void:
	var t := grip_node.get_float("trigger")
	if not grab_pressed and t >= PPConfig.TRIGGER_PRESS:
		grab_pressed = true
		grab_started.emit()
	elif grab_pressed and t <= PPConfig.TRIGGER_RELEASE:
		grab_pressed = false
		grab_ended.emit()


# --- Experimenter inputs (controllers only) ---

func thumbstick() -> Vector2:
	return grip_node.get_vector2("primary")


func stick_clicked() -> bool:
	return grip_node.is_button_pressed("primary_click")


func button(action: String) -> bool:
	return grip_node.is_button_pressed(action)


func haptic(amplitude := 0.6, duration := 0.08) -> void:
	if mode == Mode.CONTROLLERS:
		grip_node.trigger_haptic_pulse("haptic", 0.0, amplitude, duration, 0.0)
