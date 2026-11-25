// Ghost: bright see-through copy of the target brick at its goal pose.
// Brighter at grazing angles so the shape reads well, with a clear pulse.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never;

uniform vec4 color : source_color = vec4(0.95, 0.96, 1.0, 0.42);
uniform float rim = 0.4;
uniform float pulse = 0.18;
uniform float fade = 1.0;

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = pow(1.0 - facing, 2.0);
	float p = 0.5 + 0.5 * sin(TIME * 4.0);
	ALBEDO = color.rgb + vec3(0.2) * edge;
	ALPHA = clamp(color.a + rim * edge + pulse * p, 0.0, 0.9) * fade;
}
