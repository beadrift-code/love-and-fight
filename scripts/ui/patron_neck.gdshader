shader_type canvas_item;

// The actual neck dips into the collar. Taper the cut edge but preserve loose hair and hoods.
uniform vec2 neck_socket;
void fragment() {
	vec2 cell_uv = fract(UV * vec2(4.0, 2.0));
	float distance_from_center = abs(cell_uv.x - neck_socket.x);
	float neck = 1.0 - smoothstep(0.19, 0.25, distance_from_center);
	float collar_edge = neck_socket.y - 0.027 * smoothstep(0.04, 0.18, distance_from_center);
	float seam = smoothstep(collar_edge - 0.009, collar_edge + 0.005, cell_uv.y);
	COLOR.a *= 1.0 - neck * seam;
}
