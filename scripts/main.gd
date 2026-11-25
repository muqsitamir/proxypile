extends Node3D
## Entry point. Starts the OpenXR session and picks the best refresh rate.

## Preferred headset refresh rate. Quest 3S supports 72, 90 and 120 Hz.
@export var target_refresh_rate: float = 90.0

var xr_interface: OpenXRInterface


func _ready() -> void:
	xr_interface = XRServer.find_interface("OpenXR") as OpenXRInterface
	if xr_interface and xr_interface.is_initialized():
		print("ProxyPile: OpenXR initialised")
		# The headset drives frame timing, so desktop vsync must be off.
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
		xr_interface.session_begun.connect(_on_session_begun)
		xr_interface.session_visible.connect(_on_session_visible)
		xr_interface.session_focussed.connect(_on_session_focussed)
		xr_interface.session_stopping.connect(_on_session_stopping)
	else:
		push_warning("ProxyPile: OpenXR not initialised. Is a headset or simulator connected?")


func _on_session_begun() -> void:
	var rates: Array = xr_interface.get_available_display_refresh_rates()
	var rate := xr_interface.get_display_refresh_rate()
	if rates.has(target_refresh_rate):
		rate = target_refresh_rate
	elif not rates.is_empty():
		rate = rates.max()
	if rate > 0.0:
		xr_interface.display_refresh_rate = rate
		Engine.physics_ticks_per_second = int(rate)
	print("ProxyPile: session begun at %s Hz (available: %s)" % [rate, rates])


func _on_session_visible() -> void:
	# The user opened the system menu or took the headset off.
	get_tree().paused = true


func _on_session_focussed() -> void:
	get_tree().paused = false


func _on_session_stopping() -> void:
	print("ProxyPile: session stopping")
