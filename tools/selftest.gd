extends SceneTree
## Headless self-test for study logic that needs no headset.
## Run: Godot --headless --path . --xr-mode off --script res://tools/selftest.gd

var failures := 0
var main: Node3D


func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	await _run()
	print("SELFTEST %s (%d failures)" % ["PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


func check(cond: bool, what: String) -> void:
	if not cond:
		failures += 1
		print("  FAIL: " + what)


func _run() -> void:
	var w: Workshop = main.workshop
	var pm: ProxyManager = main.proxies
	var eye := Vector3(0, 1.2, 0)
	# --- Ray selection ---
	var ray: RayPointer = pm.rays["right"]
	for b in w.bricks:
		var dir := (b.world_bounds_center() - eye).normalized()
		check(ray.pick(eye, dir) == b, "ray straight at %s picks it" % b.object_id)
		# Subtended angle must stay under 8 degrees.
		var ang := rad_to_deg(2.0 * atan(b.world_bounds_radius() / (b.world_bounds_center() - eye).length()))
		check(ang < 8.0, "%s subtends %.1f deg" % [b.object_id, ang])
	var b0: Brick = w.bricks[0]
	var d0 := (b0.world_bounds_center() - eye).normalized()
	var off := d0.rotated(Vector3.UP, deg_to_rad(6.0))
	check(ray.pick(eye, off) != b0, "6 deg off B01 does not pick B01")
	var left: RayPointer = pm.rays["left"]
	var dh := (w.house.world_bounds_center() - eye).normalized()
	check(left.pick(eye, dh) == w.house, "left ray picks the baseplate")
	check(left.pick(eye, dh.rotated(Vector3.UP, deg_to_rad(15))) == null, "left ray 15 deg off picks nothing")
	var plate_ang := rad_to_deg(2.0 * atan(0.384 * 0.5 / (w.house.global_position - eye).length()))
	check(plate_ang < 8.0, "baseplate subtends %.1f deg" % plate_ang)
	print("  ray selection checked")
	if has_method("_run_more"):
		await call("_run_more")
