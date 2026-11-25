class_name Workshop
extends Node3D
## Owns everything in the scene the participant works on:
## the room, the house on the build table and the 12 bricks on the shelf.

const BRICK_SCENE := preload("res://scenes/brick.tscn")
const SHELF_SEED := 20261125

var room: Room
var house: House
var bricks: Array[Brick] = []
var bricks_by_id := {}
## Ghost of the current target at its goal slot (child of the house).
var ghost: Ghost


func _ready() -> void:
	room = Room.new()
	room.name = "Room"
	add_child(room)
	house = House.new()
	house.name = "House"
	add_child(house)
	house.global_transform = room.table_top_transform.translated(Vector3(0, PPConfig.PLATE_HEIGHT, 0))
	_spawn_shelf_bricks()
	ghost = Ghost.new()
	ghost.name = "Ghost"
	house.add_child(ghost)


func _spawn_shelf_bricks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SHELF_SEED
	var defs: Array = PPConfig.SHELF_BRICKS
	for i in defs.size():
		var d: Dictionary = defs[i]
		var b: Brick = BRICK_SCENE.instantiate()
		add_child(b)
		b.setup(d["id"], d["shape"], d["color"])
		var board: Transform3D = room.shelf_boards[i / 4]
		var x := (i % 4 - 1.5) * PPConfig.SHELF_SPACING
		var yaw := rng.randf_range(-70.0, 70.0)
		var local := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, 0, 0))
		# Every third brick lies on its long side so the shelf shows varied angles.
		if i % 3 == 1:
			var w: float = b.size().x
			local = local * Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(w / 2, w / 2, 0))
			local.origin = Vector3(x, w / 2, 0)
		b.home_transform = board * local
		b.global_transform = b.home_transform
		bricks.append(b)
		bricks_by_id[b.object_id] = b


func reset_bricks() -> void:
	for b in bricks:
		b.reset_home()


## Everything selectable from afar.
func selectables() -> Array[Selectable]:
	var out: Array[Selectable] = [house]
	for b in bricks:
		out.append(b)
	return out
