extends XRController3D
## Simple controller visual that changes colour while the trigger is held.
## Shown only while the controller is tracked (show_when_tracked).

@export var idle_color: Color = Color(0.85, 0.85, 0.85)
@export var pressed_color: Color = Color(1.0, 0.45, 0.2)

@onready var _mesh: MeshInstance3D = $Mesh
var _material := StandardMaterial3D.new()


func _ready() -> void:
	_material.albedo_color = idle_color
	_mesh.material_override = _material
	button_pressed.connect(_on_button_pressed)
	button_released.connect(_on_button_released)


func _process(_delta: float) -> void:
	# Analog trigger value, 0..1, from the default OpenXR action map.
	var trigger := get_float("trigger")
	_material.albedo_color = idle_color.lerp(pressed_color, trigger)


func _on_button_pressed(action: String) -> void:
	print("ProxyPile: %s pressed %s" % [tracker, action])
	if action == "ax_button" or action == "by_button":
		trigger_haptic_pulse("haptic", 0.0, 0.5, 0.1, 0.0)


func _on_button_released(action: String) -> void:
	print("ProxyPile: %s released %s" % [tracker, action])
