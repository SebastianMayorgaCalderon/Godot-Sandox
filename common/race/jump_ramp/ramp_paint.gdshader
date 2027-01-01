shader_type spatial;
render_mode cull_disabled;
// Paint that can be seen in the dark too.

uniform float glow = 0.3;

void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * glow;
	ROUGHNESS = 0.8;
}
