// Ghost: grey see-through copy of the target brick at its goal pose.
// Brighter at grazing angles so the outline of the shape reads well, with a slow pulse.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never;

uniform vec4 color : source_color = vec4(0.82, 0.84, 0.88, 0.28);
uniform float rim = 0.45;
uniform float pulse = 0.08;
uniform float fade = 1.0;

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = pow(1.0 - facing, 2.0);
	float a = color.a + rim * edge + pulse * (0.5 + 0.5 * sin(TIME * 3.0));
	ALBEDO = color.rgb + vec3(0.15) * edge;
	ALPHA = clamp(a, 0.0, 0.85) * fade;
}
