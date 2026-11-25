extends Node3D
## Draws the 26 OpenXR hand joints as small spheres.
## Works with Godot's core hand tracking, so it needs no vendor plugin.
## Put it directly under XROrigin3D: joint poses are given in origin space.

@export_enum("left", "right") var hand: String = "left"
@export var color: Color = Color(0.3, 0.8, 1.0)

## Set by HandInput: joints are drawn only in hand-tracking mode.
var enabled := true

var _joints: Array[MeshInstance3D] = []


func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 8
	sphere.rings = 4
	sphere.material = material
	for i in XRHandTracker.HAND_JOINT_MAX:
		var joint := MeshInstance3D.new()
		joint.mesh = sphere
		joint.name = "Joint%d" % i
		add_child(joint)
		_joints.append(joint)
	visible = false


func _process(_delta: float) -> void:
	var tracker := XRServer.get_tracker("/user/hand_tracker/" + hand) as XRHandTracker
	if not enabled or tracker == null or not tracker.has_tracking_data:
		visible = false
		return
	visible = true
	for i in XRHandTracker.HAND_JOINT_MAX:
		var flags := tracker.get_hand_joint_flags(i)
		var joint := _joints[i]
		if flags & XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID:
			var size := maxf(tracker.get_hand_joint_radius(i), 0.004) * 2.0
			joint.transform = tracker.get_hand_joint_transform(i).scaled_local(Vector3.ONE * size)
			joint.visible = true
		else:
			joint.visible = false
