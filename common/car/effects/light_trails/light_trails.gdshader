shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Streak of light: a hot line in the middle with a soft glow around it.
// UV.x goes across, and the vertex color fades it towards the end.

uniform float energy = 2.5;

void fragment() {
	float middle = 1.0 - abs(UV.x * 2.0 - 1.0);
	float glow = pow(middle, 1.6);
	float core = pow(middle, 7.0);
	ALBEDO = (COLOR.rgb * glow + vec3(1.0, 0.45, 0.35) * core * 0.6) * energy;
	ALPHA = COLOR.a;
}
