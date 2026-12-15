class_name RenderProbe
extends Node
## Diagnostics for the "view turns one flat colour" fault on the Quest.
## Writes user://pilot_logs/probe_<time>.txt, flushed line by line, with:
## - every engine error and warning (through an OS logger), with the lab's state,
## - objects whose transform is not finite or has (almost) zero scale,
## - small objects whose bounds contain the camera (something covering the eyes),
## - very large objects,
## each when it appears and when it clears, plus a heartbeat every 5 s.

const SCAN_S := 0.2
const HEARTBEAT_S := 5.0
## Bounds bigger than this (diagonal, m) are the room shell or similar and may contain the camera.
const ENCLOSE_MAX_M := 3.0
## Anything bigger than this (diagonal, m) is suspicious; the kitchen is about 9 m across.
const HUGE_M := 25.0

var camera: Node3D
## Returns a short string such as "STEP dish 2 step 2 basil".
var context := func() -> String: return ""

var _file: FileAccess
var _mutex := Mutex.new()
var _t0 := 0
var _scan_t := 0.0
var _beat_t := 0.0
var _flags := {} # key -> true, for flags seen in the last scan
var _logger: ProbeLogger


class ProbeLogger extends Logger:
	var probe: RenderProbe

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		var kind: String = ["ERROR", "WARNING", "SCRIPT ERROR", "SHADER ERROR"][clampi(error_type, 0, 3)]
		probe.write("%s %s (%s:%d %s) %s" % [kind, rationale if rationale != "" else code, file.get_file(), line, function,
			code if rationale != "" else ""])

	func _log_message(message: String, error: bool) -> void:
		if error:
			probe.write("STDERR " + message.strip_edges())


func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	DirAccess.make_dir_recursive_absolute("user://pilot_logs")
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	_file = FileAccess.open("user://pilot_logs/probe_%s.txt" % stamp, FileAccess.WRITE)
	write("probe start, app %s, device %s" % [ProjectSettings.get_setting("application/config/version", "?"),
		OS.get_model_name()])
	_logger = ProbeLogger.new()
	_logger.probe = self
	OS.add_logger(_logger)


func _exit_tree() -> void:
	if _logger != null:
		OS.remove_logger(_logger)
		_logger = null


## Thread-safe: the logger may call this from any thread.
func write(line: String) -> void:
	var ms := Time.get_ticks_msec() - _t0
	var text := "%9.3f  %s" % [ms / 1000.0, line]
	_mutex.lock()
	if _file != null:
		_file.store_line(text)
		_file.flush()
	_mutex.unlock()
	print("[probe] ", text)


func _process(delta: float) -> void:
	_scan_t += delta
	_beat_t += delta
	if _beat_t >= HEARTBEAT_S:
		_beat_t = 0.0
		var c := _cam_origin()
		write("beat fps %d cam (%.2f, %.2f, %.2f) %s" % [Engine.get_frames_per_second(), c.x, c.y, c.z, context.call()])
	if _scan_t < SCAN_S:
		return
	_scan_t = 0.0
	_scan()


func _cam_origin() -> Vector3:
	if camera != null and is_instance_valid(camera):
		return camera.global_position
	var vp_cam := get_viewport().get_camera_3d()
	return vp_cam.global_position if vp_cam != null else Vector3.ZERO


func _scan() -> void:
	var cam := _cam_origin()
	var seen := {}
	if not _finite_v(cam):
		_flag(seen, "camera", "CAMERA NOT FINITE %s" % cam)
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var xf := g.global_transform
		var path := str(g.get_path()).trim_prefix("/root/")
		if not (_finite_v(xf.origin) and _finite_v(xf.basis.x) and _finite_v(xf.basis.y) and _finite_v(xf.basis.z)):
			_flag(seen, "nan:" + path, "NOT FINITE %s %s" % [path, xf])
			continue
		if absf(xf.basis.determinant()) < 1e-12:
			_flag(seen, "zero:" + path, "ZERO SCALE %s scale %s" % [path, xf.basis.get_scale()])
			continue
		var box := xf * g.get_aabb()
		var diag := box.size.length()
		if not is_finite(diag):
			_flag(seen, "nanbox:" + path, "BOUNDS NOT FINITE %s %s" % [path, box])
		elif diag > HUGE_M:
			_flag(seen, "huge:" + path, "HUGE %s diag %.1f m at %s" % [path, diag, box.get_center()])
		elif diag < ENCLOSE_MAX_M and box.has_point(cam):
			_flag(seen, "cam:" + path, "CONTAINS CAMERA %s diag %.2f m" % [path, diag])
	for key in _flags:
		if not seen.has(key):
			write("cleared " + str(key))
	_flags = seen


func _flag(seen: Dictionary, key: String, text: String) -> void:
	seen[key] = true
	if not _flags.has(key):
		write(text + "  | " + str(context.call()))


static func _finite_v(v: Vector3) -> bool:
	return is_finite(v.x) and is_finite(v.y) and is_finite(v.z)
