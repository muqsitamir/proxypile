class_name Room
extends Node3D
## Builds the 20 x 20 m workshop: room shell, build table and parts shelf.
## The shell (floor, walls, ceiling) is hidden in passthrough; table and shelf stay.

var shell: Node3D
var decor: Decor
var table: Node3D
var shelf: Node3D
## Where the baseplate sits (world transform of the table top centre).
var table_top_transform: Transform3D
## Shelf board frames: brick slots are laid out along each board's local X.
var shelf_boards: Array[Transform3D] = []


func _ready() -> void:
	_build_shell()
	_build_table()
	_build_shelf()


func _build_shell() -> void:
	shell = Node3D.new()
	shell.name = "Shell"
	add_child(shell)
	# Floor, walls, ceiling and furnishings (see decor.gd for the study constraints it keeps).
	decor = Decor.new()
	decor.name = "Decor"
	shell.add_child(decor)


func _build_table() -> void:
	table = Node3D.new()
	table.name = "BuildTable"
	add_child(table)
	var top := PPConfig.TABLE_TOP
	var sz := PPConfig.TABLE_SIZE
	table.position = Vector3(0, 0, -PPConfig.TABLE_DISTANCE)
	var wood := MeshUtil.flat_material(Color(0.55, 0.42, 0.3))
	var legs := MeshUtil.flat_material(Color(0.3, 0.3, 0.32))
	MeshUtil.box(table, Vector3(sz.x, 0.04, sz.y), Vector3(0, top - 0.02, 0), wood, "Top")
	for x in [-1, 1]:
		for z in [-1, 1]:
			MeshUtil.box(table, Vector3(0.05, top - 0.04, 0.05),
				Vector3(x * (sz.x / 2 - 0.05), (top - 0.04) / 2, z * (sz.y / 2 - 0.05)), legs, "Leg")
	table_top_transform = Transform3D(Basis.IDENTITY, PPConfig.table_position())


func _build_shelf() -> void:
	shelf = Node3D.new()
	shelf.name = "PartsShelf"
	add_child(shelf)
	# Face the seat: the shelf's +Z points back toward the participant.
	var pos := PPConfig.shelf_position()
	shelf.transform = Transform3D(Basis.looking_at(-pos.normalized(), Vector3.UP, true), pos)
	var sz: Vector3 = PPConfig.SHELF_SIZE
	var frame := MeshUtil.flat_material(Color(0.6, 0.5, 0.4))
	var board := MeshUtil.flat_material(Color(0.62, 0.5, 0.38))
	MeshUtil.box(shelf, Vector3(0.03, sz.y, sz.z), Vector3(-sz.x / 2, sz.y / 2, 0), frame, "SideL")
	MeshUtil.box(shelf, Vector3(0.03, sz.y, sz.z), Vector3(sz.x / 2, sz.y / 2, 0), frame, "SideR")
	MeshUtil.box(shelf, Vector3(sz.x, sz.y, 0.02), Vector3(0, sz.y / 2, -sz.z / 2), frame, "Back")
	for level in PPConfig.SHELF_LEVELS:
		var y: float = level
		MeshUtil.box(shelf, Vector3(sz.x, 0.025, sz.z), Vector3(0, y - 0.0125, 0), board, "Board")
		shelf_boards.append(shelf.transform * Transform3D(Basis.IDENTITY, Vector3(0, y, 0.02)))


## Visible in VR, hidden in passthrough.
func set_shell_visible(v: bool) -> void:
	shell.visible = v
