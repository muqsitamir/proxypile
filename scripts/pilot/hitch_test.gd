class_name HitchTest
extends Node
## Unattended on-headset test for the flat-colour view fault. Runs only when
## user://hitch_test.json exists, for example
##   {"stall_ms": 300, "period_s": 2.0, "copies": true, "foveation": 3, "dynamic": true}
## Every period it makes a mini copy of the pot in front of the camera (if "copies") and
## blocks the main thread for stall_ms right then, like the hitch measured when a real copy
## is made; the copy is removed one second later. "foveation" (0-3) and "dynamic" override
## the OpenXR foveation settings at start; leave them out to keep the project's.
## Each cycle is written to the render probe, so the Mac can match it to screenshots.

var camera: Node3D
var pot: Selectable
var probe: RenderProbe

var _cfg := {}
var _t := 0.0
var _n := 0
var _copy: Proxy


static func wanted() -> bool:
	return FileAccess.file_exists("user://hitch_test.json")


func _ready() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string("user://hitch_test.json"))
	_cfg = data if data is Dictionary else {}
	var xr := XRServer.find_interface("OpenXR") as OpenXRInterface
	if xr != null:
		if _cfg.has("foveation"):
			xr.foveation_level = int(_cfg["foveation"])
		if _cfg.has("dynamic"):
			xr.foveation_dynamic = bool(_cfg["dynamic"])
		_log("hitch test start %s, foveation level %d dynamic %s" % [_cfg, xr.foveation_level, xr.foveation_dynamic])
	else:
		_log("hitch test start %s, no OpenXR interface" % [_cfg])


func _process(delta: float) -> void:
	_t += delta
	if _copy != null and _t >= 1.0:
		_copy.queue_free()
		_copy = null
	if _t < float(_cfg.get("period_s", 2.0)):
		return
	_t = 0.0
	_n += 1
	if bool(_cfg.get("copies", true)) and pot != null:
		_copy = Proxy.new()
		get_parent().add_child(_copy)
		_copy.build(pot)
		var fwd := -camera.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
		_copy.place_at(camera.global_position + fwd * 0.6 + Vector3.DOWN * 0.35)
	var stall := int(_cfg.get("stall_ms", 300))
	if stall > 0:
		OS.delay_msec(stall)
	_log("cycle %d copy %s stall %d ms" % [_n, _copy != null, stall])


func _log(text: String) -> void:
	if probe != null:
		probe.write(text)
	else:
		print("[hitch] ", text)
