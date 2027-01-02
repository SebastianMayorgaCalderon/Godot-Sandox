shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A thin streak of burning metal, like the ones of an angle grinder. Young sparks are
// almost white and they turn orange and red as they cool down. Where many cross, they
// add up to a white stream. The age comes from the alpha of the particle.

uniform vec3 hot : source_color = vec3(1.0, 0.7, 0.28);
uniform vec3 warm : source_color = vec3(1.0, 0.36, 0.04);
uniform vec3 cold : source_color = vec3(0.75, 0.1, 0.01);
uniform float glow = 1.15;

void fragment() {
	float heat = COLOR.a;
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	// Bright at the head, and thinner and dimmer along the tail.
	float along = smoothstep(0.0, 0.06, UV.y) * pow(1.0 - UV.y, 0.7);
	vec3 metal = mix(mix(cold, warm, smoothstep(0.0, 0.5, heat)), hot, smoothstep(0.55, 1.0, heat));
	ALBEDO = metal * COLOR.rgb * glow;
	ALPHA = smoothstep(0.0, 0.6, across) * along * smoothstep(0.0, 0.35, heat);
}
