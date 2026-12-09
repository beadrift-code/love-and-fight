shader_type canvas_item;
uniform float travel = 0.0;
varying float along_blade;

void vertex() {
	along_blade = VERTEX.x - VERTEX.y * 0.28;
}

void fragment() {
	float band = 1.0 - smoothstep(0.5, 3.8, abs(along_blade - mix(3.0, 41.0, travel)));
	float bevel = smoothstep(0.24, 0.76, max(COLOR.r, max(COLOR.g, COLOR.b)));
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.96, 0.80), band * bevel * 0.86);
}
