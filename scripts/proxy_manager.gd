class_name ProxyManager
extends Node3D
## Far selection and proxy manipulation.
## The non-preferred hand's ray selects the baseplate; the preferred hand's ray selects bricks.

signal selected(obj: Selectable, hand: String)

var workshop: Workshop
var hands := {} # "left"/"right" -> HandInput
var rays := {}  # "left"/"right" -> RayPointer
var preferred_hand := "right"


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
		(hands[h] as HandInput).grab_started.connect(func(): _on_grab_started(hand))
	set_preferred_hand(preferred_hand)


func set_preferred_hand(h: String) -> void:
	preferred_hand = h
	rays[preferred_hand].candidates = _brick_candidates
	rays[other_hand()].candidates = _anchor_candidates


func other_hand() -> String:
	return "left" if preferred_hand == "right" else "right"


func _brick_candidates() -> Array:
	return workshop.bricks.filter(func(b: Brick): return b.visible)


func _anchor_candidates() -> Array:
	return [workshop.house]


func _on_grab_started(hand: String) -> void:
	var ray: RayPointer = rays[hand]
	var target := ray.hovered as Selectable
	if target == null:
		return
	print("ProxyPile: select %s with %s hand" % [target.object_id, hand])
	(hands[hand] as HandInput).haptic(0.4, 0.04)
	selected.emit(target, hand)
