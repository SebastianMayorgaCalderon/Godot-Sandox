shader_type spatial;
render_mode unshaded;
// Sends light back to where it came from, like the reflectors of a road. The light
// comes from the car of the camera, so it only shines in front of it.

uniform float reach = 230.0;      // Meters where it starts to be seen.
uniform float brightness = 4.0;

void fragment() {
	float distance_to_car = length(VERTEX);
	float in_front = -normalize(VERTEX).z;
	float lit = smoothstep(reach, reach * 0.15, distance_to_car) * smoothstep(0.55, 0.9, in_front);
	ALBEDO = COLOR.rgb * (0.04 + lit * brightness);
}
