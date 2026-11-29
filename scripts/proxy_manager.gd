class_name ProxyManager
extends Node3D
## Far selection and proxy manipulation.
## The non-preferred hand's ray selects the baseplate; the preferred hand's ray selects bricks.
## Pressing the trigger (or pinching) on a hovered far object creates its proxy in that hand.
## While a brick proxy is held and a baseplate proxy exists, the real brick follows:
##   brick = baseplate * (baseplate_proxy^-1 * brick_proxy)

## The path identifies shelf ray, parked ray, direct touch, or handheld plate touch/ray.
signal proxy_event(event: String, object_id: String, hand: String, path: String)
## Trigger pressed while pointing at an object that belongs to the other hand.
signal wrong_hand(hand: String, object_id: String)

var workshop: Workshop
var hands := {} # "left"/"right" -> HandInput
var rays := {}  # "left"/"right" -> RayPointer
var preferred_hand := "right"
## "T" (temporary) or "P" (permanent).
var mode := "T"
var proxies: Array[Proxy] = []
var held := {"left": null, "right": null}
## When false, grabbing does nothing (between trials, paused).
var active := true
## Callable(proxy: Proxy) -> Color deciding each proxy's halo. The step runner
## replaces it to show target (red) and in-zone (blue) colours.
var halo_rule: Callable = default_halo


func setup(p_workshop: Workshop, left: HandInput, right: HandInput) -> void:
	workshop = p_workshop
	hands = {"left": left, "right": right}
	for h in hands:
		var ray := RayPointer.new()
		ray.name = "Ray_" + h
		ray.input = hands[h]
		add_child(ray)
		rays[h] = ray
		var hand: String = h
		ray.hover_changed.connect(func(t: Node3D): _on_hover(t, hand))
		(hands[h] as HandInput).grab_started.connect(func(): _on_grab_started(hand))
		(hands[h] as HandInput).grab_ended.connect(func(): _on_grab_ended(hand))
	set_preferred_hand(preferred_hand)


func set_preferred_hand(h: String) -> void:
	preferred_hand = h
	rays[preferred_hand].candidates = _brick_candidates
	rays[other_hand()].candidates = _anchor_candidates


## T: proxies vanish on release. P: proxies stay parked in mid-air until the trial ends.
func set_mode(m: String) -> void:
	clear_all()
	mode = m


## Parked = cyan; baseplate = yellow; anything else neutral.
func default_halo(p: Proxy) -> Color:
	if p.state == Proxy.State.PARKED:
		return PPConfig.HALO_PARKED
	if p.source is House:
		return PPConfig.HALO_ANCHOR
	return PPConfig.HALO_PROXY


func other_hand() -> String:
	return "left" if preferred_hand == "right" else "right"


## Which hand may hold a proxy of this object.
func hand_for(obj: Selectable) -> String:
	return other_hand() if obj is House else preferred_hand


func house_proxy() -> Proxy:
	return proxy_for(workshop.house)


func proxy_for(obj: Selectable) -> Proxy:
	for p in proxies:
		if p.source == obj and p.state != Proxy.State.FADING:
			return p
	return null


func held_proxy(hand: String) -> Proxy:
	return held[hand]


## Number of proxies parked in mid-air (permanent mode).
func standing_count() -> int:
	return proxies.filter(func(p: Proxy): return p.state == Proxy.State.PARKED).size()


func _brick_candidates() -> Array:
	var out: Array[Node3D] = []
	for brick in workshop.bricks:
		if brick.visible:
			out.append(brick)
	for p: Proxy in _parked_proxies(false):
		out.append(p)
		if is_instance_valid(p.placement):
			out.append(p.placement)
	return out


func _anchor_candidates() -> Array:
	var out: Array = [workshop.house]
	out.append_array(_parked_proxies(true))
	return out


func _parked_proxies(house: bool) -> Array:
	return proxies.filter(func(p: Proxy): return p.state == Proxy.State.PARKED and (p.source is House) == house)


func _on_hover(t: Node3D, hand: String) -> void:
	if t == null or not active:
		return
	var obj := RayPointer.source_of(t)
	proxy_event.emit("hover", obj.object_id, hand, "ray")


func _on_grab_started(hand: String) -> void:
	if not active or held[hand] != null:
		return
	var input: HandInput = hands[hand]
	var ray: RayPointer = rays[hand]
	var target := ray.hovered
	if input.is_tracking():
		var aim := input.aim_transform()
		target = ray.pick(aim.origin, -aim.basis.z.normalized())
		ray._set_hover(target)
	var point := input.grab_transform().origin
	var near := _parked_near(hand, point, target)
	if near is Proxy:
		_grab(near, hand, "touch")
		return
	var path := "ray"
	if near is Proxy.Placement:
		target = near
		path = "plate_touch"
	elif target is Proxy.Placement:
		path = "plate_ray"
	elif target is Proxy:
		path = "parked_ray"
	if target == null:
		_check_wrong_hand(hand, input)
		return
	var obj := RayPointer.source_of(target)
	proxy_event.emit("select", obj.object_id, hand, path)
	input.haptic(0.3, 0.03)
	var existing := proxy_for(obj)
	if existing != null:
		if existing.state == Proxy.State.PARKED:
			existing.start_fly(existing.global_transform)
			_attach(existing, hand)
			proxy_event.emit("fly_to_hand", obj.object_id, hand, path)
			proxy_event.emit("grab", obj.object_id, hand, path)
		return
	var p := Proxy.new()
	add_child(p)
	p.build(obj)
	p.place_at(_hold_point(input, obj))
	proxies.append(p)
	_attach(p, hand)
	proxy_event.emit("create", obj.object_id, hand, "ray")
	proxy_event.emit("grab", obj.object_id, hand, "ray")


## The other hand's ray rules applied to this hand's aim: if it hits, the participant
## used the wrong hand. Reported instead of silently ignored.
func _check_wrong_hand(hand: String, input: HandInput) -> void:
	if not input.is_tracking():
		return
	var aim := input.aim_transform()
	var other: RayPointer = rays["left" if hand == "right" else "right"]
	var hit := other.pick(aim.origin, -aim.basis.z.normalized())
	if hit == null:
		return
	var obj: Selectable = RayPointer.source_of(hit)
	proxy_event.emit("wrong_hand", obj.object_id, hand, "ray")
	wrong_hand.emit(hand, obj.object_id)


func _grab(p: Proxy, hand: String, path: String) -> void:
	p.state = Proxy.State.HELD
	_attach(p, hand)
	proxy_event.emit("grab", p.source.object_id, hand, path)


func _attach(p: Proxy, hand: String) -> void:
	var input: HandInput = hands[hand]
	if p.state != Proxy.State.FLYING:
		p.state = Proxy.State.HELD
		p.grab_offset = input.grab_transform().affine_inverse() * p.global_transform
	else:
		# A ray regrab arrives at the hold position while keeping the parked orientation.
		var saved := p.global_transform
		var position := _hold_point(input, p.source) - saved.basis * p.hold_anchor()
		p.grab_offset = input.grab_transform().affine_inverse() * Transform3D(saved.basis, position)
	p.placement = null
	p.hand = hand
	held[hand] = p
	(rays[hand] as RayPointer).enabled = false
	p.set_opacity(1.0)


func _on_grab_ended(hand: String) -> void:
	var p: Proxy = held[hand]
	if p == null:
		return
	# Release can arrive before this frame's proxy update. Capture the tracked pose now.
	var input: HandInput = hands[hand]
	if input.is_tracking() and p.state == Proxy.State.HELD:
		p.global_transform = input.grab_transform() * p.grab_offset
		if active:
			_drive_bricks()
	held[hand] = null
	(rays[hand] as RayPointer).enabled = true
	p.hand = ""
	if mode == "P":
		p.state = Proxy.State.PARKED
		p.set_opacity(1.0)
	else:
		_fade_out(p)
	proxy_event.emit("release", p.source.object_id, hand, "")
	# Release ends the world preview. The proxy itself keeps its parked pose in P mode.
	if p.source is Brick:
		(p.source as Brick).reset_home()


func _fade_out(p: Proxy) -> void:
	p.state = Proxy.State.FADING
	# Bound to the proxy, so the tween dies with it if the trial ends mid-fade.
	var tw := p.create_tween()
	tw.tween_method(p.set_opacity, 1.0, 0.0, PPConfig.PROXY_FADE_S)
	tw.tween_callback(_destroy.bind(p))


func _destroy(p: Proxy) -> void:
	if not is_instance_valid(p):
		return
	proxies.erase(p)
	for h in held:
		if held[h] == p:
			held[h] = null
			(rays[h] as RayPointer).enabled = true
	proxy_event.emit("destroy", p.source.object_id, p.hand, "")
	p.queue_free()


## Remove every proxy immediately (trial end).
func clear_all() -> void:
	for p in proxies.duplicate():
		_destroy(p)
	for ray: RayPointer in rays.values():
		ray._set_hover(null)


func commit_placement(brick: Brick, pose: Transform3D) -> void:
	var placed := workshop.house.place_brick(brick, pose)
	var anchor := house_proxy()
	if anchor != null:
		var parked := proxy_for(brick)
		if mode == "P" and parked != null and parked.state == Proxy.State.PARKED:
			parked.placement = anchor.mirror_part(placed, brick) as Proxy.Placement
		else:
			anchor.mirror_part(placed)


## Where a proxy of `obj` is held relative to the grip (see PPConfig.*_HOLD_OFFSET).
## Brick: just ahead of the grip. Baseplate: like a tray, forward and toward the other hand,
## so the brick hand can work above it without the hands colliding.
func _hold_point(input: HandInput, obj: Selectable) -> Vector3:
	var g := input.grab_transform()
	var fwd := -g.basis.z.normalized()
	if not (obj is House):
		return g.origin + fwd * PPConfig.BRICK_HOLD_OFFSET
	var o: Vector3 = PPConfig.BASEPLATE_HOLD_OFFSET
	var flat := Vector3(fwd.x, 0.0, fwd.z)
	if flat.length() < 0.1:
		flat = Vector3(-g.basis.y.x, 0.0, -g.basis.y.z) # controller pointing straight up/down
	flat = flat.normalized()
	# Toward the other hand: the left hand's other hand is on its right, and vice versa.
	var side := flat.cross(Vector3.UP).normalized() # right of forward
	if input.hand == "right":
		side = -side
	return g.origin + flat * o.z + side * o.x + Vector3.UP * o.y


func _parked_near(hand: String, point: Vector3, aimed: Node3D) -> Node3D:
	var best: Node3D = null
	var best_d := PPConfig.TOUCH_GRAB_RADIUS
	for p: Proxy in _parked_proxies(hand == other_hand()):
		var targets: Array[Node3D] = [p]
		if is_instance_valid(p.placement):
			targets.append(p.placement)
		for candidate in targets:
			var box := p.source.local_bounds
			var local := candidate.to_local(point).clamp(box.position, box.end)
			var d := candidate.to_global(local).distance_to(point)
			if d <= PPConfig.TOUCH_GRAB_RADIUS and candidate == aimed:
				return candidate
			if d < best_d:
				best = candidate
				best_d = d
	return best


func _process(delta: float) -> void:
	for h in held:
		var p: Proxy = held[h]
		if p == null:
			continue
		var target := (hands[h] as HandInput).grab_transform() * p.grab_offset
		if p.state == Proxy.State.FLYING:
			if p.step_fly(delta, target):
				p.state = Proxy.State.HELD
		else:
			p.global_transform = target
	_drive_bricks()
	for p in proxies:
		if p.state != Proxy.State.FADING:
			p.set_halo(halo_rule.call(p))
		p.update_arc()
		p.sync_ghost(workshop.ghost)


## Real brick = baseplate * (baseplate_proxy^-1 * brick_proxy), for the held brick proxy.
func _drive_bricks() -> void:
	var hp := house_proxy()
	var bp: Proxy = held[preferred_hand]
	if hp == null or bp == null or bp.source is House or bp.state == Proxy.State.FLYING:
		return
	var rel := hp.global_transform.affine_inverse() * bp.global_transform
	var xf := workshop.house.global_transform * rel
	xf.basis = xf.basis.orthonormalized()
	bp.source.global_transform = xf
