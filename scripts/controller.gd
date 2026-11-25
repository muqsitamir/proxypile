extends XRController3D
## Simple controller visual that tints while the trigger is held.
## Hidden in hand-tracking mode (see HandInput).

@export var idle_color: Color = Color(0.85, 0.85, 0.85)
@export var pressed_color: Color = Color(1.0, 0.45, 0.2)
## Set false by HandInput when the participant uses hand tracking.
var show_model := true

@onready var _mesh: MeshInstance3D = $Mesh
var _material := StandardMaterial3D.new()


func _ready() -> void:
	_material.albedo_color = idle_color
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mesh.material_override = _material


func _process(_delta: float) -> void:
	_mesh.visible = show_model and get_has_tracking_data()
	_material.albedo_color = idle_color.lerp(pressed_color, get_float("trigger"))
