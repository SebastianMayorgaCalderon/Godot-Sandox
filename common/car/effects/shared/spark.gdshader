shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// A streak with a white hot core and colored edges, drawn without any image.
// Its top points where the spark flies. The color comes from the particle.

uniform float glow = 1.8;

void fragment() {
	float from_middle = abs(UV.x - 0.5) * 2.0;
	float tail = 1.0 - UV.y;                       // 1 at the head, 0 at the end of the tail.
	float head_cut = smoothstep(0.0, 0.08, UV.y);
	float body = smoothstep(tail, 0.0, from_middle) * tail * head_cut;
	float core = smoothstep(tail * 0.4, 0.0, from_middle) * tail * head_cut;

	ALBEDO = mix(COLOR.rgb, vec3(1.0), core * 0.55) * glow;
	ALPHA = body * COLOR.a;
}
