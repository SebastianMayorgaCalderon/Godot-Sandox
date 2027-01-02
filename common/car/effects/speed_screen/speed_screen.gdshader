shader_type canvas_item;
render_mode unshaded;
// Blurs the edges away from the point the car travels to, and draws lines that come
// out of it. That point and the car itself stay sharp, to see where to go.

const int SAMPLES = 10;

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 vanishing_point = vec2(0.5);   // On the screen, from 0 to 1.
uniform vec2 car_point = vec2(0.5, 0.7);
uniform float aspect = 1.78;
uniform float pixel_lines = 480.0;          // Height of the picture in old console pixels.
uniform float flow = 0.0;                   // Goes up with the distance travelled.

uniform float blur = 0.0;                   // Part of the way to the vanishing point.
uniform float clear_radius = 0.2;           // Around both points, in screen heights.
uniform float clear_edge = 0.5;

uniform float lines = 0.0;                  // From 0 to 1.
uniform vec3 line_color : source_color = vec3(0.25, 0.72, 1.0);
uniform float line_glow = 1.0;
uniform float line_width = 1.0;
uniform float line_count = 210.0;           // Around the whole circle.
uniform float line_inner = 0.3;             // Screen heights from the vanishing point without lines.

float random(vec2 seed) {
	return fract(sin(dot(seed, vec2(12.9898, 78.233))) * 43758.5453);
}

// Lines of one layer. Their length along the depth is the same, so they grow
// towards the edges like real things passing by.
float draw_lines(vec2 from_center, float count, float seed) {
	float turn = atan(from_center.y, from_center.x) / TAU + 0.5;
	float radius = length(from_center);
	float cell = floor(turn * count);
	float chance = random(vec2(cell, seed));
	float depth = 0.55 / max(radius, 0.02) + flow * mix(0.7, 1.3, random(vec2(cell, seed + 3.0)));
	float gap = mix(2.2, 4.5, random(vec2(cell, seed + 5.0)));
	float along = fract(depth / gap + chance);
	float pass_number = floor(depth / gap + chance);
	float exists = step(random(vec2(cell, pass_number + seed)), 0.85 * lines);

	// Sharp at both ends and brighter at the head, which goes first towards the edge.
	float size = mix(0.2, 0.5, random(vec2(cell, seed + 7.0)));
	float t = along / size;
	float shape = t < 1.0 ? smoothstep(0.0, 0.18, t) * (1.0 - t) : 0.0;
	float width = mix(0.0018, 0.0062, chance * chance) * line_width * (0.5 + radius) * sqrt(shape) * 1.6;
	float middle = 0.5 + 0.5 * (random(vec2(cell, seed + 9.0)) - 0.5);
	float away = abs(fract(turn * count) - middle) / count * TAU * radius;
	return exists * shape * smoothstep(width, width * 0.35, away);
}

void fragment() {
	vec2 square = vec2(aspect, 1.0);
	float from_way = length((SCREEN_UV - vanishing_point) * square);
	float from_car = length((SCREEN_UV - car_point) * square * vec2(0.8, 1.0));

	float clear = min(from_way, from_car);
	float amount = blur * smoothstep(clear_radius, clear_radius + clear_edge, clear);
	vec3 color = vec3(0.0);
	vec2 step_back = (vanishing_point - SCREEN_UV) * amount / float(SAMPLES);
	// A different start for each pixel hides the steps between the copies.
	float start = random(floor(SCREEN_UV * square * pixel_lines));
	for (int i = 0; i < SAMPLES; i++) {
		color += textureLod(screen, SCREEN_UV + step_back * (float(i) + start), 0.0).rgb;
	}
	color /= float(SAMPLES);

	if (lines > 0.0) {
		vec2 pixel = (floor(SCREEN_UV * square * pixel_lines) + 0.5) / pixel_lines;
		vec2 from_center = pixel - vanishing_point * square;
		float light = draw_lines(from_center, line_count, 1.0) + draw_lines(from_center, line_count * 0.43, 20.0) * 1.2;
		// The fastest levels add two more layers, little by little.
		float extra = smoothstep(0.5, 1.1, lines);
		light += (draw_lines(from_center, line_count * 0.77, 40.0) + draw_lines(from_center, line_count * 1.31, 60.0)) * extra;
		light *= smoothstep(line_inner, line_inner + 0.35, from_way) * smoothstep(0.2, 0.42, from_car);
		// The brightest ones get a white core.
		light = min(light, 1.0);
		color += (line_color * light + vec3(0.25) * light * light) * (0.75 + 0.35 * lines) * line_glow;
	}
	COLOR = vec4(color, 1.0);
}
