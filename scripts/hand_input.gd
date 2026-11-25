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
var _confirm_down := false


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


## True when a pose for this hand is available in the current mode.
func is_tracking() -> bool:
	return aim_node.get_has_tracking_data()


## Ray origin and direction (-Z) in world space.
func aim_transform() -> Transform3D:
	return aim_node.global_transform


## Where a held proxy is attached, in world space.
func grab_transform() -> Transform3D:
	return grip_node.global_transform


func _process(_delta: float) -> void:
	_update_controller()


func _update_controller() -> void:
	var g := grip_node.get_float("grip")
	if not grab_pressed and g >= PPConfig.GRIP_PRESS:
		grab_pressed = true
		grab_started.emit()
	elif grab_pressed and g <= PPConfig.GRIP_RELEASE:
		grab_pressed = false
		grab_ended.emit()
	# Confirm = A button (right controller's "ax_button"; X on the left is ignored).
	var a := hand == "right" and grip_node.is_button_pressed("ax_button")
	if a and not _confirm_down:
		confirmed.emit()
	_confirm_down = a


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
