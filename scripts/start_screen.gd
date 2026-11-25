class_name StartScreen
extends Panel3D
## Experimenter start screen: participant number with thumbstick left/right,
## handedness with B, confirm with A.

signal started(participant: int, handedness: String)

var participant := 1
var handedness := "right"
var active := true
var _nav := StickNav.new()
var _b_down := false


func _init() -> void:
	super(Vector2(0.9, 0.52), 44)


func _ready() -> void:
	global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 1.1, -1.5))
	_refresh()


func handle(left: HandInput, right: HandInput, delta: float) -> void:
	if not active:
		return
	var x := right.thumbstick().x
	if absf(left.thumbstick().x) > absf(x):
		x = left.thumbstick().x
	var d := _nav.update(x, delta)
	if d != 0:
		participant = clampi(participant + d, 1, 99)
		_refresh()
	var b := right.button("by_button")
	if b and not _b_down:
		handedness = "left" if handedness == "right" else "right"
		_refresh()
	_b_down = b


func confirm() -> void:
	if not active:
		return
	active = false
	visible = false
	started.emit(participant, handedness)


func _refresh() -> void:
	set_text("ProxyPile  v%s\n\nParticipant  %s   (group %s)\nPreferred hand  %s\n\nThumbstick left/right: participant\nB: preferred hand      A: start" % [
		PPConfig.BUILD_VERSION, PPConfig.participant_label(participant), PPConfig.group_for(participant), handedness])
