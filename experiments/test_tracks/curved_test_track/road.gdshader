shader_type spatial;
// Road markings drawn from UV, in meters: X from the center, Y along the road.

uniform float road_width = 40.0;
uniform vec3 road_color : source_color = vec3(0.15, 0.16, 0.19);
uniform vec3 mark_color : source_color = vec3(0.85, 0.87, 0.92);
uniform float start_line_length = 5.0; // Checkered, where the road begins.
uniform vec3 edge_color : source_color = vec3(1.0, 0.75, 0.15);

float inside(float distance_from_center, float half_size, float pixel_size) {
	return 1.0 - smoothstep(half_size - pixel_size, half_size + pixel_size, distance_from_center);
}

void fragment() {
	vec2 pixel_size = max(fwidth(UV), vec2(0.0001));
	float from_center = abs(UV.x);

	// 6 m dashes every 15 m, so the speed can be seen.
	float dash = step(fract(UV.y / 15.0), 0.4);
	float center_line = inside(from_center, 0.25, pixel_size.x) * dash;
	float quarter_lines = inside(abs(from_center - road_width * 0.25), 0.12, pixel_size.x) * dash;
	float edge_lines = inside(abs(from_center - road_width * 0.5 + 1.0), 0.2, pixel_size.x);

	vec3 color = mix(road_color, mark_color, max(center_line, quarter_lines));
	color = mix(color, edge_color, edge_lines);
	float checker = mod(floor(UV.x / 1.25) + floor(UV.y / 1.25), 2.0);
	ALBEDO = UV.y < start_line_length ? mix(vec3(0.02), mark_color, checker) : color;
	ROUGHNESS = 0.9;
}
