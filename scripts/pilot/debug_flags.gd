@tool
class_name DebugFlags
extends RefCounted
## Effects that can be switched off for on-headset debugging without a rebuild:
## push user://debug_flags.json, e.g. {"off": ["steam", "lights"]}, and restart the app.
## Names: steam, particles, bubbles, specular, flames.

static var _off: Array = []
static var _loaded := false


static func off(name: String) -> bool:
	if not _loaded:
		_loaded = true
		if FileAccess.file_exists("user://debug_flags.json"):
			var data = JSON.parse_string(FileAccess.get_file_as_string("user://debug_flags.json"))
			if data is Dictionary:
				_off = data.get("off", [])
		print("DebugFlags: effects off = %s" % [_off])
	return _off.has(name)
