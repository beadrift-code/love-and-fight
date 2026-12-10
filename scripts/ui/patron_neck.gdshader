shader_type canvas_item;

// Soften the cut edge over the matching skin inside the collar; preserve braids and hoods.
void fragment() {
	vec2 cell_uv = fract(UV * vec2(4.0, 2.0));
	float neck = 1.0 - smoothstep(0.16, 0.245, abs(cell_uv.x - 0.5));
	COLOR.a *= 1.0 - neck * smoothstep(0.865, 0.946, cell_uv.y);
}
