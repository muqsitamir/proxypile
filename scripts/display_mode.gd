class_name DisplayMode
extends Node
## Switches between full VR and passthrough (Meta passthrough through the
## OpenXR alpha-blend environment mode). Falls back to VR if unsupported.

signal changed(passthrough: bool)

var passthrough := false
var room: Room
var environment: Environment
var _vr_bg_mode: Environment.BGMode
var _vr_bg_color: Color


func setup(p_room: Room, p_env: Environment) -> void:
	room = p_room
	environment = p_env
	_vr_bg_mode = environment.background_mode
	_vr_bg_color = environment.background_color


func is_supported() -> bool:
	var xr := XRServer.primary_interface
	if xr == null or not xr.is_initialized():
		return false
	return xr.get_supported_environment_blend_modes().has(XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND)


## Returns the mode that is actually active afterwards.
func set_passthrough(enable: bool) -> bool:
	if enable and not is_supported():
		push_warning("ProxyPile: passthrough not supported, staying in VR")
		enable = false
	var xr := XRServer.primary_interface
	var vp := get_viewport()
	if enable:
		xr.environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND
		vp.transparent_bg = true
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = Color(0, 0, 0, 0)
	else:
		if xr != null and xr.is_initialized():
			xr.environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_OPAQUE
		vp.transparent_bg = false
		environment.background_mode = _vr_bg_mode
		environment.background_color = _vr_bg_color
	room.set_shell_visible(not enable)
	passthrough = enable
	print("ProxyPile: display mode %s" % ("passthrough" if enable else "VR"))
	changed.emit(passthrough)
	return passthrough


func toggle() -> bool:
	return set_passthrough(not passthrough)
