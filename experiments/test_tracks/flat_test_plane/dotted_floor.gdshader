shader_type spatial;
// Floor pattern drawn from world position: dots, long lines and a painted lane.
// Being math instead of a texture, it stays sharp at any plane size.

uniform float dot_spacing = 10.0;     // Meters between dots.
uniform float dot_radius = 0.6;
uniform float line_spacing = 100.0;   // Meters between long lines.
uniform float line_width = 0.6;
uniform float lane_width = 60.0;      // Lane centered on X = 0, running along Z.

uniform vec3 floor_color : source_color = vec3(0.10, 0.11, 0.14);
uniform vec3 lane_color : source_color = vec3(0.17, 0.18, 0.22);
uniform vec3 dot_color : source_color = vec3(0.85, 0.87, 0.92);
uniform vec3 line_color : source_color = vec3(0.10, 0.75, 0.95);
uniform vec3 lane_edge_color : source_color = vec3(1.0, 0.75, 0.15);

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

// Distance from each coordinate to its closest multiple of `spacing`.
vec2 distance_to_grid(vec2 position, float spacing) {
	return abs(fract(position / spacing + 0.5) - 0.5) * spacing;
}

// 1 inside a shape and 0 outside, with an edge one pixel wide.
float inside(float distance_from_center, float half_size, float pixel_size) {
	return 1.0 - smoothstep(half_size - pixel_size, half_size + pixel_size, distance_from_center);
}

// Fades a pattern out before its details get smaller than a pixel and flicker.
float fade_far_away(float spacing, float pixel_size) {
	return 1.0 - smoothstep(spacing * 0.15, spacing * 0.5, pixel_size);
}

void fragment() {
	vec2 pixel_size = max(fwidth(world_xz), vec2(0.0001));
	float largest_pixel = max(pixel_size.x, pixel_size.y);

	float dots = inside(length(distance_to_grid(world_xz, dot_spacing)), dot_radius, largest_pixel)
			* fade_far_away(dot_spacing, largest_pixel);

	vec2 to_line = distance_to_grid(world_xz, line_spacing);
	float lines = max(
			inside(to_line.x, line_width * 0.5, pixel_size.x) * fade_far_away(line_spacing, pixel_size.x),
			inside(to_line.y, line_width * 0.5, pixel_size.y) * fade_far_away(line_spacing, pixel_size.y));

	float from_lane_center = abs(world_xz.x);
	float lane = inside(from_lane_center, lane_width * 0.5, pixel_size.x);
	float lane_edges = inside(abs(from_lane_center - lane_width * 0.5), line_width * 0.5, pixel_size.x);

	vec3 color = mix(floor_color, lane_color, lane);
	color = mix(color, dot_color, dots);
	color = mix(color, line_color, lines);
	color = mix(color, lane_edge_color, lane_edges);

	ALBEDO = color;
	ROUGHNESS = 0.9;
}
