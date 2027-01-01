shader_type spatial;
// Dark building with some of its windows on. The color of each instance is its light.

uniform vec3 wall_color : source_color = vec3(0.02, 0.022, 0.035);
uniform float window_size = 7.0;   // Meters. Bigger than real ones, to be seen from far away.
uniform float brightness = 1.7;

varying vec3 place;
varying vec3 side;
varying flat float building;

float random(vec3 cell) {
	return fract(sin(dot(cell, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MODEL_MATRIX[3].xyz;
	side = abs(NORMAL);
	building = fract(float(INSTANCE_ID) * 0.6180339);
}

void fragment() {
	float across = side.x > 0.5 ? place.z : place.x;
	vec2 at = vec2(across, place.y) / window_size;
	vec2 in_window = abs(fract(at) - 0.5);
	float is_on = step(0.45 + building * 0.3, random(vec3(floor(at), building * 100.0 + side.x * 7.0)));
	// Far away the windows are smaller than a pixel, so they melt into their average.
	float detail = 1.0 - smoothstep(0.3, 0.9, max(fwidth(at.x), fwidth(at.y)));
	float window = step(in_window.x, 0.32) * step(in_window.y, 0.3) * is_on;
	float light = mix(0.16, window, detail) * (1.0 - step(0.5, side.y));
	ALBEDO = wall_color;
	EMISSION = COLOR.rgb * light * brightness;
	ROUGHNESS = 0.9;
}
