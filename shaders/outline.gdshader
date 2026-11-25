// Halo: an unshaded back-face box shell around the object's bounds, pushed outward per axis.
// The push grows with distance from the eye, so the halo keeps roughly the same width on
// screen near and far. Drawn on a BoxMesh centred at the shell's origin.
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_draw_opaque;

uniform vec4 color : source_color = vec4(1.0, 0.85, 0.0, 1.0);
// Halo width as an angle, in milliradians (about 20 px per degree on Quest 3S, so 3 mrad ~ 3.4 px).
uniform float width_mrad = 3.0;
// Fixed extra width in metres, so very close objects still show a halo.
uniform float width_min = 0.0015;

void vertex() {
	vec3 view_pos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float scale = length(MODEL_MATRIX[0].xyz);
	float grow = (width_mrad * 0.001 * length(view_pos) + width_min) / max(scale, 0.0001);
	VERTEX += sign(VERTEX) * grow;
}

void fragment() {
	ALBEDO = color.rgb;
	ALPHA = color.a;
}
