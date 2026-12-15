@tool
class_name ServingCounter
extends KitchenPiece
## Small counter with four place mats where finished dishes land, and an order rail above it:
## one paper ticket per dish of the run, stamped "SERVED" when the dish is done. Origin:
## floor under its centre.

const TOP_Y := 0.9
const RAIL_Y := 1.42
const RAIL_Z := -0.2
const TICKET := Vector2(0.15, 0.2)
const PAPER := Color(0.99, 0.97, 0.9)
const STAMP := Color(0.85, 0.16, 0.14)

var _tickets: Array[Node3D] = []
var _punch := {} # ticket -> seconds since stamped


## World position of place mat `k` (0-3).
func slot(k: int) -> Vector3:
	return global_transform * _slot_local(k)


func _slot_local(k: int) -> Vector3:
	return Vector3((k % 2 - 0.5) * 0.32, TOP_Y, (k / 2 - 0.5) * 0.24)


func build() -> void:
	shadow(Vector3.ZERO, 0.48, 0.38, 0.45)
	solid.box_at(Vector3(0, (TOP_Y - 0.04) / 2, 0), Vector3(0.66, TOP_Y - 0.04, 0.5), SAGE, 0.75)
	solid.box_at(Vector3(0, TOP_Y - 0.02, 0), Vector3(0.72, 0.04, 0.56), OAK, 0.85)
	solid.box_at(Vector3(0, 0.45, 0.255), Vector3(0.58, 0.6, 0.02), SAGE.lightened(0.1), 0.9, false)
	for k in 4:
		solid.box_at(_slot_local(k) + Vector3(0, 0.002, 0), Vector3(0.26, 0.004, 0.2),
			[Color(0.85, 0.35, 0.3), Color(0.35, 0.55, 0.75)][k % 2], 1.0, false)
	# Order rail: two steel posts and a bar the tickets clip onto, with a small sign.
	for x in [-0.33, 0.33]:
		solid.box_at(Vector3(x, (TOP_Y + RAIL_Y + 0.12) / 2, RAIL_Z), Vector3(0.025, RAIL_Y + 0.12 - TOP_Y, 0.025), STEEL, 0.9)
	solid.box_at(Vector3(0, RAIL_Y, RAIL_Z), Vector3(0.72, 0.03, 0.03), STEEL, 0.9)
	solid.box_at(Vector3(0, RAIL_Y + 0.12, RAIL_Z), Vector3(0.36, 0.09, 0.015), DARK, 0.9)
	var l := Label3D.new()
	l.text = "ORDERS"
	l.font_size = 44
	l.pixel_size = 0.001
	l.modulate = Color(1.0, 0.85, 0.5)
	l.outline_size = 0
	l.shaded = false
	l.position = Vector3(0, RAIL_Y + 0.12, RAIL_Z + 0.009)
	add_built(l)


## One ticket per dish name, numbered, hanging from the rail.
func show_tickets(names: Array) -> void:
	clear_tickets()
	var n := names.size()
	for i in n:
		var t := Node3D.new()
		var x := (i - (n - 1) / 2.0) * (TICKET.x + 0.02)
		t.position = Vector3(x, RAIL_Y - 0.015, RAIL_Z + 0.02)
		var mb := MeshBatch.new()
		mb.box_at(Vector3(0, -TICKET.y / 2, 0), Vector3(TICKET.x, TICKET.y, 0.002), PAPER, 0.97, false)
		# Torn-off top strip and a clip.
		mb.box_at(Vector3(0, -0.012, 0.0015), Vector3(TICKET.x, 0.004, 0.001), PAPER.darkened(0.12), 1.0, false)
		mb.box_at(Vector3(0, 0.0, 0.004), Vector3(0.04, 0.03, 0.006), Color(0.3, 0.3, 0.32), 1.0, false)
		var mi := MeshInstance3D.new()
		mi.mesh = mb.to_mesh()
		mi.material_override = MeshBatch.material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		t.add_child(mi)
		var head := _label("#%d" % (i + 1), 64, Color(0.2, 0.18, 0.16))
		head.position = Vector3(0, -0.055, 0.003)
		t.add_child(head)
		var body := _label(str(names[i]), 26, Color(0.3, 0.28, 0.26))
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.width = TICKET.x * 0.9 / body.pixel_size
		body.position = Vector3(0, -0.125, 0.003)
		t.add_child(body)
		add_child(t)
		_tickets.append(t)
	set_current(-1)


func clear_tickets() -> void:
	for t in _tickets:
		t.queue_free()
	_tickets.clear()
	_punch.clear()


## The ticket being cooked hangs slightly forward and tilted; the others hang straight.
func set_current(i: int) -> void:
	for k in _tickets.size():
		var t := _tickets[k]
		t.rotation = Vector3(-0.12, 0, 0.06) if k == i else Vector3.ZERO
		t.position.z = RAIL_Z + (0.035 if k == i else 0.02)


## Red "SERVED" stamp with a star, and a little punch of the ticket.
func stamp(i: int) -> void:
	if i < 0 or i >= _tickets.size():
		return
	var t := _tickets[i]
	var s := _label("SERVED", 40, STAMP)
	s.outline_size = 0
	s.rotation = Vector3(0, 0, 0.35)
	s.position = Vector3(0, -0.1, 0.006)
	t.add_child(s)
	var star := _label("★", 90, Color(1.0, 0.75, 0.2))
	star.position = Vector3(0.045, -0.035, 0.007)
	t.add_child(star)
	_punch[t] = 0.0


func _label(text: String, size: int, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.0006
	l.modulate = col
	l.outline_size = 0
	l.shaded = false
	l.double_sided = false
	return l


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	for t: Node3D in _punch.keys():
		var k: float = _punch[t] + delta
		_punch[t] = k
		t.scale = Vector3.ONE * (1.0 + sin(minf(k / 0.3, 1.0) * PI) * 0.35)
		if k >= 0.3:
			t.scale = Vector3.ONE
			_punch.erase(t)
