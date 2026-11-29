class_name ExperimenterMenu
extends Panel3D
## Hidden experimenter menu: hold both thumbstick clicks for 2 s to open.
## Thumbstick up/down moves, A selects.

signal chosen(item: String)

const ITEMS := ["pause", "restart", "skip", "display", "input", "tolerance", "close"]

var is_open := false
var index := 0
var labels := {}
var _hold := 0.0
var _nav := StickNav.new()
var _b_down := false


func _init() -> void:
	super(Vector2(0.72, 0.64), 38)
	backing.material_override.render_priority = 16
	label.render_priority = 17
	visible = false


func handle(left: HandInput, right: HandInput, head: Transform3D, delta: float) -> void:
	var b := right.button("by_button")
	var close_pressed := b and not _b_down
	_b_down = b
	if left.stick_clicked() and right.stick_clicked():
		_hold += delta
		if _hold >= PPConfig.MENU_HOLD_S:
			_hold = -INF # one toggle per hold
			if is_open:
				close()
			else:
				open(head)
	else:
		_hold = 0.0
	if not is_open:
		return
	if close_pressed:
		close()
		return
	var y := right.thumbstick().y
	if absf(left.thumbstick().y) > absf(y):
		y = left.thumbstick().y
	var d := _nav.update(-y, delta) # stick up = previous item
	if d != 0:
		index = wrapi(index + d, 0, ITEMS.size())
		_refresh()


func open(head: Transform3D) -> void:
	is_open = true
	index = 0
	_nav.update(0.0, 0.0)
	place_in_front(head, 0.9, 0.1)
	_refresh()
	print("ProxyPile: experimenter menu opened")


func close() -> void:
	is_open = false
	visible = false


func confirm() -> void:
	var item: String = ITEMS[index]
	if item == "close":
		close()
	chosen.emit(item)
	if is_open:
		_refresh()


func _refresh() -> void:
	var lines := ["Experimenter menu", ""]
	for i in ITEMS.size():
		var t: String = labels.get(ITEMS[i], ITEMS[i])
		lines.append(("> %s <" if i == index else "%s") % t)
	lines.append("\nStick ↑/↓   A: select   B: close")
	set_text("\n".join(lines))
