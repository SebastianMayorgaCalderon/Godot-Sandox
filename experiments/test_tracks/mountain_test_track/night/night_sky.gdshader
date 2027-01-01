shader_type sky;
// Night sky with stars, and the glow of a city behind the horizon.

uniform vec3 top_color : source_color = vec3(0.004, 0.01, 0.018);
uniform vec3 horizon_color : source_color = vec3(0.016, 0.034, 0.05);
uniform vec3 glow_color : source_color = vec3(0.62, 0.55, 0.38);
uniform vec3 city_direction = vec3(0.0, 0.0, -1.0);
uniform float glow_strength = 0.05;
uniform float star_density = 0.007;

float random(vec3 cell) {
	return fract(sin(dot(cell, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void sky() {
	float up = max(EYEDIR.y, 0.0);
	vec3 color = mix(horizon_color, top_color, pow(up, 0.45));

	vec3 cell = floor(EYEDIR * 160.0);
	vec3 from_center = fract(EYEDIR * 160.0) - 0.5;
	float star = step(1.0 - star_density, random(cell)) * smoothstep(0.35, 0.0, length(from_center));
	color += vec3(0.8, 0.9, 1.0) * star * random(cell + 1.0) * 2.0 * smoothstep(0.03, 0.25, EYEDIR.y);

	float towards_city = max(dot(normalize(vec3(EYEDIR.x, 0.0, EYEDIR.z) + 0.0001), city_direction), 0.0);
	color += glow_color * glow_strength * pow(towards_city, 6.0) * exp(-abs(EYEDIR.y) * 11.0);
	COLOR = color;
}
