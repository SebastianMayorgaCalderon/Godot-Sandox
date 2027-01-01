shader_type canvas_item;
// Few colors, mixed with a pattern of dots, like the consoles of the late 90s.

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float pixel_size = 3.0;
uniform float shades = 40.0;       // Of each color. Real ones had 32.
uniform float dots : hint_range(0.0, 1.0) = 0.8;

const float PATTERN[16] = {
	0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0
};

void fragment() {
	ivec2 cell = ivec2(FRAGCOORD.xy / pixel_size) % 4;
	float dot_tone = (PATTERN[cell.y * 4 + cell.x] + 0.5) / 16.0 - 0.5;
	vec3 color = texture(screen, SCREEN_UV).rgb;
	COLOR = vec4(floor(color * shades + 0.5 + dot_tone * dots) / shades, 1.0);
}
