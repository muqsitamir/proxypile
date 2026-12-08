class_name KitchenLab
extends Node3D
## The kitchen pilot: four dishes, two with temporary mini copies (T), then two with
## permanent ones (P). Each technique cooks an easy dish (8 steps, 5 of the 10 pantry items)
## and then a hard one (15 steps, all 10 items). Items are reused, so a permanent copy can
## save the trip back to the pantry.
##
## One step: hold the mini pot (non-preferred hand) and the mini item (preferred hand), tip
## the mini item into the outline on the mini pot, and let go while it is blue. The real
## item copies the mini item's pose relative to the mini pot.
##
## Nothing tells the participant where the item is: no target highlight, only the white
## hover outline on whatever the ray points at. The outline on the pot appears only once the
## right item is in hand; a wrong item gets a message naming both items.
##
## Also the `world` for ProxyManager (anchor, target_candidates, ghost, on_proxy_released).

signal state_changed

enum State { INTRO, BRIEF, STEP, POURING, SERVED, FINISHED }

## Pour tolerance at the real item: mouth position and item axis.
const POUR_POS_MM := 35.0
const POUR_ANGLE_DEG := 20.0
const POUR_TIME_S := 1.1
const SETTLE_S := 0.15
const RETURN_S := 0.6
const SERVED_PAUSE_S := 3.5
const CHALK := Color(0.95, 0.95, 0.92)
const CHALK_DONE := Color(0.55, 0.85, 0.55)
const CHALK_NOW := Color(1.0, 0.85, 0.45)
const CHALK_DIM := Color(0.75, 0.77, 0.74)
const MAX_LINES := 15

var room: KitchenRoom
var pot: CookPot
var ghost: Ghost
var items: Array[PantryItem] = []
var by_id := {}
var proxies: ProxyManager
var hands := {}
var sounds: LabSounds
var logger: PilotLog
var dishes: Array = KitchenData.dishes()

var state := State.INTRO
var dish_index := 0
var dish: Dictionary = {}
var technique := "T"
var step_index := 0
var target: PantryItem
var goal := Transform3D.IDENTITY # item pose in the pot's frame
var in_zone := false
var pos_error_mm := INF
var angle_error_deg := INF
var step_record := {}
var part_summaries: Array[Dictionary] = []

var anchor: Selectable:
	get:
		return pot

# UI
var card: Panel3D
var board_lines: Array[Label3D] = []
var board_marks: Array[Label3D] = []
var board_title: Label3D
var board_sub: Label3D
var board_hint: Label3D
var _hint_override := ""
var _hint_override_t := 0.0
var _camera: Node3D

var _returning := {} # PantryItem -> {"from": Transform3D, "t": float}
var _pour := {}
var _state_t := 0.0
var _stream: MeshInstance3D
var _stream_material: StandardMaterial3D
var _sprinkle: CPUParticles3D
var _splash: CPUParticles3D
var _sparkles: CPUParticles3D
var _steam: CPUParticles3D
var _plates: Array[Node3D] = []
var _plate_fly := {}
var _was_zone := false
var _b_down := false
var _last_wrong: PantryItem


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
	room = KitchenRoom.new()
	room.name = "KitchenRoom"
	add_child(room)
	pot = CookPot.new()
	add_child(pot)
	pot.position = KitchenRoom.POT_POS
	ghost = Ghost.new()
	pot.add_child(ghost)
	for r in KitchenData.GRID.size():
		for c in (KitchenData.GRID[r] as Array).size():
			var id: String = KitchenData.GRID[r][c]
			var it := PantryItem.new()
			add_child(it)
			it.setup(id)
			# Slight turn so the items do not look lined up by a robot.
			var yaw := deg_to_rad(float(((r * 5 + c) * 37) % 30 - 15))
			it.home = Transform3D(Basis(Vector3.UP, yaw), KitchenRoom.item_home(c, r))
			it.global_transform = it.home
			items.append(it)
			by_id[id] = it
			_shelf_label(it)
	sounds = LabSounds.new()
	add_child(sounds)
	logger = PilotLog.new()
	logger.parts_per_run = dishes.size()
	logger.meta = {"pilot": "kitchen", "pour_tolerance": {"mm": POUR_POS_MM, "deg": POUR_ANGLE_DEG}}
	add_child(logger)
	_build_effects()
	_build_board()
	card = Panel3D.new(Vector2(1.05, 0.8), 34)
	add_child(card)
	card.set_text("")


# --- World interface for ProxyManager ---

func target_candidates() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for it in items:
		if not (state == State.POURING and _pour.get("item") == it):
			out.append(it)
	return out


func on_proxy_released(obj: Selectable) -> void:
	if not (obj is PantryItem):
		return
	var it := obj as PantryItem
	if state == State.STEP and it == target:
		# The hand is already empty here; the item still has the pose it was let go at.
		_pose_error()
		if in_zone:
			_start_pour()
			return
		step_record["misses"] += 1
	_send_home(it)


# --- Flow ---

func show_intro() -> void:
	proxies.active = false
	proxies.clear_all()
	state = State.INTRO
	dish = {}
	_show_card("THE KITCHEN\n\nCook four dishes from the pantry on the back wall. The pot and the pantry " +
		"are out of reach, so you work through MINI COPIES: grab a mini copy, move it, and the real " +
		"thing moves the same way.\n\nThe recipe is on the chalkboard on your left.\n\n" +
		"Press A to begin (right-handed)\nPress B if you are left-handed")
	_update_board()
	state_changed.emit()


func confirm() -> void:
	match state:
		State.INTRO:
			_brief(0)
		State.BRIEF:
			_begin_dish()
		State.FINISHED:
			for p in _plates:
				p.queue_free()
			_plates.clear()
			_plate_fly.clear()
			part_summaries.clear()
			show_intro()


func _brief(i: int) -> void:
	dish_index = i
	dish = dishes[i]
	technique = dish["technique"]
	state = State.BRIEF
	step_index = 0
	proxies.active = false
	proxies.clear_all()
	var np := proxies.other_hand().to_upper()
	var pr := proxies.preferred_hand.to_upper()
	var steps: Array = dish["steps"]
	var head := "DISH %d of %d: %s\n%s, %d steps\n\n" % [i + 1, dishes.size(), (dish["name"] as String).to_upper(),
		"Temporary mini copies" if technique == "T" else "Permanent mini copies", steps.size()]
	var first_of_technique: bool = i == 0 or (dishes[i - 1] as Dictionary)["technique"] != technique
	if not first_of_technique:
		_show_card(head + "Same as before, a longer recipe that uses every item in the pantry.\n\n" +
			("Temporary: a mini copy vanishes when you let go." if technique == "T" else
			"Permanent: mini copies stay where you let go. Every dish starts with none.") +
			"\n\nPress A to start cooking")
	elif technique == "T":
		_show_card((head +
			"1. %s hand: point at the pot and hold the trigger. A mini pot appears in your hand.\n" +
			"2. Read the next step on the chalkboard and find that item in the pantry.\n" +
			"3. %s hand: point at it and hold the trigger. A mini copy appears.\n" +
			"4. Tip it into the outline on the mini pot. When it turns blue, let go: in it goes!\n\n" +
			"Temporary: a mini copy vanishes when you let go, and the item flies back to the shelf. " +
			"Need it again? Point at it again.\n\nPress A to start cooking") % [np, pr])
	else:
		_show_card(head +
			"Same cooking, one change: when you let go, a mini copy STAYS floating where you left it, " +
			"with a cyan outline and a thin line to its real item.\n\n" +
			"- Let go of the mini pot somewhere handy. It waits for you.\n" +
			"- Need an item again? Grab its floating copy. No pointing needed.\n" +
			"- Or point at a floating copy (or its real item): it flies back to your hand.\n\n" +
			"Press A to start cooking")
	_update_board()
	state_changed.emit()


func _begin_dish() -> void:
	card.set_text("")
	proxies.set_mode(technique)
	pot.set_contents(CookPot.START)
	step_index = 0
	logger.begin_part({"technique": technique, "clutter": dish["clutter"], "dish": dish["name"],
		"preferred_hand": proxies.preferred_hand, "steps_planned": dish["steps"]})
	proxies.active = true
	_begin_step()


func _begin_step() -> void:
	state = State.STEP
	_state_t = 0.0
	var steps: Array = dish["steps"]
	target = by_id[steps[step_index]]
	goal = KitchenData.pour_pose(KitchenData.POURS[step_index], target.height, target.half_width, dish["mirror"])
	ghost.hide_ghost()
	in_zone = false
	_was_zone = false
	_last_wrong = null
	var reuse := steps.slice(0, step_index).has(steps[step_index])
	step_record = {"technique": technique, "clutter": dish["clutter"], "dish": dish["name"], "step": step_index + 1,
		"item": target.object_id, "reuse": reuse, "start_ms": Time.get_ticks_msec(), "selected_s": -1.0, "time_s": 0.0,
		"far_selections": 0, "parked_ray_grabs": 0, "touch_grabs": 0, "wrong_grabs": 0, "misses": 0,
		"target_had_copy": proxies.proxy_for(target) != null, "pot_had_copy": proxies.anchor_proxy() != null}
	_update_board()
	state_changed.emit()


func _start_pour() -> void:
	state = State.POURING
	_state_t = 0.0
	step_record["time_s"] = (Time.get_ticks_msec() - int(step_record["start_ms"])) / 1000.0
	step_record["pos_error_mm"] = snappedf(pos_error_mm, 0.1)
	step_record["angle_error_deg"] = snappedf(angle_error_deg, 0.1)
	logger.step_done(step_record)
	var old := pot.contents_color
	var frac := float(step_index + 1) / float((dish["steps"] as Array).size())
	var new_color := old.lerp(target.food, 0.35).lerp(dish["color"], frac * 0.6)
	_pour = {"item": target, "from": target.global_transform, "goal": pot.global_transform * goal,
		"old": old, "new": new_color}
	ghost.hide_ghost()
	_stream_material.albedo_color = target.food
	_splash.color = target.food
	_sprinkle.color = target.food
	sounds.play("glug" if not target.solid else "plop")
	for h in hands:
		(hands[h] as HandInput).haptic(0.5, 0.12)
	_update_board()
	state_changed.emit()


func _finish_pour() -> void:
	var it: PantryItem = _pour["item"]
	_stream.visible = false
	_splash.emitting = false
	_sprinkle.emitting = false
	_send_home(it)
	_pour = {}
	sounds.play("plop")
	pot.excitement = 1.0
	step_index += 1
	if step_index >= (dish["steps"] as Array).size():
		_served()
	else:
		_begin_step()


func _served() -> void:
	state = State.SERVED
	_state_t = 0.0
	proxies.active = false
	ghost.hide_ghost()
	part_summaries.append(logger.end_part())
	sounds.play("chime")
	pot.excitement = 3.0
	pot.set_contents(dish["color"])
	_sparkles.color = (dish["color"] as Color).lightened(0.3)
	_sparkles.restart()
	_sparkles.emitting = true
	for h in hands:
		(hands[h] as HandInput).haptic(0.8, 0.25)
	_spawn_plate()
	_update_board()
	state_changed.emit()


func _after_served() -> void:
	proxies.clear_all()
	if dish_index + 1 < dishes.size():
		_brief(dish_index + 1)
		return
	state = State.FINISHED
	var lines := "ALL FOUR DISHES SERVED!\n\n"
	for s in part_summaries:
		lines += "%s (%s, %s): %.0f s, %d far selections\n" % [s["dish"], "temporary" if s["technique"] == "T" else "permanent",
			s["clutter"], s["time_s"], s["far_selections"]]
	lines += "\nSaved to %s\n\nPress A to cook again" % logger.path
	_show_card(lines)
	_update_board()
	state_changed.emit()


# --- Per frame ---

func _process(delta: float) -> void:
	_state_t += delta
	_move_items(delta)
	if state == State.STEP:
		var driven := proxies.driven_target()
		# The outline on the pot shows only while the right item is in hand.
		if driven == target:
			ghost.show_mesh(target.body.mesh, goal)
		elif ghost.visible:
			ghost.hide_ghost()
		_measure()
		if in_zone and not _was_zone:
			(hands[proxies.preferred_hand] as HandInput).haptic(0.25, 0.03)
		_was_zone = in_zone
		if step_record["selected_s"] < 0.0 and driven == target:
			step_record["selected_s"] = (Time.get_ticks_msec() - int(step_record["start_ms"])) / 1000.0
	elif state == State.POURING:
		_step_pour()
	elif state == State.SERVED:
		if _state_t >= SERVED_PAUSE_S:
			_after_served()
	_fly_plates(delta)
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
		board_hint.text = _hint()
	_keep_card_in_view()


func _measure() -> void:
	if proxies.driven_target() != target:
		in_zone = false
		pos_error_mm = INF
		angle_error_deg = INF
		return
	_pose_error()


## Pose error of the real target item against the goal, in the pot's frame.
func _pose_error() -> void:
	var g := pot.global_transform * goal
	var mouth_goal := g * target.mouth_local()
	pos_error_mm = target.mouth_world().distance_to(mouth_goal) * 1000.0
	angle_error_deg = rad_to_deg(target.axis_world().angle_to(g.basis.y.normalized()))
	in_zone = pos_error_mm <= POUR_POS_MM and angle_error_deg <= POUR_ANGLE_DEG


func _send_home(it: PantryItem) -> void:
	_returning[it] = {"from": it.global_transform, "t": 0.0}


## Items that nobody is moving float back to their spot in the pantry.
func _move_items(delta: float) -> void:
	var driven := proxies.driven_target()
	for it in items:
		if it == driven:
			_returning.erase(it)
			continue
		if not _pour.is_empty() and _pour["item"] == it:
			continue
		if not _returning.has(it):
			if it.global_transform.origin.distance_to(it.home.origin) > 0.001:
				_send_home(it)
			else:
				continue
		var r: Dictionary = _returning[it]
		r["t"] = minf(float(r["t"]) + delta / RETURN_S, 1.0)
		var t := smoothstep(0.0, 1.0, r["t"])
		var from: Transform3D = r["from"]
		var q := from.basis.get_rotation_quaternion().slerp(it.home.basis.get_rotation_quaternion(), t)
		var p := from.origin.lerp(it.home.origin, t) + Vector3.UP * sin(t * PI) * 0.2
		it.global_transform = Transform3D(Basis(q), p)
		if r["t"] >= 1.0:
			it.global_transform = it.home
			_returning.erase(it)


func _step_pour() -> void:
	var it: PantryItem = _pour["item"]
	var t := _state_t
	var settle := clampf(t / SETTLE_S, 0.0, 1.0)
	var from: Transform3D = _pour["from"]
	var to: Transform3D = _pour["goal"]
	it.global_transform = from.interpolate_with(to, smoothstep(0.0, 1.0, settle))
	if t >= SETTLE_S:
		var k := clampf((t - SETTLE_S) / (POUR_TIME_S - SETTLE_S), 0.0, 1.0)
		var mouth := it.mouth_world()
		var surface := pot.surface_below(mouth)
		if it.solid:
			_sprinkle.global_position = mouth
			_sprinkle.emitting = k < 0.8
		else:
			var len := maxf(mouth.y - surface.y, 0.01)
			var width := 0.012 * clampf(k * 5.0, 0.0, 1.0) * (1.0 if k < 0.85 else (1.0 - k) / 0.15)
			_stream.visible = true
			_stream.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(width + 0.001, len, width + 0.001)),
				(mouth + surface) * 0.5)
		_splash.global_position = surface
		_splash.emitting = k < 0.9
		pot.set_contents((_pour["old"] as Color).lerp(_pour["new"], k))
		pot.excitement = maxf(pot.excitement, 1.2)
	if t >= POUR_TIME_S:
		_finish_pour()


# --- Proxy events, halos and hints ---

## No task colours: the anchor copy is yellow, parked copies cyan, and the held item turns
## blue only once it is in the outline.
func _proxy_halo(p: Proxy) -> Color:
	if p.state == Proxy.State.PARKED:
		return PPConfig.HALO_PARKED
	if p.source.is_anchor:
		return PPConfig.HALO_ANCHOR
	if state == State.STEP and p.source == target and in_zone:
		return PPConfig.HALO_IN_ZONE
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
	# A wrong item taken from afar (pointed at, or its parked copy called back) or by touch.
	var taken := event == "create" or (event == "grab" and path in ["touch", "parked_ray"])
	if taken and by_id.has(object_id) and object_id != target.object_id:
		step_record["wrong_grabs"] += 1
		_last_wrong = by_id[object_id]


func _on_wrong_hand(hand: String, object_id: String) -> void:
	var right_hand := "LEFT" if hand == "right" else "RIGHT"
	_hint_override = ("Use your %s hand for the pot." if object_id == "pot" else "Use your %s hand for the pantry items.") % right_hand
	_hint_override_t = 3.0


func _hint() -> String:
	if _hint_override_t > 0.0:
		return _hint_override
	if state == State.POURING:
		return "Sizzle..." if target.solid else "Glug glug..."
	var np := proxies.other_hand().to_upper()
	var pr := proxies.preferred_hand.to_upper()
	var ap := proxies.anchor_proxy()
	var held: Proxy = proxies.held[proxies.preferred_hand]
	var copy := proxies.proxy_for(target)
	if ap == null:
		return "%s hand: point at the pot and hold the trigger." % np
	if held != null and not held.source.is_anchor and held.source != target:
		return "That's the %s. This step needs the %s. Let go and try again." % [
			(held.source as PantryItem).display_name.to_lower(), target.display_name.to_lower()]
	if held == null or held.source.is_anchor:
		if technique == "P" and copy != null and copy.state == Proxy.State.PARKED:
			return "Used it before? Its mini copy may still be floating near you."
		return "Find the %s in the pantry. %s hand: point and hold the trigger." % [target.display_name.to_lower(), pr]
	if in_zone:
		return "Perfect! Let go to add it."
	if technique == "P" and ap.state == Proxy.State.HELD and step_index == 0:
		return "Tip it into the outline on the mini pot.\nTip: you can let go of the mini pot, it stays."
	return "Tip it into the outline on the mini pot."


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


func _build_board() -> void:
	var p := KitchenRoom.BOARD_POS
	var yaw := atan2(-p.x, -p.z)
	var holder := Node3D.new()
	holder.name = "RecipeBoard"
	add_child(holder)
	holder.global_transform = Transform3D(Basis(Vector3.UP, yaw), p)
	var slate := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = KitchenRoom.BOARD_SIZE
	slate.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.24, 0.2)
	m.roughness = 1.0
	slate.material_override = m
	slate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(slate)
	var w := KitchenRoom.BOARD_SIZE.x
	var h := KitchenRoom.BOARD_SIZE.y
	board_title = _chalk(holder, Vector3(0, h / 2 - 0.055, 0.003), 44, true)
	board_sub = _chalk(holder, Vector3(0, h / 2 - 0.105, 0.003), 26, false)
	board_sub.modulate = CHALK_DIM
	for i in MAX_LINES:
		var y := h / 2 - 0.17 - i * 0.054
		var mark := _chalk(holder, Vector3(-w / 2 + 0.05, y, 0.003), 34, true)
		board_marks.append(mark)
		var l := _chalk(holder, Vector3(-w / 2 + 0.09, y, 0.003), 32, false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		board_lines.append(l)
	board_hint = _chalk(holder, Vector3(0, -h / 2 + 0.07, 0.003), 28, false)
	board_hint.width = (w - 0.06) / board_hint.pixel_size
	board_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board_hint.modulate = CHALK_NOW


func _chalk(parent: Node3D, pos: Vector3, size: int, bold: bool) -> Label3D:
	var l := Label3D.new()
	l.font_size = size
	l.pixel_size = 0.001
	l.modulate = CHALK
	l.outline_size = 4 if bold else 0
	l.outline_modulate = Color(0.16, 0.24, 0.2)
	l.shaded = false
	l.double_sided = false
	l.position = pos
	parent.add_child(l)
	return l


func _update_board() -> void:
	for i in MAX_LINES:
		board_lines[i].text = ""
		board_marks[i].text = ""
	if dish.is_empty():
		board_title.text = "Today's Menu"
		board_sub.text = "four dishes, two kinds of mini copies"
		for i in dishes.size():
			var d: Dictionary = dishes[i]
			board_lines[i * 2].text = "%d. %s" % [i + 1, d["name"]]
			board_lines[i * 2].modulate = CHALK
			board_lines[i * 2 + 1].text = "    %s, %d steps" % ["temporary" if d["technique"] == "T" else "permanent",
				(d["steps"] as Array).size()]
			board_lines[i * 2 + 1].modulate = CHALK_DIM
		board_hint.text = ""
		return
	board_title.text = dish["name"]
	board_sub.text = "dish %d of %d  -  %s mini copies" % [dish_index + 1, dishes.size(),
		"temporary" if technique == "T" else "permanent"]
	var steps: Array = dish["steps"]
	var all_done := state in [State.SERVED, State.FINISHED]
	for i in steps.size():
		var it: PantryItem = by_id[steps[i]]
		var l := board_lines[i]
		var mark := board_marks[i]
		var done := all_done or i < step_index or (state == State.POURING and i == step_index)
		l.text = it.verb
		if done:
			mark.text = "✓"
			mark.modulate = CHALK_DONE
			l.modulate = CHALK_DONE.darkened(0.15)
		elif i == step_index and state == State.STEP:
			mark.text = "▶"
			mark.modulate = CHALK_NOW
			l.modulate = CHALK_NOW
		else:
			mark.text = "•"
			mark.modulate = CHALK_DIM
			l.modulate = CHALK
	if state == State.BRIEF:
		board_hint.text = "Press A when ready."
	elif state == State.SERVED:
		board_hint.text = "%s is served!" % dish["name"]
	elif state == State.FINISHED:
		board_hint.text = "All done. Delicious!"


func _shelf_label(it: PantryItem) -> void:
	var l := Label3D.new()
	l.text = it.display_name
	l.font_size = 30
	l.pixel_size = 0.001
	l.modulate = Color(0.2, 0.15, 0.1)
	l.shaded = false
	l.double_sided = false
	l.position = Vector3(it.home.origin.x, it.home.origin.y - 0.025, KitchenRoom.PANTRY_Z + KitchenRoom.PANTRY_SIZE.z / 2 - 0.011)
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

	_sprinkle = _particles(40, 0.45, 0.006)
	_sprinkle.direction = Vector3.DOWN
	_sprinkle.spread = 15.0
	_sprinkle.initial_velocity_min = 0.1
	_sprinkle.initial_velocity_max = 0.3
	_sprinkle.gravity = Vector3(0, -4.0, 0)
	_sprinkle.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sprinkle.emission_sphere_radius = 0.015
	_sprinkle.emitting = false

	_splash = _particles(20, 0.4, 0.008)
	_splash.direction = Vector3.UP
	_splash.spread = 50.0
	_splash.initial_velocity_min = 0.3
	_splash.initial_velocity_max = 0.6
	_splash.gravity = Vector3(0, -3.0, 0)
	_splash.emitting = false

	_sparkles = _particles(70, 1.4, 0.01)
	_sparkles.one_shot = true
	_sparkles.explosiveness = 0.85
	_sparkles.direction = Vector3.UP
	_sparkles.spread = 60.0
	_sparkles.initial_velocity_min = 0.6
	_sparkles.initial_velocity_max = 1.3
	_sparkles.gravity = Vector3(0, -0.8, 0)
	_sparkles.position = pot.global_position + Vector3(0, CookPot.CONTENT_Y + 0.05, 0)
	_sparkles.emitting = false

	_steam = _particles(8, 2.4, 0.05)
	_steam.direction = Vector3.UP
	_steam.spread = 12.0
	_steam.initial_velocity_min = 0.08
	_steam.initial_velocity_max = 0.14
	_steam.gravity = Vector3.ZERO
	_steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_steam.emission_sphere_radius = 0.1
	_steam.position = pot.global_position + Vector3(0, CookPot.RIM_Y + 0.02, 0)
	_steam.color = Color(1.0, 1.0, 1.0, 0.12)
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


## The finished dish rises out of the pot on a plate and lands on the serving counter.
func _spawn_plate() -> void:
	var node := Node3D.new()
	add_child(node)
	var mb := MeshBatch.new()
	var c: Color = dish["color"]
	mb.lathe(Transform3D.IDENTITY, [Vector2(0, 0), Vector2(0.07, 0.0), Vector2(0.11, 0.018), Vector2(0.115, 0.022),
		Vector2(0.0, 0.012)], [Color.WHITE, Color.WHITE, Color.WHITE, Color(0.85, 0.75, 0.5), Color.WHITE], 20, false)
	mb.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0)), Vector3(0.075, 0.035, 0.075), c, 12, 6, 0.75, false)
	for k in 5:
		var a := TAU * k / 5.0
		mb.sphere(Transform3D(Basis.IDENTITY, Vector3(cos(a) * 0.04, 0.055, sin(a) * 0.04)), Vector3(0.016, 0.01, 0.016),
			c.lightened(0.35) if k % 2 == 0 else Color(0.3, 0.55, 0.25), 6, 4, 0.8, false)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.to_mesh()
	var m := MeshBatch.material()
	m.roughness = 0.4
	mi.material_override = m
	node.add_child(mi)
	var l := Label3D.new()
	l.text = dish["name"]
	l.font_size = 30
	l.pixel_size = 0.001
	l.modulate = Color(1, 1, 1)
	l.outline_size = 8
	l.outline_modulate = Color(0.15, 0.1, 0.05)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = Vector3(0, 0.14, 0)
	node.add_child(l)
	var slot := KitchenRoom.serve_slot(dish_index) + Vector3(0, 0.006, 0)
	var start := pot.global_position + Vector3(0, CookPot.CONTENT_Y, 0)
	node.global_position = start
	_plate_fly[node] = {"from": start, "to": slot, "t": 0.0}
	_plates.append(node)


func _fly_plates(delta: float) -> void:
	for node: Node3D in _plate_fly.keys():
		var f: Dictionary = _plate_fly[node]
		f["t"] = minf(float(f["t"]) + delta / 2.0, 1.0)
		var t := smoothstep(0.0, 1.0, f["t"])
		node.global_position = (f["from"] as Vector3).lerp(f["to"], t) + Vector3.UP * sin(t * PI) * 0.5
		node.rotation.y = t * TAU
		if f["t"] >= 1.0:
			_plate_fly.erase(node)
