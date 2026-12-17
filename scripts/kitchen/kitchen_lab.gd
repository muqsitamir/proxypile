class_name KitchenLab
extends Node3D
## The kitchen pilot: four dishes, two with temporary mini copies (T), then two with
## permanent ones (P). Each technique cooks an easy dish (8 steps, 5 of the 10 pantry items)
## and then a hard one (15 steps, all 10 items). Items are reused, so a permanent copy can
## save the trip back to the pantry.
##
## One step: hold the mini pot (non-preferred hand) and the mini item (preferred hand), tip
## the mini item into the outline on the mini pot; once it is there (blue) it pours in by
## itself, as if let go there (AUTO_POUR_S). The real
## item copies the mini item's pose relative to the mini pot.
##
## Nothing tells the participant where the item is: no target highlight, only the white
## hover outline on whatever the ray points at. The outline on the pot appears only once the
## right item is in hand; a wrong item gets a message naming both items.
##
## Also the `world` for ProxyManager (anchor, target_candidates, ghost, on_proxy_released).

signal state_changed

enum State { MENU, BRIEF, STEP, POURING, SERVED, SURVEY, FINISHED }

## Pour tolerance at the real item: mouth position and item axis.
const POUR_POS_MM := 35.0
const POUR_ANGLE_DEG := 20.0
const POUR_TIME_S := 1.1
## Taking an item from the pantry needs real aim: the ray must hit the item itself (its box),
## with no near-miss margin around it. Selection is instant once aimed.
const ASSIST_RADIUS_M := 0.0
## Pointing must hit the item's own shape, not just its bounding box (PantryItem.shape_hit_local).
const EXACT_SHAPE_HIT := true
## Held in the outline this long, the item pours in by itself (no need to let go).
const AUTO_POUR_S := 0.25
const SETTLE_S := 0.15
const RETURN_S := 0.6
const SERVED_PAUSE_S := 3.5
const CHALK := Color(0.95, 0.95, 0.92)
const CHALK_DONE := Color(0.55, 0.85, 0.55)
const CHALK_NOW := Color(1.0, 0.85, 0.45)
const CHALK_DIM := Color(0.75, 0.77, 0.74)
const MAX_LINES := 15
## Trials ask the workload questions in the headset after every dish, and the preference
## questions after the last one (KitchenSurvey); the answers go into the run's log.
const ASK_IN_VR := true

var room: KitchenRoom
var island: KitchenIsland
var pot: CookPot
var pantry: KitchenPantry
var board: RecipeBoard
var counter: ServingCounter
var ghost: Ghost
var items: Array[PantryItem] = []
var by_id := {}
var proxies: ProxyManager
var hands := {}
var sounds: LabSounds
var fx: KitchenFX
var logger: PilotLog
## The dishes of the current run (tutorial or trial).
var dishes: Array = []
## "tutorial" or "trial".
var run_kind := ""
var trial_seed := 0

var state := State.MENU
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
var probe: RenderProbe
var chef: ChefRat
var survey: KitchenSurvey
var _survey_kind := "" # "dish" or "end"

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
var _zone_t := 0.0
var _b_down := false
var _x_down := false
var _last_wrong: PantryItem
var _item_shadows := {} # PantryItem -> MeshInstance3D on its shelf spot
var critters: Node # KitchenCritters (goldfish bowl), if the scene has one
var _fish_panic := false
var _wrong_hand_frame := -1
var _pose_t := 0.0
var _fps_sum := 0.0
var _fps_n := 0
var _fps_min := INF
const POSE_HZ := 30.0


func setup(p_proxies: ProxyManager, left: HandInput, right: HandInput, camera: Node3D) -> void:
	proxies = p_proxies
	hands = {"left": left, "right": right}
	_camera = camera
	fx.camera = camera
	proxies.halo_rule = _proxy_halo
	proxies.proxy_event.connect(_on_proxy_event)
	proxies.wrong_hand.connect(_on_wrong_hand)
	# Connected after ProxyManager's own handlers, so the press has been handled already.
	for h in hands:
		(hands[h] as HandInput).grab_started.connect(_on_trigger.bind(h))
	right.confirmed.connect(confirm)
	survey.hands = hands
	# Diagnostics for the flat-colour view fault (scripts/pilot/render_probe.gd).
	probe = RenderProbe.new()
	probe.camera = camera
	probe.context = func() -> String: return str(_event_context())
	add_child(probe)
	if HitchTest.wanted():
		var hitch := HitchTest.new()
		hitch.camera = camera
		hitch.pot = pot
		hitch.probe = probe
		add_child(hitch)
	show_menu()


func _ready() -> void:
	# The room, island, pot, pantry, items, board and counter are nodes in scenes/kitchen.tscn
	# (kitchen_main.gd hands them over before adding this node).
	ghost = Ghost.new()
	pot.add_child(ghost)
	for it in pantry.items():
		it.home = it.global_transform
		items.append(it)
		by_id[it.object_id] = it
		_shelf_label(it)
		_item_shadows[it] = _soft_shadow(it.home.origin, it.half_width * 1.5, 0.45)
	sounds = LabSounds.new()
	add_child(sounds)
	var window := Node3D.new()
	window.name = "WindowSound"
	add_child(window)
	window.global_position = Vector3(KitchenRoom.X0 + 0.1, 1.7, -2.0)
	sounds.add_ambience(pot, window)
	for n in get_tree().get_nodes_in_group("kitchen_cheer"):
		if n.has_signal("sound"):
			n.connect("sound", _critter_sound)
		if n.has_method("set_fish_panic"):
			critters = n
	fx = KitchenFX.new()
	add_child(fx)
	logger = PilotLog.new()
	logger.meta = {"pilot": "kitchen", "pour_tolerance": {"mm": POUR_POS_MM, "deg": POUR_ANGLE_DEG},
		"assist_radius_m": ASSIST_RADIUS_M, "exact_shape_hit": EXACT_SHAPE_HIT, "auto_pour_s": AUTO_POUR_S}
	add_child(logger)
	_build_effects()
	_build_board()
	card = Panel3D.new(Vector2(0.95, 0.85), 38)
	# Word wrapping drops blank lines; the card texts are short lines written by hand.
	card.label.autowrap_mode = TextServer.AUTOWRAP_OFF
	add_child(card)
	card.set_text("")
	survey = KitchenSurvey.new()
	survey.finished.connect(_on_survey_finished)
	add_child(survey)
	# Chef Ratatouille stands on a crate on the board's left, facing the seat.
	chef = ChefRat.new()
	chef.sounds = sounds
	add_child(chef)
	var spot := board.global_transform * Vector3(-RecipeBoard.SIZE.x / 2 - 0.3, 0.0, 0.15)
	chef.global_position = Vector3(spot.x, 0.0, spot.z)
	chef.face_toward(Vector3.ZERO)
	chef.scale = Vector3.ONE * 1.2
	chef.said.connect(func(text: String) -> void: logger.event("chef_says", "", "", "", {"text": text}))


## Hands over the scene's kitchen nodes; call before adding this node to the tree.
func use_scene(p_room: KitchenRoom, p_island: KitchenIsland, p_pot: CookPot, p_pantry: KitchenPantry,
		p_board: RecipeBoard, p_counter: ServingCounter) -> void:
	room = p_room
	island = p_island
	pot = p_pot
	pantry = p_pantry
	board = p_board
	counter = p_counter


# --- World interface for ProxyManager ---

func target_candidates() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if state == State.SURVEY:
		return out
	for it in items:
		if not (state == State.POURING and _pour.get("item") == it):
			out.append(it)
	return out


func on_proxy_released(obj: Selectable) -> void:
	if not (obj is PantryItem):
		return
	var it := obj as PantryItem
	var copy := proxies.proxy_for(it)
	if copy != null and copy.spent:
		return # already poured; the copy just parks where it was let go
	if state == State.STEP and it == target:
		# The hand is already empty here; the item still has the pose it was let go at.
		_pose_error()
		if in_zone:
			_start_pour()
			return
		step_record["misses"] += 1
		sounds.play("whoosh")
		chef.say_for("miss", 25.0)
	_send_home(it)


# --- Flow ---

func show_menu() -> void:
	proxies.active = false
	proxies.clear_all()
	_clear_plates()
	counter.clear_tickets()
	state = State.MENU
	dish = {}
	dishes = []
	run_kind = ""
	survey.stop()
	_survey_kind = ""
	chef.set_quiet(false)
	chef.say_for("welcome", 90.0)
	_show_menu_card()
	_update_board()
	state_changed.emit()


func _show_menu_card() -> void:
	_show_card("THE KITCHEN\n\nA   Tutorial\nB   Trial\n\nYour main hand: %s\n(press X to switch)" %
		proxies.preferred_hand.to_upper())


func start_tutorial() -> void:
	_start_run("tutorial", KitchenData.tutorial_plan(), 0)


## `seed` 0 picks a random one; it is logged so the order can be reproduced.
func start_trial(seed := 0) -> void:
	if seed == 0:
		seed = int(Time.get_unix_time_from_system() * 1000.0) % 1000000007 + 1
	_start_run("trial", KitchenData.trial_plan(seed), seed)


func _start_run(kind: String, plan: Array, seed: int) -> void:
	run_kind = kind
	trial_seed = seed
	dishes = plan
	part_summaries.clear()
	_clear_plates()
	var order := []
	for d: Dictionary in dishes:
		order.append({"technique": d["technique"], "clutter": d["clutter"], "dish": d["name"], "steps": d["steps"]})
	logger.new_run({"kind": kind, "seed": seed, "order": order, "preferred_hand": proxies.preferred_hand})
	var names := []
	for d: Dictionary in dishes:
		names.append(d["name"])
	counter.show_tickets(names)
	_brief(0)


func confirm() -> void:
	match state:
		State.MENU:
			start_tutorial()
		State.BRIEF:
			_begin_dish()
		State.FINISHED:
			show_menu()


func _clear_plates() -> void:
	for p in _plates:
		p.queue_free()
	_plates.clear()
	_plate_fly.clear()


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
	var what := "TEMPORARY" if technique == "T" else "PERMANENT"
	var rule := ("After use, the copy disappears." if technique == "T" else
		"After use, the copy stays in the air.\nGrab it again to reuse it.")
	if run_kind == "tutorial":
		var text := "TUTORIAL %d of %d\n%s copies\n\n" % [i + 1, dishes.size(), what]
		if i == 0:
			text += ("%s hand: point at the pot,\nhold the trigger.\n\n" +
				"%s hand: point at the item,\nhold the trigger.\n\n" +
				"Tip it into the outline.\nIt pours in by itself.\n\n") % [np, pr]
		_show_card(text + rule + "\n\nA: start")
	else:
		_show_card("DISH %d of %d\n%s copies\n\n%s\n\nA: start" % [i + 1, dishes.size(), what, rule])
	_update_board()
	if i > 0:
		chef.say_for("brief")
	state_changed.emit()


func _begin_dish() -> void:
	card.set_text("")
	proxies.set_mode(technique)
	counter.set_current(dish_index)
	pot.set_contents(CookPot.START)
	step_index = 0
	logger.begin_part({"run": run_kind, "position": dish_index + 1, "technique": technique, "clutter": dish["clutter"],
		"dish": dish["name"], "preferred_hand": proxies.preferred_hand, "steps_planned": dish["steps"]})
	proxies.active = true
	_begin_step()


func _begin_step() -> void:
	state = State.STEP
	_state_t = 0.0
	var steps: Array = dish["steps"]
	target = by_id[steps[step_index]]
	goal = KitchenData.pour_pose(KitchenData.POURS[step_index], target.height, target.half_width,
		proxies.preferred_hand == "left")
	ghost.hide_ghost()
	in_zone = false
	_was_zone = false
	_zone_t = 0.0
	_last_wrong = null
	var reuse := steps.slice(0, step_index).has(steps[step_index])
	step_record = {"technique": technique, "clutter": dish["clutter"], "dish": dish["name"], "step": step_index + 1,
		"run": run_kind, "position": dish_index + 1, "item": target.object_id, "reuse": reuse, "start_ms": Time.get_ticks_msec(), "selected_s": -1.0, "time_s": 0.0,
		"far_selections": 0, "parked_ray_grabs": 0, "touch_grabs": 0, "wrong_grabs": 0, "misses": 0,
		"target_had_copy": proxies.proxy_for(target) != null, "pot_had_copy": proxies.anchor_proxy() != null,
		"first_hover_s": -1.0, "target_path": "", "target_grabs": 0, "pot_grabs": 0, "empty_clicks": 0,
		"empty_click_deg": [], "pot_empty_clicks": 0, "wrong_hand": 0, "fish_clicks": 0,
		"copies_standing": proxies.standing_count(), "tracking_lost_s": 0.0}
	if _camera != null:
		var head := _camera.global_position
		var d := head.distance_to(target.world_bounds_center())
		step_record["shelf_distance_m"] = snappedf(d, 0.001)
		step_record["target_span_deg"] = snappedf(rad_to_deg(2.0 * atan(target.world_bounds_radius() / d)), 0.01)
	_fps_sum = 0.0
	_fps_n = 0
	_fps_min = INF
	_pose_t = 0.0
	_update_board()
	state_changed.emit()


func _start_pour() -> void:
	state = State.POURING
	_state_t = 0.0
	step_record["time_s"] = (Time.get_ticks_msec() - int(step_record["start_ms"])) / 1000.0
	step_record["pos_error_mm"] = snappedf(pos_error_mm, 0.1)
	step_record["angle_error_deg"] = snappedf(angle_error_deg, 0.1)
	var sel: float = step_record["selected_s"]
	step_record["manip_s"] = snappedf(float(step_record["time_s"]) - sel, 0.001) if sel >= 0.0 else -1.0
	var degs: Array = step_record["empty_click_deg"]
	var mean := 0.0
	for dg in degs:
		mean += float(dg)
	step_record["empty_click_deg_mean"] = snappedf(mean / degs.size(), 0.01) if not degs.is_empty() else ""
	step_record["fps_mean"] = snappedf(_fps_sum / _fps_n, 0.1) if _fps_n > 0 else 0.0
	step_record["fps_min"] = snappedf(_fps_min, 0.1) if _fps_n > 0 else 0.0
	step_record["tracking_lost_s"] = snappedf(float(step_record["tracking_lost_s"]), 0.001)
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
	sounds.play_step(step_index)
	fx.praise(_pot_text_point())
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
	sounds.play("bell")
	fx.banner(pot.global_position + Vector3(0, 0.85, 0), "SERVED!", dish["name"])
	fx.confetti(pot.global_position + Vector3(0, CookPot.RIM_Y + 0.1, 0))
	get_tree().call_group("kitchen_cheer", "cheer")
	sounds.play("meow")
	chef.say_for("served")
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
	if run_kind == "trial" and ASK_IN_VR:
		_ask("dish", "DISH %d of %d  ·  %s copies" % [dish_index + 1, dishes.size(),
			"temporary" if technique == "T" else "permanent"], KitchenSurvey.DISH_QUESTIONS)
		return
	_next_dish()


func _next_dish() -> void:
	if dish_index + 1 < dishes.size():
		_brief(dish_index + 1)
		return
	if run_kind == "trial" and ASK_IN_VR and _survey_kind != "end":
		_ask("end", "YOUR PREFERENCE", KitchenSurvey.END_QUESTIONS)
		return
	_finish()


func _finish() -> void:
	state = State.FINISHED
	_survey_kind = ""
	chef.set_quiet(false)
	if run_kind == "tutorial":
		_show_card("TUTORIAL DONE!\n\nA: back to the menu")
	else:
		_show_card("ALL DONE!\nThank you.\n\nA: back to the menu")
		chef.say_for("finished")
	_update_board()
	state_changed.emit()


## Shows the questionnaire panel; _on_survey_finished carries on.
func _ask(kind: String, title: String, questions: Array) -> void:
	state = State.SURVEY
	_survey_kind = kind
	_state_t = 0.0
	card.set_text("")
	var head := _camera.global_transform if _camera != null else Transform3D(Basis.IDENTITY, Vector3(0, 1.2, 0))
	survey.start(title, questions, head)
	chef.set_quiet(true)
	if (kind == "dish" and dish_index == 0) or kind == "end":
		chef.say_for("survey")
	_update_board()
	state_changed.emit()


func _on_survey_finished(answers: Dictionary) -> void:
	if state != State.SURVEY:
		return
	sounds.play("ding")
	if _survey_kind == "dish":
		logger.survey(dish_index + 1, answers)
		chef.set_quiet(false)
		_next_dish()
	else:
		logger.preferences(answers)
		_finish()


# --- Per frame ---

func _process(delta: float) -> void:
	_state_t += delta
	_move_items(delta)
	# Shelf shadows fade out while their item is away.
	for it: PantryItem in _item_shadows:
		var away := it.global_transform.origin.distance_to(it.home.origin)
		(_item_shadows[it] as MeshInstance3D).transparency = clampf(away / 0.08, 0.0, 1.0)
	_check_fish()
	if state == State.STEP:
		_track_step(delta)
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
		# In the outline: pours in by itself, as if let go there (T: the copy vanishes,
		# P: it stays in the air where it is).
		_zone_t = _zone_t + delta if in_zone else 0.0
		if _zone_t >= AUTO_POUR_S:
			_zone_t = 0.0
			step_record["auto_pour"] = true
			var held := proxies.held_proxy(proxies.preferred_hand)
			if technique == "P" and held != null:
				# Permanent: the hand keeps the copy (to move it out of the way and let go
				# where it suits); it just stops moving the real item.
				held.spent = true
				_pose_error()
				_start_pour()
			else:
				proxies._on_grab_ended(proxies.preferred_hand)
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
	if state == State.MENU:
		var b := (hands["right"] as HandInput).button("by_button")
		if b and not _b_down:
			start_trial()
		_b_down = b
		var x := (hands["left"] as HandInput).button("ax_button")
		if x and not _x_down:
			proxies.set_preferred_hand(proxies.other_hand())
			_show_menu_card()
		_x_down = x
	if state in [State.STEP, State.POURING]:
		board_hint.text = _hint()
	_keep_card_in_view()
	if survey.active and _camera != null:
		var head := _camera.global_transform
		var fwd := -head.basis.z
		fwd.y = 0.0
		var to_panel := survey.global_position - head.origin
		to_panel.y = 0.0
		if fwd.length() > 0.01 and to_panel.length() > 0.01 and (rad_to_deg(fwd.angle_to(to_panel)) > 40.0
				or absf(to_panel.length() - 1.1) > 0.45):
			survey.place(head)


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
	if p.state == Proxy.State.PARKED or p.spent:
		return PPConfig.HALO_PARKED
	if p.source.is_anchor:
		return PPConfig.HALO_ANCHOR
	if state == State.STEP and p.source == target and in_zone:
		return PPConfig.HALO_IN_ZONE
	return PPConfig.HALO_PROXY


func _on_proxy_event(event: String, object_id: String, hand: String, path: String) -> void:
	var in_step := state == State.STEP
	logger.event(event, object_id, hand, path, _event_context())
	if probe != null and event != "hover":
		probe.write("%s %s %s %s  | %s" % [event, object_id, hand, path, _event_context()])
	if event == "create":
		sounds.play("pop")
	if state != State.STEP and state != State.POURING:
		return
	if in_step and target != null and object_id == target.object_id:
		if event == "hover" and float(step_record["first_hover_s"]) < 0.0:
			step_record["first_hover_s"] = _step_seconds()
		# How the target was last taken: a new copy, its floating copy by pointing, or by touch.
		if event == "create":
			step_record["target_path"] = "create"
			step_record["target_grabs"] += 1
		elif event == "fly_to_hand":
			step_record["target_path"] = "parked_ray"
		elif event == "grab" and path != "ray": # "ray" grabs follow a create, counted above
			if path == "touch":
				step_record["target_path"] = "touch"
			step_record["target_grabs"] += 1
	if in_step and object_id == "pot" and (event == "create" or (event == "grab" and path != "ray")):
		step_record["pot_grabs"] += 1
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
		sounds.play("wrong")
		(hands[hand] as HandInput).haptic(0.6, 0.15)


func _on_wrong_hand(hand: String, object_id: String) -> void:
	_wrong_hand_frame = Engine.get_process_frames()
	if state == State.STEP:
		step_record["wrong_hand"] += 1
	logger.event("wrong_hand", object_id, hand, "ray", _event_context())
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
		return "%s hand: point at the pot, hold the trigger." % np
	if held != null and held.spent:
		return "Let go of the %s copy (it stays).\nThen find the %s." % [
			(held.source as PantryItem).display_name.to_lower(), target.display_name.to_lower()]
	if held != null and not held.source.is_anchor and held.source != target:
		return "That's the %s. Find the %s." % [(held.source as PantryItem).display_name.to_lower(),
			target.display_name.to_lower()]
	if held == null or held.source.is_anchor:
		if technique == "P" and copy != null and copy.state == Proxy.State.PARKED:
			return "Used it before? Grab its floating copy."
		return "Find the %s. %s hand: point, hold the trigger." % [target.display_name.to_lower(), pr]
	if in_zone:
		return "Hold it there..."
	if technique == "P" and ap.state == Proxy.State.HELD and step_index == 0:
		return "Tip it into the outline.\nYou can let go of the mini pot. It stays."
	return "Tip it into the outline."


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
	# Label3D gives an empty line no height; a no-break space keeps the gaps between sections.
	card.set_text(text.replace("\n\n", "\n\u2800\n"))
	_state_t = 0.0
	if _camera != null:
		card.place_in_front(_camera.global_transform, 1.25, 0.12)
	# A quick, gentle pop-in instead of appearing all at once.
	card.scale = Vector3.ONE * 0.9
	var tw := card.create_tween()
	tw.tween_property(card, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build_board() -> void:
	var holder := board
	var w := RecipeBoard.SIZE.x
	var h := RecipeBoard.SIZE.y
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
	l.outline_modulate = RecipeBoard.SLATE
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
		board_title.text = "Welcome!"
		board_sub.text = ""
		board_lines[1].text = "Choose on the card"
		board_lines[2].text = "in front of you."
		for i in [1, 2]:
			board_lines[i].modulate = CHALK
		board_hint.text = ""
		return
	board_title.text = dish["name"]
	board_sub.text = "%s %d of %d  -  %s copies" % ["tutorial" if run_kind == "tutorial" else "dish", dish_index + 1,
		dishes.size(), "temporary" if technique == "T" else "permanent"]
	var steps: Array = dish["steps"]
	var all_done := state in [State.SERVED, State.SURVEY, State.FINISHED]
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
		board_hint.text = "Served!"
	elif state == State.SURVEY:
		board_hint.text = "A few questions on the panel."
	elif state == State.FINISHED:
		board_hint.text = "All done!"


## Name tag on the board's front edge under the item (a child of the pantry, so it moves
## with it).
func _shelf_label(it: PantryItem) -> void:
	var l := Label3D.new()
	l.text = it.display_name
	l.font_size = 30
	l.pixel_size = 0.001
	l.modulate = Color(0.2, 0.15, 0.1)
	l.shaded = false
	l.double_sided = false
	var local := pantry.to_local(it.home.origin)
	l.position = Vector3(local.x, local.y - 0.025, KitchenPantry.SIZE.z / 2 - 0.011)
	pantry.add_child(l)
	# Cream card behind the name.
	var card_mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.2, 0.03)
	card_mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.93, 0.86)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	card_mi.material_override = m
	card_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card_mi.position = l.position - Vector3(0, 0, 0.002)
	pantry.add_child(card_mi)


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
	var sh := _soft_shadow(Vector3.ZERO, 0.13, 0.4)
	sh.top_level = false
	sh.reparent(node, false)
	sh.position = Vector3(0, -0.001, 0)
	sh.visible = false
	node.set_meta("shadow", sh)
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
	var slot := counter.slot(dish_index % 4) + Vector3(0, 0.006, 0)
	var start := pot.global_position + Vector3(0, CookPot.CONTENT_Y, 0)
	node.global_position = start
	_plate_fly[node] = {"from": start, "to": slot, "t": 0.0, "dish": dish_index}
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
			(node.get_meta("shadow") as Node3D).visible = true
			counter.stamp(int(f["dish"]))
			sounds.play("stamp")


## Where feedback text appears: just above the pot, below the sightlines to the pantry, so it
## never covers the next item.
func _pot_text_point() -> Vector3:
	return pot.global_position + Vector3(0, CookPot.RIM_Y - 0.02, 0.12)


## A soft dark disc lying flat at world point `at` (contact shadow; the scene has no real ones).
func _soft_shadow(at: Vector3, radius: float, alpha: float) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	q.orientation = PlaneMesh.FACE_Y
	var mi := MeshInstance3D.new()
	mi.mesh = q
	var m := KitchenPiece.soft_material(false).duplicate() as StandardMaterial3D
	m.vertex_color_use_as_albedo = false
	m.albedo_color = Color(0.1, 0.07, 0.05, alpha)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	add_child(mi)
	mi.global_position = at + Vector3.UP * 0.003
	return mi


func _critter_sound(id: String) -> void:
	if id == "chirp":
		sounds.chirp()
	else:
		sounds.play(id)


# --- Measures (log) ---

func _step_seconds() -> float:
	return snappedf((Time.get_ticks_msec() - int(step_record.get("start_ms", Time.get_ticks_msec()))) / 1000.0, 0.001)


## Which dish and step an event belongs to, and what the step asks for.
func _event_context() -> Dictionary:
	if dish.is_empty() or state not in [State.STEP, State.POURING]:
		return {"state": State.keys()[state]}
	return {"state": State.keys()[state], "dish": dish_index + 1, "step": step_index + 1,
		"target": target.object_id if target != null else ""}


## Every trigger press, after ProxyManager has handled it. One that took nothing (and was not
## a wrong-hand press) is an empty click: the ray was off every item. For the main hand the
## angle between the ray and the target's centre is kept, to see how near the miss was.
func _on_trigger(hand: String) -> void:
	var input: HandInput = hands[hand]
	if not input.is_tracking():
		return
	if state == State.SURVEY:
		survey.click(hand)
		return
	var aim := input.aim_transform()
	var o := aim.origin
	var dir := -aim.basis.z.normalized()
	if _aims_at_fish(o, dir) and proxies.held[hand] == null:
		_fish_panic = true
		critters.call("set_fish_panic", true)
		sounds.play("plop", 1.6)
		if state == State.STEP:
			step_record["fish_clicks"] += 1
		logger.event("fishbowl", "", hand, "ray", _event_context())
		return
	if state != State.STEP or not proxies.active or proxies.held[hand] != null:
		return
	if _wrong_hand_frame == Engine.get_process_frames():
		return
	var ctx := _event_context()
	if hand == proxies.preferred_hand:
		var deg := snappedf(rad_to_deg(dir.angle_to(target.world_bounds_center() - o)), 0.01)
		step_record["empty_clicks"] += 1
		(step_record["empty_click_deg"] as Array).append(deg)
		ctx["target_deg"] = deg
	else:
		step_record["pot_empty_clicks"] += 1
	logger.event("empty_click", "", hand, "ray", ctx)


func _aims_at_fish(o: Vector3, dir: Vector3) -> bool:
	if critters == null:
		return false
	var sp: Vector4 = critters.call("fishbowl_sphere")
	var c := Vector3(sp.x, sp.y, sp.z)
	var t := (c - o).dot(dir)
	return t > 0.0 and (o + dir * t).distance_to(c) <= sp.w


## The goldfish calms down once no hand points at the bowl any more.
func _check_fish() -> void:
	if not _fish_panic:
		return
	for h in hands:
		var input: HandInput = hands[h]
		if input.is_tracking():
			var aim := input.aim_transform()
			if _aims_at_fish(aim.origin, -aim.basis.z.normalized()):
				return
	_fish_panic = false
	critters.call("set_fish_panic", false)


## Per frame during a step: tracking loss, frame rate, and the 30 Hz pose stream.
func _track_step(delta: float) -> void:
	var l: HandInput = hands["left"]
	var r: HandInput = hands["right"]
	if not (l.is_tracking() and r.is_tracking()):
		step_record["tracking_lost_s"] += delta
	if delta > 0.0:
		var fps := 1.0 / delta
		_fps_sum += fps
		_fps_n += 1
		_fps_min = minf(_fps_min, fps)
	_pose_t -= delta
	if _pose_t > 0.0:
		return
	_pose_t += 1.0 / POSE_HZ
	if _pose_t < 0.0:
		_pose_t = 0.0
	var tag := "%s:%d:%d" % [run_kind, dish_index + 1, step_index + 1]
	if _camera != null:
		logger.pose(tag, "head", _camera.global_transform)
	logger.pose(tag, "left", l.grab_transform())
	logger.pose(tag, "right", r.grab_transform())
	logger.pose(tag, "target", target.global_transform)
	var held: Proxy = proxies.held[proxies.preferred_hand]
	if held != null:
		logger.pose(tag, "copy_" + held.source.object_id, held.global_transform)
	var ap := proxies.anchor_proxy()
	if ap != null:
		logger.pose(tag, "copy_pot", ap.global_transform)
