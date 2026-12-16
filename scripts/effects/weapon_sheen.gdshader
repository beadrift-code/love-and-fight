shader_type canvas_item;
uniform float travel = 0.0;
uniform vec3 accent : source_color = vec3(1.0,0.96,0.8);
// Held sprite vertices are grip-relative, including mirrored atlas frames.
uniform vec2 parry_tip = vec2(0.0);
varying float along_blade;

void vertex() {
	float len_sq = dot(parry_tip, parry_tip);
	along_blade = len_sq > 0.0 ? dot(VERTEX, parry_tip) / len_sq : VERTEX.x - VERTEX.y * 0.28;
}

void fragment() {
	float band = 1.0 - smoothstep(0.5, 3.8, abs(along_blade - mix(3.0, 41.0, travel)));
	float bevel = smoothstep(0.24, 0.76, max(COLOR.r, max(COLOR.g, COLOR.b)));
	if (dot(parry_tip, parry_tip) > 0.0) {
		float d = abs(along_blade - mix(0.22, 1.08, travel));
		float metal = smoothstep(0.12, 0.27, along_blade) * (0.28 + 0.72 * bevel);
		float glint = 1.0 - smoothstep(0.04, 0.22, d);
		float pulse = 1.0 - smoothstep(0.75, 1.0, travel);
		vec3 silver = mix(accent, vec3(1.0), smoothstep(0.65, 1.0, glint));
		COLOR.rgb = mix(COLOR.rgb, silver, metal * (0.40 + 0.60 * glint) * pulse);
	} else {
		COLOR.rgb = mix(COLOR.rgb, accent, band * bevel * 0.86);
	}
}
