class_name KitchenSurvey
extends Node3D
## In-headset questionnaire, one question at a time on a floating panel. The participant
## points either controller's ray at an answer and pulls the trigger; the choice lights up
## and the next question follows. "Back" returns to the previous question (its answer stays
## marked and can be changed). Emits `finished` with every answer when the last is given.
##
## Questions are dictionaries: {"key", "name", "question", "labels": [...]}; the stored value
## is the 1-based position of the chosen label (left to right).

signal finished(answers: Dictionary)

const SIZE := Vector2(1.2, 0.72)
const ROW_W := 1.1
const GAP := 0.012
const TILE_H := 0.09
const TILE_Y := -0.02
const BACK_POS := Vector2(-0.47, -0.29)
const BACK_SIZE := Vector2(0.16, 0.06)
## Pause after a choice before the next question, so the participant sees it register.
const ADVANCE_S := 0.35

const LOW_HIGH := ["Extremely low", "Very low", "Low", "Medium", "High", "Very high", "Extremely high"]
const BAD_GOOD := ["Extremely bad", "Very bad", "Bad", "Medium", "Good", "Very good", "Perfect"]
## The six workload questions asked after every dish (the 7-point paper form).
const DISH_QUESTIONS := [
	{"key": "mental", "name": "Mental demand", "question": "How mentally demanding was the task?", "labels": LOW_HIGH},
	{"key": "physical", "name": "Physical demand", "question": "How physically demanding was the task?", "labels": LOW_HIGH},
	{"key": "speed", "name": "Speed", "question": "How fast could you do it?", "labels": LOW_HIGH},
	{"key": "performance", "name": "Performance", "question": "How successful were you in doing what you were asked to do?", "labels": BAD_GOOD},
	{"key": "effort", "name": "Effort", "question": "How hard did you have to work to reach your level of performance?", "labels": LOW_HIGH},
	{"key": "frustration", "name": "Frustration", "question": "How insecure, discouraged, irritated, stressed or annoyed were you?", "labels": LOW_HIGH},
]
const PREFER := ["Temporary", "Permanent", "No preference"]
## Asked once at the end of a trial.
const END_QUESTIONS := [
	{"key": "prefer_overall", "name": "Overall", "question": "Which kind of copies did you prefer?", "labels": PREFER},
	{"key": "prefer_short", "name": "Short dishes (8 steps)", "question": "Which kind of copies did you prefer for the short dishes?", "labels": PREFER},
	{"key": "prefer_long", "name": "Long dishes (15 steps)", "question": "Which kind of copies did you prefer for the long dishes?", "labels": PREFER},
]

const C_BACKING := Color(0.08, 0.09, 0.11, 1.0)
const C_TILE := Color(0.24, 0.26, 0.3, 1.0)
const C_HOVER := Color(0.4, 0.44, 0.52, 1.0)
const C_CHOSEN := Color(0.95, 0.72, 0.25, 1.0)
const C_TEXT := Color(0.95, 0.95, 0.92)
const C_DIM := Color(0.7, 0.72, 0.75)

var hands := {} # "left"/"right" -> HandInput
var active := false
var questions: Array = []
var answers := {} # key -> {"value", "label", "seconds", "changes"}
var index := 0

var _title := ""
var _shown_ms := 0
var _advance_t := -1.0
var _tiles: Array[MeshInstance3D] = []
var _tile_labels: Array[Label3D] = []
var _tile_mats: Array[StandardMaterial3D] = []
var _back: MeshInstance3D
var _back_mat: StandardMaterial3D
var _header: Label3D
var _name: Label3D
var _question: Label3D
var _hint: Label3D
var _dots := {} # hand -> MeshInstance3D
var _hover := {} # hand -> int (-1 none, -2 back, else option index)


func _init() -> void:
	top_level = true
	visible = false


func _ready() -> void:
	var backing := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = SIZE
	backing.mesh = q
	backing.material_override = _mat(C_BACKING, 8)
	add_child(backing)
	_header = _label(28, C_DIM, Vector3(0, 0.315, 0.002))
	_name = _label(52, C_TEXT, Vector3(0, 0.24, 0.002))
	_question = _label(36, C_TEXT, Vector3(0, 0.15, 0.002))
	_question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_question.width = ROW_W / _question.pixel_size
	_hint = _label(26, C_DIM, Vector3(0.14, -0.29, 0.002))
	_hint.text = "Point at your answer and pull the trigger."
	_back_mat = _mat(C_TILE, 9)
	_back = _quad(BACK_SIZE, _back_mat, Vector3(BACK_POS.x, BACK_POS.y, 0.001))
	var bl := _label(28, C_TEXT, Vector3(0, 0, 0.002))
	remove_child(bl)
	_back.add_child(bl)
	bl.text = "< Back"
	for h in ["left", "right"]:
		var dot := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.006
		s.height = 0.012
		s.radial_segments = 8
		s.rings = 4
		dot.mesh = s
		dot.material_override = _mat(Color(1, 1, 1, 0.95), 12)
		dot.top_level = true
		dot.visible = false
		add_child(dot)
		_dots[h] = dot
		_hover[h] = -1


## Shows the questions on a panel in front of `head`. `title` heads every question.
func start(p_title: String, p_questions: Array, head: Transform3D) -> void:
	_title = p_title
	questions = p_questions
	answers = {}
	index = 0
	active = true
	visible = true
	place(head)
	_show_question()


func place(head: Transform3D) -> void:
	var fwd := -head.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	global_transform = Transform3D(Basis.looking_at(-fwd, Vector3.UP, true), head.origin + fwd * 1.1 + Vector3(0, -0.15, 0))


func stop() -> void:
	active = false
	visible = false
	for h in _dots:
		(_dots[h] as MeshInstance3D).visible = false


func _show_question() -> void:
	var qd: Dictionary = questions[index]
	_header.text = "%s   ·   question %d of %d" % [_title, index + 1, questions.size()]
	_name.text = qd["name"]
	_question.text = qd["question"]
	for t in _tiles:
		t.queue_free()
	for l in _tile_labels:
		l.queue_free()
	_tiles.clear()
	_tile_labels.clear()
	_tile_mats.clear()
	var labels: Array = qd["labels"]
	var n := labels.size()
	var w := tile_width(n)
	var inside := n <= 3 # short choices are written on the tile; scale labels go underneath
	for i in n:
		var x := tile_x(i, n)
		var m := _mat(C_TILE, 9)
		_tiles.append(_quad(Vector2(w, TILE_H), m, Vector3(x, TILE_Y, 0.001)))
		_tile_mats.append(m)
		var text: String = labels[i]
		var l: Label3D
		if inside:
			l = _label(38, C_TEXT, Vector3(x, TILE_Y, 0.003))
			l.text = text
		else:
			l = _label(27, C_TEXT, Vector3(x, TILE_Y - TILE_H / 2 - 0.04, 0.003))
			# Two lines ("Extremely" / "low") so no word is split.
			var parts := text.split(" ", true, 1)
			l.text = parts[0] + ("\n" + parts[1] if parts.size() > 1 else "\n ")
		_tile_labels.append(l)
	_back.visible = index > 0
	_shown_ms = Time.get_ticks_msec()
	_advance_t = -1.0
	_refresh()


static func tile_width(n: int) -> float:
	return (ROW_W - GAP * (n - 1)) / n


static func tile_x(i: int, n: int) -> float:
	var w := tile_width(n)
	return -ROW_W / 2 + w / 2 + i * (w + GAP)


## What a ray hits on the panel: an option index, -2 for Back, -1 for nothing. Also returns
## the world hit point (or null) as the second element.
func pick(o: Vector3, dir: Vector3) -> Array:
	var inv := global_transform.affine_inverse()
	var lo := inv * o
	var ld := inv.basis * dir
	if ld.z >= -0.0001 or lo.z <= 0.0:
		return [-1, null]
	var t := -lo.z / ld.z
	var p := lo + ld * t
	if absf(p.x) > SIZE.x / 2 or absf(p.y) > SIZE.y / 2:
		return [-1, null]
	var world := global_transform * Vector3(p.x, p.y, 0.004)
	if index > 0 and absf(p.x - BACK_POS.x) <= BACK_SIZE.x / 2 and absf(p.y - BACK_POS.y) <= BACK_SIZE.y / 2:
		return [-2, world]
	var n := _tiles.size()
	var w := tile_width(n)
	# The label strip under a scale tile counts as the tile too.
	var below := 0.085 if n > 3 else 0.0
	if p.y <= TILE_Y + TILE_H / 2 + 0.01 and p.y >= TILE_Y - TILE_H / 2 - below:
		for i in n:
			if absf(p.x - tile_x(i, n)) <= (w + GAP) / 2:
				return [i, world]
	return [-1, world]


func _process(delta: float) -> void:
	if not active:
		return
	for h in hands:
		var input: HandInput = hands[h]
		var dot: MeshInstance3D = _dots[h]
		if input == null or not input.is_tracking():
			dot.visible = false
			_hover[h] = -1
			continue
		var aim := input.aim_transform()
		var hit := pick(aim.origin, -aim.basis.z.normalized())
		if hit[0] != _hover[h] and hit[0] >= 0:
			input.haptic(0.15, 0.02)
		_hover[h] = hit[0]
		dot.visible = hit[1] != null
		if hit[1] != null:
			dot.global_position = hit[1]
	if _advance_t >= 0.0:
		_advance_t -= delta
		if _advance_t < 0.0:
			_next()
	_refresh()


## A trigger press with `hand`: answers or goes back, depending on what it points at.
func click(hand: String) -> void:
	if not active or _advance_t >= 0.0:
		return
	var h: int = _hover.get(hand, -1)
	if h == -2:
		back()
	elif h >= 0:
		choose(h)
		var input: HandInput = hands.get(hand)
		if input != null:
			input.haptic(0.5, 0.06)


## Picks option `i` (0-based) for the current question.
func choose(i: int) -> void:
	var qd: Dictionary = questions[index]
	var labels: Array = qd["labels"]
	var key: String = qd["key"]
	var prev: Dictionary = answers.get(key, {})
	answers[key] = {"value": i + 1, "label": labels[i],
		"seconds": snappedf((Time.get_ticks_msec() - _shown_ms) / 1000.0, 0.001),
		"changes": int(prev.get("changes", -1)) + 1}
	_advance_t = ADVANCE_S
	_refresh()


func back() -> void:
	if index == 0:
		return
	index -= 1
	_show_question()


func _next() -> void:
	if index + 1 < questions.size():
		index += 1
		_show_question()
		return
	var out := answers.duplicate(true)
	stop()
	finished.emit(out)


func _refresh() -> void:
	var key: String = questions[index]["key"] if not questions.is_empty() else ""
	var chosen: int = int(answers.get(key, {}).get("value", 0)) - 1
	var hovered := {}
	for h in _hover:
		hovered[_hover[h]] = true
	for i in _tile_mats.size():
		_tile_mats[i].albedo_color = C_CHOSEN if i == chosen else (C_HOVER if hovered.has(i) else C_TILE)
		_tile_labels[i].modulate = Color(0.1, 0.08, 0.05) if i == chosen and _tile_labels[i].position.y == TILE_Y else C_TEXT
	_back_mat.albedo_color = C_HOVER if hovered.has(-2) else C_TILE


func _mat(c: Color, priority: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.no_depth_test = true
	m.render_priority = priority
	return m


func _quad(size: Vector2, m: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	add_child(mi)
	return mi


func _label(font_size: int, c: Color, pos: Vector3) -> Label3D:
	var l := Label3D.new()
	l.font_size = font_size
	l.pixel_size = 0.001
	l.outline_size = 0
	l.modulate = c
	l.shaded = false
	l.double_sided = true
	l.no_depth_test = true
	l.render_priority = 11
	l.position = pos
	add_child(l)
	return l
