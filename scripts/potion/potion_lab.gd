class_name PotionLab
extends Node3D
## The potion-lab pilot: two short recipes of five pours each, the first with temporary
## mini copies (T), the second with permanent ones (P).
##
## One pour: hold the mini cauldron (non-preferred hand) and the mini bottle (preferred hand),
## tip the mini bottle into the white outline on the mini cauldron, and let go while it is
## blue. The real bottle copies the mini bottle's pose relative to the mini cauldron.
##
## The rule that makes the two techniques differ, and the one participants are told:
##   - The real bottle leaves the cabinet only while its mini copy is held. Let go and it
##     floats home, poured or not.
##   - T: a mini copy vanishes when you let go. The next time you need that object, point
##     at it again.
##   - P: a mini copy stays floating where you let go (cyan). Grab it by hand, or point at
##     it or its real object and it flies back to your hand.
## Both recipes reuse two of their three bottles (A B A C B), so P saves the trip back to the
## cabinet on steps 3 and 5, and the cauldron after step 1.
##
## Also the `world` for ProxyManager (anchor, target_candidates, ghost, on_proxy_released).

signal state_changed

enum State { INTRO, BRIEF, STEP, POURING, BREWED, FINISHED }

## Pour tolerance at the real bottle: mouth position and bottle axis.
const POUR_POS_MM := 30.0
const POUR_ANGLE_DEG := 20.0
const POUR_TIME_S := 1.2
const SETTLE_S := 0.15
const RETURN_S := 0.6
const BREWED_PAUSE_S := 4.0
const INK := Color(0.22, 0.13, 0.08)

var room: LabRoom
var cauldron: Cauldron
var ghost: Ghost
var ingredients: Array[Ingredient] = []
var by_id := {}
var proxies: ProxyManager
var hands := {}
var sounds: LabSounds
var logger: PotionLog

var state := State.INTRO
var part := 0
var technique := "T"
var recipe: Dictionary = {}
var step_index := 0
var target: Ingredient
var goal := Transform3D.IDENTITY # bottle pose in the cauldron's frame
var in_zone := false
var pos_error_mm := INF
var angle_error_deg := INF
## Timings and counts of the current step and finished parts (see PotionLog).
var step_record := {}
var part_summaries: Array[Dictionary] = []

var anchor: Selectable:
	get:
		return cauldron

# UI
var card: Panel3D
var scroll_lines: Array[Label3D] = []
var scroll_title: Label3D
var scroll_sub: Label3D
var scroll_hint: Label3D
var _hint_override := ""
var _hint_override_t := 0.0
var _camera: Node3D

var _returning := {} # Ingredient -> {"from": Transform3D, "t": float}
var _pour := {}
var _state_t := 0.0
var _stream: MeshInstance3D
var _stream_material: StandardMaterial3D
var _splash: CPUParticles3D
var _sparkles: CPUParticles3D
var _steam: CPUParticles3D
var _trophies: Array[Node3D] = []
var _trophy_fly := {}
var _was_zone := false
var _b_down := false


func setup(p_proxies: ProxyManager, left: HandInput, right: HandInput, camera: Node3D) -> void:
	proxies = p_proxies
	hands = {"left": left, "right": right}
	_camera = camera
	proxies.halo_rule = _proxy_halo
	proxies.proxy_event.connect(_on_proxy_event)
	proxies.wrong_hand.connect(_on_wrong_hand)
	right.confirmed.connect(confirm)
	show_intro()


func _ready() -> void:
	room = LabRoom.new()
	room.name = "LabRoom"
	add_child(room)
	cauldron = Cauldron.new()
	add_child(cauldron)
	cauldron.position = LabRoom.CAULDRON_POS
	ghost = Ghost.new()
	cauldron.add_child(ghost)
	for i in PotionData.INGREDIENTS.size():
		var ing := Ingredient.new()
		add_child(ing)
		ing.setup(PotionData.INGREDIENTS[i])
		var shelf := i / 6
		var x := (i % 6 - 2.5) * LabRoom.BOTTLE_SPACING
		# Slight random turn so labels and corners catch the light differently.
		var yaw := deg_to_rad(float((i * 37) % 50 - 25))
		ing.home = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, LabRoom.SHELF_Y[2 - shelf], LabRoom.BOTTLE_Z))
		ing.global_transform = ing.home
		ingredients.append(ing)
		by_id[ing.object_id] = ing
		_shelf_label(ing)
	sounds = LabSounds.new()
	add_child(sounds)
	logger = PotionLog.new()
	add_child(logger)
	_build_effects()
	_build_scroll()
	card = Panel3D.new(Vector2(1.05, 0.78), 34)
	add_child(card)
	card.set_text("")


# --- World interface for ProxyManager ---

func target_candidates() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for ing in ingredients:
		if not (state == State.POURING and _pour.get("bottle") == ing):
			out.append(ing)
	return out


func on_proxy_released(obj: Selectable) -> void:
	if not (obj is Ingredient):
		return
	var ing := obj as Ingredient
	if state == State.STEP and ing == target:
		# The hand is already empty here; the bottle still has the pose it was let go at.
		_pose_error()
		if in_zone:
			_start_pour()
			return
		step_record["misses"] += 1
	_send_home(ing)


# --- Flow ---

func show_intro() -> void:
	proxies.active = false
	proxies.clear_all()
	state = State.INTRO
	_show_card("THE POTION LAB\n\nBrew two potions by pouring bottles from the cabinet into the cauldron. " +
		"Both are out of reach, so you work through MINI COPIES: grab a mini copy, move it, " +
		"and the real thing moves the same way.\n\nPress A to begin (right-handed)\nPress B if you are left-handed")
	_update_scroll()
	state_changed.emit()


func confirm() -> void:
	match state:
		State.INTRO:
			_brief(0)
		State.BRIEF:
			_begin_part()
		State.FINISHED:
			for t in _trophies:
				t.queue_free()
			_trophies.clear()
			part_summaries.clear()
			show_intro()


func _brief(p: int) -> void:
	part = p
	technique = PotionData.ORDER[p]
	recipe = PotionData.RECIPES[technique]
	state = State.BRIEF
	proxies.active = false
	proxies.clear_all()
	var np := proxies.other_hand().to_upper()
	var pr := proxies.preferred_hand.to_upper()
	if technique == "T":
		_show_card(("POTION %d of 2: %s\nTemporary mini copies\n\n" +
			"1. %s hand: point at the cauldron and hold the trigger. A mini cauldron appears in your hand.\n" +
			"2. %s hand: point at the bottle glowing red and hold the trigger. A mini bottle appears.\n" +
			"3. Tip the mini bottle into the white outline on the mini cauldron. The real bottle follows.\n" +
			"4. When it turns blue, let go: it pours!\n\n" +
			"Temporary: a mini copy vanishes when you let go, and the bottle floats home. " +
			"Every step starts by pointing again.\n\nPress A to start brewing") % [p + 1, recipe["name"].to_upper(), np, pr])
	else:
		_show_card(("POTION %d of 2: %s\nPermanent mini copies\n\n" +
			"Same brewing, one change: when you let go, a mini copy STAYS floating where you left it, " +
			"with a cyan outline and a thin line to its real object.\n\n" +
			"- Let go of the mini cauldron somewhere handy. It waits for you.\n" +
			"- Need a bottle again? Reach out and grab its floating copy. No pointing needed.\n" +
			"- Or point at a floating copy (or its real bottle): the copy flies back to your hand.\n\n" +
			"Press A to start brewing") % [p + 1, recipe["name"].to_upper()])
	_update_scroll()
	state_changed.emit()


func _begin_part() -> void:
	card.set_text("")
	proxies.set_mode(technique)
	cauldron.set_brew(Cauldron.START_BREW)
	step_index = 0
	logger.begin_part(technique, recipe["name"], proxies.preferred_hand)
	proxies.active = true
	_begin_step()


func _begin_step() -> void:
	state = State.STEP
	_state_t = 0.0
	var steps: Array = recipe["steps"]
	target = by_id[steps[step_index]]
	goal = PotionData.pour_pose(PotionData.POURS[step_index], target.height, recipe["mirror"])
	ghost.show_mesh(target.body.mesh, goal)
	for ing in ingredients:
		ing.set_task_halo(Color(0, 0, 0, 0))
	target.set_task_halo(PPConfig.HALO_TARGET)
	cauldron.set_task_halo(PPConfig.HALO_ANCHOR)
	in_zone = false
	_was_zone = false
	var reuse := steps.slice(0, step_index).has(steps[step_index])
	step_record = {"technique": technique, "step": step_index + 1, "ingredient": target.object_id, "reuse": reuse,
		"start_ms": Time.get_ticks_msec(), "selected_s": -1.0, "time_s": 0.0, "far_selections": 0,
		"parked_ray_grabs": 0, "touch_grabs": 0, "wrong_bottle": 0, "misses": 0,
		"target_had_copy": proxies.proxy_for(target) != null, "cauldron_had_copy": proxies.anchor_proxy() != null}
	_update_scroll()
	state_changed.emit()


func _start_pour() -> void:
	state = State.POURING
	_state_t = 0.0
	step_record["time_s"] = (Time.get_ticks_msec() - int(step_record["start_ms"])) / 1000.0
	step_record["pos_error_mm"] = snappedf(pos_error_mm, 0.1)
	step_record["angle_error_deg"] = snappedf(angle_error_deg, 0.1)
	logger.step_done(step_record)
	var old := cauldron.brew_color
	var frac := float(step_index + 1) / 5.0
	var new_color := old.lerp(target.liquid, 0.55).lerp(recipe["color"], frac * 0.5)
	_pour = {"bottle": target, "from": target.global_transform, "goal": cauldron.global_transform * goal,
		"old": old, "new": new_color}
	ghost.hide_ghost()
	target.set_task_halo(Color(0, 0, 0, 0))
	_stream_material.albedo_color = target.liquid
	_splash.color = target.liquid
	sounds.play("glug")
	for h in hands:
		(hands[h] as HandInput).haptic(0.5, 0.12)
	_update_scroll()
	state_changed.emit()


func _finish_pour() -> void:
	var bottle: Ingredient = _pour["bottle"]
	_stream.visible = false
	_splash.emitting = false
	_send_home(bottle)
	_pour = {}
	sounds.play("plop")
	cauldron.excitement = 1.0
	step_index += 1
	if step_index >= (recipe["steps"] as Array).size():
		_brewed()
	else:
		_begin_step()


func _brewed() -> void:
	state = State.BREWED
	_state_t = 0.0
	proxies.active = false
	cauldron.set_task_halo(Color(0, 0, 0, 0))
	for ing in ingredients:
		ing.set_task_halo(Color(0, 0, 0, 0))
	ghost.hide_ghost()
	part_summaries.append(logger.end_part())
	sounds.play("chime")
	cauldron.excitement = 3.0
	cauldron.set_brew(recipe["color"])
	_sparkles.color = recipe["color"].lightened(0.3)
	_sparkles.restart()
	_sparkles.emitting = true
	for h in hands:
		(hands[h] as HandInput).haptic(0.8, 0.25)
	_spawn_trophy()
	_update_scroll()
	state_changed.emit()


func _after_brewed() -> void:
	proxies.clear_all()
	if part + 1 < PotionData.ORDER.size():
		_brief(part + 1)
		return
	state = State.FINISHED
	var lines := "BOTH POTIONS BREWED!\n\n"
	for s in part_summaries:
		lines += "%s (%s): %.1f s, %d far selections\n" % [s["recipe"], "temporary" if s["technique"] == "T" else "permanent",
			s["time_s"], s["far_selections"]]
	lines += "\nSaved to %s\n\nPress A to brew again" % logger.path
	_show_card(lines)
	_update_scroll()
	state_changed.emit()


# --- Per frame ---

func _process(delta: float) -> void:
	_state_t += delta
	_move_bottles(delta)
	if state == State.STEP:
		_measure()
		if in_zone and not _was_zone:
			(hands[proxies.preferred_hand] as HandInput).haptic(0.25, 0.03)
		_was_zone = in_zone
		target.set_task_halo(PPConfig.HALO_IN_ZONE if in_zone else PPConfig.HALO_TARGET)
		if step_record["selected_s"] < 0.0 and proxies.driven_target() == target:
			step_record["selected_s"] = (Time.get_ticks_msec() - int(step_record["start_ms"])) / 1000.0
	elif state == State.POURING:
		_step_pour()
	elif state == State.BREWED:
		if _state_t >= BREWED_PAUSE_S:
			_after_brewed()
	_fly_trophy(delta)
	var ap := proxies.anchor_proxy()
	if ap != null:
		ap.sync_colors()
	if _hint_override_t > 0.0:
		_hint_override_t -= delta
	if state == State.INTRO:
		var b := (hands["right"] as HandInput).button("by_button")
		if b and not _b_down:
			proxies.set_preferred_hand("left")
			_brief(0)
		_b_down = b
	if state in [State.STEP, State.POURING]:
		scroll_hint.text = _hint()
	_keep_card_in_view()


## Pose error of the target bottle while its mini copy moves it.
func _measure() -> void:
	if proxies.driven_target() != target:
		in_zone = false
		pos_error_mm = INF
		angle_error_deg = INF
		return
	_pose_error()


## Pose error of the real target bottle against the goal, in the cauldron's frame.
func _pose_error() -> void:
	var g := cauldron.global_transform * goal
	var mouth_goal := g * target.mouth_local()
	pos_error_mm = target.mouth_world().distance_to(mouth_goal) * 1000.0
	angle_error_deg = rad_to_deg(target.axis_world().angle_to(g.basis.y.normalized()))
	in_zone = pos_error_mm <= POUR_POS_MM and angle_error_deg <= POUR_ANGLE_DEG


func _send_home(ing: Ingredient) -> void:
	_returning[ing] = {"from": ing.global_transform, "t": 0.0}


## Bottles that nobody is moving float back to their spot in the cabinet.
func _move_bottles(delta: float) -> void:
	var driven := proxies.driven_target()
	for ing in ingredients:
		if ing == driven:
			_returning.erase(ing)
			continue
		if not _pour.is_empty() and _pour["bottle"] == ing:
			continue
		if not _returning.has(ing):
			if ing.global_transform.origin.distance_to(ing.home.origin) > 0.001:
				_send_home(ing)
			else:
				continue
		var r: Dictionary = _returning[ing]
		r["t"] = minf(float(r["t"]) + delta / RETURN_S, 1.0)
		var t := smoothstep(0.0, 1.0, r["t"])
		var from: Transform3D = r["from"]
		var q := from.basis.get_rotation_quaternion().slerp(ing.home.basis.get_rotation_quaternion(), t)
		var p := from.origin.lerp(ing.home.origin, t) + Vector3.UP * sin(t * PI) * 0.2
		ing.global_transform = Transform3D(Basis(q), p)
		if r["t"] >= 1.0:
			ing.global_transform = ing.home
			_returning.erase(ing)


func _step_pour() -> void:
	var bottle: Ingredient = _pour["bottle"]
	var t := _state_t
	var settle := clampf(t / SETTLE_S, 0.0, 1.0)
	var from: Transform3D = _pour["from"]
	var to: Transform3D = _pour["goal"]
	bottle.global_transform = from.interpolate_with(to, smoothstep(0.0, 1.0, settle))
	if t >= SETTLE_S:
		var k := clampf((t - SETTLE_S) / (POUR_TIME_S - SETTLE_S), 0.0, 1.0)
		var mouth := bottle.mouth_world()
		var surface := cauldron.surface_below(mouth)
		var len := maxf(mouth.y - surface.y, 0.01)
		var width := 0.012 * clampf(k * 5.0, 0.0, 1.0) * (1.0 if k < 0.85 else (1.0 - k) / 0.15)
		_stream.visible = true
		_stream.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(width + 0.001, len, width + 0.001)),
			(mouth + surface) * 0.5)
		_splash.global_position = surface
		_splash.emitting = k < 0.9
		cauldron.set_brew((_pour["old"] as Color).lerp(_pour["new"], k))
		cauldron.excitement = maxf(cauldron.excitement, 1.2)
	if t >= POUR_TIME_S:
		_finish_pour()


# --- Proxy events, halos and hints ---

func _proxy_halo(p: Proxy) -> Color:
	if p.state == Proxy.State.PARKED:
		return PPConfig.HALO_PARKED
	if p.source.is_anchor:
		return PPConfig.HALO_ANCHOR
	if state == State.STEP and p.source == target:
		return PPConfig.HALO_IN_ZONE if in_zone else PPConfig.HALO_TARGET
	return PPConfig.HALO_PROXY


func _on_proxy_event(event: String, object_id: String, hand: String, path: String) -> void:
	logger.event(event, object_id, hand, path)
	if event == "create":
		sounds.play("pop")
	if state != State.STEP and state != State.POURING:
		return
	if event == "create":
		step_record["far_selections"] += 1
	elif event == "fly_to_hand":
		step_record["parked_ray_grabs"] += 1
	elif event == "grab" and path == "touch":
		step_record["touch_grabs"] += 1
	if event in ["create", "grab"] and path != "touch" and by_id.has(object_id) and object_id != target.object_id:
		if event == "create" or path == "parked_ray":
			step_record["wrong_bottle"] += 1


func _on_wrong_hand(hand: String, object_id: String) -> void:
	var right_hand := "LEFT" if hand == "right" else "RIGHT"
	_hint_override = ("Use your %s hand for the cauldron." if object_id == "cauldron" else "Use your %s hand for the bottles.") % right_hand
	_hint_override_t = 3.0


func _hint() -> String:
	if _hint_override_t > 0.0:
		return _hint_override
	if state == State.POURING:
		return "Glug glug..."
	var np := proxies.other_hand().to_upper()
	var pr := proxies.preferred_hand.to_upper()
	var ap := proxies.anchor_proxy()
	var held: Proxy = proxies.held[proxies.preferred_hand]
	var copy := proxies.proxy_for(target)
	if ap == null:
		return "%s hand: point at the cauldron and hold the trigger." % np
	if held == null or held.source.is_anchor:
		if copy != null and copy.state == Proxy.State.PARKED:
			return "Its mini copy is floating near you (cyan). Reach out and grab it!"
		var again := ""
		if technique == "T" and step_record.get("reuse", false):
			again = "\nUsed it before, but temporary copies vanish: point again."
		return "%s hand: point at the %s bottle (glowing red) and hold the trigger.%s" % [pr, target.display_name, again]
	if held.source != target:
		return "That is %s. Let go, and pick %s." % [(held.source as Ingredient).display_name, target.display_name]
	if in_zone:
		return "Perfect! Let go to pour."
	if technique == "P" and ap.state == Proxy.State.HELD and step_index == 0:
		return "Tip the mini bottle into the white outline.\nTip: you can let go of the mini cauldron, it stays."
	return "Tip the mini bottle into the white outline on the mini cauldron."


# --- UI ---

## The card follows the head lazily: it moves only when it drifts out of view.
func _keep_card_in_view() -> void:
	if not card.visible or _camera == null:
		return
	var head := _camera.global_transform
	var fwd := -head.basis.z
	fwd.y = 0.0
	var to_card := card.global_position - head.origin
	to_card.y = 0.0
	if fwd.length() < 0.01 or to_card.length() < 0.01 or rad_to_deg(fwd.angle_to(to_card)) > 30.0 \
			or absf(to_card.length() - 1.25) > 0.4:
		card.place_in_front(head, 1.25, 0.12)

func _show_card(text: String) -> void:
	card.set_text(text)
	_state_t = 0.0
	if _camera != null:
		card.place_in_front(_camera.global_transform, 1.25, 0.12)


func _build_scroll() -> void:
	var p := LabRoom.SCROLL_POS
	var yaw := atan2(-p.x, -p.z)
	var holder := Node3D.new()
	holder.name = "RecipeScroll"
	add_child(holder)
	holder.global_transform = Transform3D(Basis(Vector3.UP, yaw), p)
	var paper := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.7, 0.82)
	paper.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.64, 0.48)
	m.roughness = 1.0
	paper.material_override = m
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(paper)
	scroll_title = _ink(holder, Vector3(0, 0.33, 0.003), 46, true)
	scroll_sub = _ink(holder, Vector3(0, 0.275, 0.003), 26, false)
	for i in 5:
		var l := _ink(holder, Vector3(-0.3, 0.19 - i * 0.068, 0.003), 36, false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		scroll_lines.append(l)
	scroll_hint = _ink(holder, Vector3(0, -0.27, 0.003), 34, false)
	scroll_hint.width = 0.62 / scroll_hint.pixel_size
	scroll_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scroll_hint.modulate = Color(0.45, 0.12, 0.1)


func _ink(parent: Node3D, pos: Vector3, size: int, bold: bool) -> Label3D:
	var l := Label3D.new()
	l.font_size = size
	l.pixel_size = 0.001
	l.modulate = INK
	l.outline_size = 6 if bold else 0
	l.outline_modulate = INK
	l.shaded = false
	l.double_sided = false
	l.position = pos
	parent.add_child(l)
	return l


func _update_scroll() -> void:
	if recipe.is_empty():
		scroll_title.text = "Recipes"
		scroll_sub.text = "Two potions await"
		for l in scroll_lines:
			l.text = ""
		scroll_hint.text = ""
		return
	scroll_title.text = recipe["name"]
	scroll_sub.text = "~ temporary mini copies ~" if technique == "T" else "~ permanent mini copies ~"
	var steps: Array = recipe["steps"]
	for i in steps.size():
		var d := PotionData.ingredient(steps[i])
		var again := "  (again)" if steps.slice(0, i).has(steps[i]) else ""
		var l := scroll_lines[i]
		var done := i < step_index or state in [State.BREWED, State.FINISHED] or (state == State.POURING and i == step_index)
		if done:
			l.text = "  %d. %s  - done" % [i + 1, d["name"]]
			l.modulate = Color(0.35, 0.45, 0.3, 0.8)
		elif i == step_index and state in [State.STEP]:
			l.text = "> %d. Pour %s%s" % [i + 1, d["name"], again]
			l.modulate = Color(0.55, 0.1, 0.08)
		else:
			l.text = "  %d. %s%s" % [i + 1, d["name"], again]
			l.modulate = INK
	if state == State.BRIEF:
		scroll_hint.text = "Press A when ready."
	elif state == State.BREWED:
		scroll_hint.text = "%s is ready!" % recipe["name"]
	elif state == State.FINISHED:
		scroll_hint.text = "All done. Well brewed!"


func _shelf_label(ing: Ingredient) -> void:
	var l := Label3D.new()
	l.text = ing.display_name
	l.font_size = 26
	l.pixel_size = 0.001
	l.modulate = Color(0.16, 0.1, 0.05)
	l.shaded = false
	l.double_sided = false
	l.position = ing.home.origin + Vector3(0, -0.02, 0.165)
	add_child(l)


# --- Effects ---

func _build_effects() -> void:
	_stream = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.5
	cyl.bottom_radius = 0.5
	cyl.height = 1.0
	cyl.radial_segments = 8
	cyl.rings = 1
	_stream.mesh = cyl
	_stream_material = StandardMaterial3D.new()
	_stream_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stream.material_override = _stream_material
	_stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stream.visible = false
	_stream.top_level = true
	add_child(_stream)

	_splash = _particles(28, 0.5, 0.012)
	_splash.direction = Vector3.UP
	_splash.spread = 50.0
	_splash.initial_velocity_min = 0.4
	_splash.initial_velocity_max = 0.8
	_splash.gravity = Vector3(0, -3.0, 0)
	_splash.emitting = false

	_sparkles = _particles(90, 1.6, 0.01)
	_sparkles.one_shot = true
	_sparkles.explosiveness = 0.85
	_sparkles.direction = Vector3.UP
	_sparkles.spread = 70.0
	_sparkles.initial_velocity_min = 0.8
	_sparkles.initial_velocity_max = 1.6
	_sparkles.gravity = Vector3(0, -0.6, 0)
	_sparkles.position = cauldron.global_position + Vector3(0, Cauldron.LIQUID_Y + 0.05, 0)
	_sparkles.emitting = false

	_steam = _particles(8, 2.6, 0.05)
	_steam.direction = Vector3.UP
	_steam.spread = 12.0
	_steam.initial_velocity_min = 0.08
	_steam.initial_velocity_max = 0.14
	_steam.gravity = Vector3.ZERO
	_steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_steam.emission_sphere_radius = 0.12
	_steam.position = cauldron.global_position + Vector3(0, Cauldron.LIQUID_Y + 0.04, 0)
	_steam.color = Color(1.0, 1.0, 1.0, 0.07)
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 1.6))
	_steam.scale_amount_curve = curve
	_steam.emitting = not DebugFlags.off("steam") and not DebugFlags.off("particles")


func _particles(amount: int, lifetime: float, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	if DebugFlags.off("particles"):
		p.visible = false
	p.amount = amount
	p.lifetime = lifetime
	var s := SphereMesh.new()
	s.radius = size
	s.height = size * 2.0
	s.radial_segments = 6
	s.rings = 3
	p.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.material = m
	p.local_coords = false
	add_child(p)
	return p


## The finished potion rises out of the cauldron and lands on the trophy stand.
func _spawn_trophy() -> void:
	var def := {"id": "trophy_" + technique, "name": recipe["name"], "kind": "round", "liquid": recipe["color"]}
	var node := Node3D.new()
	add_child(node)
	var mi := MeshInstance3D.new()
	mi.mesh = Ingredient.mesh_for(def)
	var m := MeshBatch.material()
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = (recipe["color"] as Color) * 0.35
	mi.material_override = m
	mi.scale = Vector3.ONE * 1.3
	node.add_child(mi)
	var l := Label3D.new()
	l.text = recipe["name"]
	l.font_size = 30
	l.pixel_size = 0.001
	l.modulate = Color(0.95, 0.88, 0.7)
	l.outline_size = 8
	l.outline_modulate = Color(0.1, 0.06, 0.03)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(0, 0.34, 0)
	node.add_child(l)
	var slot := LabRoom.TROPHY_POS + Vector3((part - 0.5) * 0.28, 0.036, 0)
	var start := cauldron.global_position + Vector3(0, Cauldron.LIQUID_Y, 0)
	node.global_position = start
	_trophy_fly[node] = {"from": start, "to": slot, "t": 0.0}
	_trophies.append(node)


func _fly_trophy(delta: float) -> void:
	for node: Node3D in _trophy_fly.keys():
		var f: Dictionary = _trophy_fly[node]
		f["t"] = minf(float(f["t"]) + delta / 2.2, 1.0)
		var t := smoothstep(0.0, 1.0, f["t"])
		node.global_position = (f["from"] as Vector3).lerp(f["to"], t) + Vector3.UP * sin(t * PI) * 0.6
		node.rotation.y = t * TAU
		if f["t"] >= 1.0:
			_trophy_fly.erase(node)
