class_name ChefRat
extends Node3D
## Chef Ratatouille: a little rat in a chef's hat on a crate beside the recipe board. He
## points his wooden spoon at the board, idles (breathes, looks about, swishes his tail) and
## now and then says something in a speech bubble: a random quip every QUIP_EVERY seconds,
## and a line for moments the lab tells him about (say_for()). He gives no instructions of
## his own; the board and the card stay the same.
##
## Origin: the floor in front of the crate; +Z faces the seat (face_toward()).

signal said(text: String)

const CRATE := Vector3(0.34, 0.52, 0.28)
const FUR := Color(0.56, 0.5, 0.47)
const FUR_LIGHT := Color(0.78, 0.72, 0.67)
const PINK := Color(0.93, 0.62, 0.62)
const WHITE := Color(0.97, 0.97, 0.95)
const SCARF := Color(0.82, 0.2, 0.18)
const WOOD := Color(0.62, 0.44, 0.27)
const INK := Color(0.08, 0.07, 0.07)

## Seconds between random quips (picked between the two) and how long a line stays up.
const QUIP_EVERY := Vector2(20.0, 32.0)
const SHOW_S := 6.5

const QUIPS := [
	"Who's the head chef here? Me. The rat. Obviously.",
	"I trained at the finest restaurants. Mostly under the floorboards.",
	"Follow the board. I wrote it. With my tail.",
	"You do the lifting. I do the genius.",
	"A good chef never panics. I panic professionally.",
	"I have the taste. You have the hands. Teamwork!",
	"This is my kitchen. You're the very large assistant.",
	"Anyone can cook. But only I can supervise.",
	"Pinch of salt, dash of courage, and a lot of me telling you what to do.",
	"Don't tell the health inspector about me. Or the fish.",
	"I'd do it myself, but the ladle weighs more than I do.",
	"In this kitchen there is one rule: listen to the rat.",
	"Small paws. Big ideas.",
	"Smell that? That's the smell of my excellent instructions.",
	"Cheese is not on today's menu. Sadly. Tragically.",
	"Five stars. Three from the critics, two from me.",
	"Yes, the hat is real. Yes, I earned it.",
	"Keep going! I'm supervising very hard over here.",
	"Every great dish starts with a rat who knows best.",
	"Chop chop! Well, no chopping. But chop chop!",
]
const LINES := {
	"welcome": ["Welcome to my kitchen! I'm the boss. The board says what to do.",
		"Ah, a new apprentice! Read my board and do as I say."],
	"brief": ["New dish! Try to keep up.", "Next order! The board has my instructions.",
		"Right, chef in training: read the board, then cook."],
	"served": ["Order up! I'll be taking full credit.", "Magnifique! The critics will say I did it.",
		"Served! Another triumph for the rat.", "Delicious. I taught you well."],
	"miss": ["Non non non! Into the outline, chef!", "Close! The pot is the big round thing.",
		"Tip it into the outline. Trust the rat."],
	"survey": ["Now tell me how that went. Be honest. Be kind.", "Fill this in. My lawyer insists.",
		"Your feedback, please. I read every word. Then I eat it."],
	"finished": ["Kitchen closed! Excellent work, my giant apprentice.",
		"That's service! I'll put your name on the menu. Small print."],
}

## Off: he still stands there, but says nothing (no quips, no event lines).
var chatty := true
var sounds: LabSounds

var _body: Node3D
var _head: Node3D
var _spoon_arm: Node3D
var _tail: Node3D
var _bubble: Node3D
var _bubble_label: Label3D
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _quip_wait := 0.0
var _show_t := 0.0
var _talk_t := 0.0
var _last := ""
var _last_kind_t := {}
var _quiet := false


func _ready() -> void:
	_rng.randomize()
	_quip_wait = _rng.randf_range(8.0, 14.0)
	_build_crate()
	_build_rat()
	_build_bubble()


## Turns him (on the spot) to face `point` across the floor.
func face_toward(point: Vector3) -> void:
	var to := point - global_position
	to.y = 0.0
	if to.length() > 0.01:
		global_basis = Basis.looking_at(to.normalized(), Vector3.UP, true)


## Random quips pause while `on` (e.g. during the questionnaire); event lines still play.
func set_quiet(on: bool) -> void:
	_quiet = on


## Says a random line of `kind` (a LINES key). Repeats of the same kind within `min_gap`
## seconds are skipped. Returns the line said, or "".
func say_for(kind: String, min_gap := 0.0) -> String:
	if not chatty or not LINES.has(kind):
		return ""
	if min_gap > 0.0 and _t - float(_last_kind_t.get(kind, -INF)) < min_gap:
		return ""
	_last_kind_t[kind] = _t
	return say(_pick(LINES[kind]))


func say(text: String) -> String:
	if not chatty:
		return ""
	_last = text
	_bubble_label.text = text
	_bubble.visible = true
	_bubble.scale = Vector3.ONE * 0.6
	var tw := _bubble.create_tween()
	tw.tween_property(_bubble, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_show_t = SHOW_S
	_talk_t = 1.4
	_quip_wait = _rng.randf_range(QUIP_EVERY.x, QUIP_EVERY.y)
	if sounds != null:
		sounds.play("squeak", _rng.randf_range(0.9, 1.15))
	said.emit(text)
	return text


func bubble_text() -> String:
	return _bubble_label.text if _bubble.visible else ""


func _pick(pool: Array) -> String:
	var s: String = pool[_rng.randi() % pool.size()]
	if s == _last and pool.size() > 1:
		s = pool[(pool.find(s) + 1) % pool.size()]
	return s


func _process(delta: float) -> void:
	_t += delta
	# Idle: breathing, a slow look about, tail swish.
	_body.position.y = CRATE.y + sin(_t * 2.2) * 0.003
	_body.scale = Vector3(1.0 + sin(_t * 2.2) * 0.012, 1.0, 1.0 + sin(_t * 2.2) * 0.012)
	var look := sin(_t * 0.5) * 0.25 + sin(_t * 1.3) * 0.06
	var talk := clampf(_talk_t, 0.0, 1.0)
	_head.rotation = Vector3(sin(_t * 9.0) * 0.06 * talk - 0.08, look * (1.0 - talk * 0.6), sin(_t * 0.8) * 0.08)
	_tail.rotation = Vector3(0.0, sin(_t * 1.7) * 0.35, 0.0)
	# The spoon points at the board, and waves while he talks.
	_spoon_arm.rotation = Vector3(0.0, 0.0, 2.0 + sin(_t * 7.0) * 0.35 * talk + sin(_t * 1.1) * 0.05)
	_talk_t = maxf(_talk_t - delta, 0.0)
	if _show_t > 0.0:
		_show_t -= delta
		if _show_t <= 0.0:
			_bubble.visible = false
	elif chatty and not _quiet:
		_quip_wait -= delta
		if _quip_wait <= 0.0:
			say(_pick(QUIPS))


# --- Model (built facing +Z) ---

func _build_crate() -> void:
	var mb := MeshBatch.new()
	var c := CRATE
	mb.box_at(Vector3(0, c.y / 2, 0), c, WOOD, 0.8, false)
	# Darker slats across the front and sides.
	for i in 3:
		var y := c.y * (0.2 + 0.3 * i)
		mb.box_at(Vector3(0, y, c.z / 2 + 0.004), Vector3(c.x + 0.01, 0.04, 0.01), WOOD.darkened(0.25), 0.9, false)
	# Little wedge of cheese on the crate (his, not for the dish).
	mb.box(Transform3D(Basis(Vector3.UP, 0.6), Vector3(-0.11, c.y + 0.02, 0.07)), Vector3(0.07, 0.04, 0.05),
		Color(1.0, 0.8, 0.3), 0.85, false)
	mb.commit(self, MeshBatch.material(), "Crate")
	# Name plate on the front.
	var plate := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.3, 0.12)
	plate.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.96, 0.9, 0.76)
	plate.material_override = m
	plate.position = Vector3(0, c.y * 0.62, c.z / 2 + 0.011)
	add_child(plate)
	var name_l := _text("CHEF\nRATATOUILLE", 30, INK, Vector3(0, c.y * 0.62 + 0.012, c.z / 2 + 0.013))
	name_l.line_spacing = -6
	_text("head chef · in charge", 17, Color(0.45, 0.2, 0.15), Vector3(0, c.y * 0.62 - 0.042, c.z / 2 + 0.013))


func _build_rat() -> void:
	_body = Node3D.new()
	_body.name = "Rat"
	_body.position.y = CRATE.y
	add_child(_body)
	var mb := MeshBatch.new()
	for s in [-1.0, 1.0]:
		mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0.04 * s, 0.012, 0.035)), Vector3(0.026, 0.012, 0.045), PINK, 8, 4, 0.9, false)
		mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0.045 * s, 0.045, 0.0)), Vector3(0.035, 0.04, 0.04), FUR, 8, 5, 0.8, false)
	mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.125, 0)), Vector3(0.078, 0.11, 0.068), FUR, 12, 7, 0.75, false)
	mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.115, 0.028)), Vector3(0.06, 0.085, 0.045), FUR_LIGHT, 12, 6, 0.85, false)
	# Apron and a red neckerchief.
	mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0.05)), Vector3(0.064, 0.078, 0.034), WHITE, 12, 6, 0.85, false)
	mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.205, 0.012)), Vector3(0.055, 0.017, 0.048), SCARF, 12, 4, 0.8, false)
	mb.sphere(Transform3D(Basis(Vector3.BACK, 0.4), Vector3(0.02, 0.19, 0.056)), Vector3(0.016, 0.022, 0.01), SCARF, 8, 4, 0.8, false)
	# Free arm on the hip.
	mb.cylinder(Transform3D(Basis(Vector3.BACK, 2.7), Vector3(-0.07, 0.17, 0.01)), 0.016, 0.013, 0.07, FUR, 6, 0.85, true, false)
	mb.sphere(Transform3D(Basis.IDENTITY, Vector3(-0.1, 0.105, 0.015)), Vector3(0.015, 0.013, 0.013), PINK, 6, 4, 0.9, false)
	mb.commit(_body, MeshBatch.material(), "Body")

	_head = Node3D.new()
	_head.position = Vector3(0, 0.25, 0.01)
	_body.add_child(_head)
	var hb := MeshBatch.new()
	hb.sphere(Transform3D(Basis.IDENTITY, Vector3.ZERO), Vector3(0.062, 0.056, 0.06), FUR, 12, 7, 0.8, false)
	hb.sphere(Transform3D(Basis(Vector3.RIGHT, -0.15), Vector3(0, -0.012, 0.06)), Vector3(0.033, 0.028, 0.05), FUR_LIGHT, 10, 6, 0.85, false)
	hb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, -0.006, 0.108)), Vector3(0.013, 0.011, 0.011), PINK.darkened(0.15), 8, 4, 0.9, false)
	hb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, -0.03, 0.08)), Vector3(0.012, 0.005, 0.008), PINK.darkened(0.3), 6, 3, 1.0, false)
	for s in [-1.0, 1.0]:
		hb.sphere(Transform3D(Basis.IDENTITY, Vector3(0.026 * s, 0.014, 0.048)), Vector3(0.012, 0.014, 0.01), INK, 8, 5, 1.0, false)
		hb.sphere(Transform3D(Basis.IDENTITY, Vector3(0.023 * s, 0.019, 0.057)), Vector3(0.0035, 0.0035, 0.002), WHITE, 6, 3, 1.0, false)
		# Big round ears, pink inside.
		var ear := Vector3(0.052 * s, 0.048, -0.005)
		var eb := Basis(Vector3.BACK, -0.35 * s)
		hb.disc(Transform3D(eb, ear), 0.036, FUR, 16)
		hb.disc(Transform3D(eb, ear + Vector3(0, 0, 0.002)), 0.025, PINK, 14)
		hb.disc(Transform3D(eb * Basis(Vector3.UP, PI), ear - Vector3(0, 0, 0.002)), 0.036, FUR, 16)
		for w in [-1.0, 1.0]:
			hb.box(Transform3D(Basis(Vector3.UP, 0.3 * s) * Basis(Vector3.BACK, 0.15 * w), Vector3(0.035 * s, -0.008 + 0.004 * w, 0.085)),
				Vector3(0.055, 0.0015, 0.0015), Color(0.25, 0.22, 0.22), 1.0, false)
	# Chef's toque: band and a puffy top.
	hb.cylinder(Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 0.035, -0.006)), 0.048, 0.052, 0.05, WHITE, 14, 0.9, false, false)
	hb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, -0.014)), Vector3(0.068, 0.04, 0.066), WHITE, 14, 7, 0.88, false)
	for i in 5:
		var a := TAU * i / 5.0
		hb.sphere(Transform3D(Basis.IDENTITY, Vector3(cos(a) * 0.04, 0.115, -0.014 + sin(a) * 0.04)), Vector3(0.03, 0.028, 0.03), WHITE, 8, 5, 0.9, false)
	hb.commit(_head, MeshBatch.material(), "Head")

	# Spoon arm (pivot at the shoulder), raised toward the board on his left (+X here; the viewer's right).
	_spoon_arm = Node3D.new()
	_spoon_arm.position = Vector3(0.068, 0.18, 0.012)
	_body.add_child(_spoon_arm)
	var ab := MeshBatch.new()
	ab.cylinder(Transform3D(Basis(Vector3.BACK, PI), Vector3.ZERO), 0.016, 0.013, 0.075, FUR, 6, 0.85, true, false)
	ab.sphere(Transform3D(Basis.IDENTITY, Vector3(0, -0.08, 0)), Vector3(0.016, 0.015, 0.015), PINK, 6, 4, 0.9, false)
	ab.cylinder(Transform3D(Basis(Vector3.BACK, PI), Vector3(0, -0.075, 0)), 0.006, 0.006, 0.17, WOOD, 6, 0.9, true, false)
	ab.sphere(Transform3D(Basis.IDENTITY, Vector3(0, -0.26, 0)), Vector3(0.022, 0.032, 0.009), WOOD, 8, 4, 0.9, false)
	ab.commit(_spoon_arm, MeshBatch.material(), "SpoonArm")

	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.04, -0.06)
	_body.add_child(_tail)
	var tb := MeshBatch.new()
	var p := Vector3.ZERO
	for i in 8:
		var dir := Vector3(0.25 * sin(i * 0.7), -0.1 + i * 0.12, -1.0).normalized()
		var seg := 0.032
		tb.cylinder(Transform3D(Basis(Quaternion(Vector3.UP, dir)), p), 0.009 - i * 0.0009, 0.008 - i * 0.0009, seg, PINK, 5, 0.9, false, false)
		p += dir * seg
	tb.commit(_tail, MeshBatch.material(), "Tail")


func _build_bubble() -> void:
	_bubble = Node3D.new()
	_bubble.name = "Bubble"
	_bubble.position = Vector3(0, CRATE.y + 0.54, 0)
	_bubble.visible = false
	add_child(_bubble)
	var mb := MeshBatch.new()
	var w := 0.7
	var h := 0.2
	var r := 0.05
	var cream := Color(1.0, 0.98, 0.93)
	mb.box_at(Vector3.ZERO, Vector3(w - 2 * r, h, 0.004), cream, 1.0, false)
	mb.box_at(Vector3.ZERO, Vector3(w, h - 2 * r, 0.004), cream, 1.0, false)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			mb.disc(Transform3D(Basis.IDENTITY, Vector3(sx * (w / 2 - r), sy * (h / 2 - r), 0.0021)), r, cream, 10)
	# Pointer down toward his head.
	mb.tri(Vector3(-0.05, -h / 2 + 0.002, 0.0021), Vector3(0.02, -h / 2 + 0.002, 0.0021), Vector3(-0.005, -h / 2 - 0.07, 0.0021),
		Vector3.BACK, cream, cream, cream)
	var mi := mb.commit(_bubble, MeshBatch.material(true), "Back")
	mi.material_override.set("cull_mode", BaseMaterial3D.CULL_DISABLED)
	_bubble_label = _text("", 34, INK, Vector3(0, 0, 0.006), _bubble)
	_bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble_label.width = (w - 0.06) / _bubble_label.pixel_size


func _text(t: String, size: int, c: Color, pos: Vector3, parent: Node3D = self) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font_size = size
	l.pixel_size = 0.001
	l.outline_size = 0
	l.modulate = c
	l.shaded = false
	l.double_sided = false
	l.position = pos
	parent.add_child(l)
	return l
