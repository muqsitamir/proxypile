@tool
class_name RecipeBoard
extends KitchenPiece
## Chalkboard on an easel. Origin: centre of the slate, +Z is the side you read (turn the
## node to face the seat). KitchenLab writes the recipe onto it in chalk at run time; in the
## editor it shows a placeholder title.

const SIZE := Vector2(0.78, 1.16)
const SLATE := Color(0.16, 0.24, 0.2)


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		# Keep the easel legs on the floor while the board is dragged around.
		set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and Engine.is_editor_hint() and is_node_ready():
		rebuild()


func build() -> void:
	var w := SIZE.x
	var h := SIZE.y
	var floor_y := -global_position.y if is_inside_tree() else -1.32
	shadow(Vector3(0, floor_y, 0.05), 0.45, 0.4, 0.3)
	# Easel legs down to the floor.
	for s in [-1.0, 1.0]:
		var foot := Vector3(s * (w / 2 + 0.02), floor_y, 0.12)
		var top := Vector3(s * (w / 2 - 0.02), h / 2 + 0.05, -0.03)
		var d := top - foot
		solid.cylinder(Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())), foot), 0.02, 0.016, d.length(), OAK, 6, 0.8, true, false)
	var back := Vector3(0, floor_y, -0.35)
	var d2 := Vector3(0, h / 2 - 0.1, -0.04) - back
	solid.cylinder(Transform3D(Basis(Quaternion(Vector3.UP, d2.normalized())), back), 0.016, 0.013, d2.length(), OAK, 6, 0.8, true, false)
	# Slate and frame.
	solid.quad(Vector3(-w / 2, -h / 2, 0), Vector3(w / 2, -h / 2, 0), Vector3(w / 2, h / 2, 0), Vector3(-w / 2, h / 2, 0),
		Vector3.BACK, SLATE)
	var t := 0.035
	for s in [-1.0, 1.0]:
		solid.box_at(Vector3(s * (w / 2 + t / 2), 0, -0.005), Vector3(t, h + 2 * t, 0.03), OAK, 0.9, false)
		solid.box_at(Vector3(0, s * (h / 2 + t / 2), -0.005), Vector3(w, t, 0.03), OAK, 0.9, false)
	solid.box_at(Vector3(0, -h / 2 - t, 0.03), Vector3(w, 0.015, 0.05), OAK, 0.9, false)
	solid.box_at(Vector3(0.2, -h / 2 - t + 0.015, 0.03), Vector3(0.06, 0.012, 0.012), Color.WHITE, 1.0, false)
	if Engine.is_editor_hint():
		var l := Label3D.new()
		l.text = "Recipe board\n(written at run time)"
		l.font_size = 40
		l.pixel_size = 0.001
		l.shaded = false
		l.double_sided = false
		l.position = Vector3(0, 0, 0.003)
		add_built(l)


## The slate as a world box (for the self-test's sightline checks).
func world_box() -> AABB:
	var w := SIZE.x / 2 + 0.04
	var h := SIZE.y / 2 + 0.05
	var box := AABB(global_transform * Vector3(-w, -h, -0.02), Vector3.ZERO)
	for c in [Vector3(w, h, 0.02), Vector3(-w, h, 0.02), Vector3(w, -h, -0.02), Vector3(-w, -h, 0.02), Vector3(w, h, -0.02)]:
		box = box.expand(global_transform * c)
	return box
