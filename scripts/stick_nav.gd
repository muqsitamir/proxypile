class_name StickNav
extends RefCounted
## Turns a thumbstick axis into discrete steps (-1 / +1) with key-repeat.

const THRESHOLD := 0.7
const REPEAT_DELAY := 0.45
const REPEAT_RATE := 0.12

var _held := 0
var _timer := 0.0


## Returns -1, 0 or +1 for this frame.
func update(value: float, delta: float) -> int:
	var dir := 0
	if value > THRESHOLD:
		dir = 1
	elif value < -THRESHOLD:
		dir = -1
	if dir == 0:
		_held = 0
		return 0
	if dir != _held:
		_held = dir
		_timer = REPEAT_DELAY
		return dir
	_timer -= delta
	if _timer <= 0.0:
		_timer = REPEAT_RATE
		return dir
	return 0
