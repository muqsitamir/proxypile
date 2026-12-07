extends Node3D
## Desktop screenshot helper (not part of the study).
## Usage: Godot --path . --xr-mode off res://tools/shot.tscn -- out=/tmp/a.png eye=0,1.2,0 look=0,0.8,-3 fov=40 [setup=name] [scene=res://scenes/potion_lab.tscn]

var _args := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			_args[kv[0]] = kv[1]
	var main: Node3D = load(_args.get("scene", "res://scenes/main.tscn")).instantiate()
	add_child(main)
	var cam := Camera3D.new()
	cam.fov = float(_args.get("fov", "60"))
	cam.near = 0.01
	add_child(cam)
	var eye := _vec(_args.get("eye", "0,1.2,0"))
	var look := _vec(_args.get("look", "0,0.8,-3"))
	cam.look_at_from_position(eye, look)
	cam.current = true
	if main.has_method("debug_setup"):
		main.call("debug_setup", _args.get("setup", ""))
	for i in int(_args.get("frames", "20")):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(_args.get("out", "user://shot.png"))
	get_tree().quit()


func _vec(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
