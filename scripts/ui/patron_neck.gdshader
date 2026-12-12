shader_type canvas_item;

// Tuck the neck into the collar while leaving long hair, beards and hoods outside it.
uniform vec2 neck_socket;
uniform float collar_rise = 0.080;
uniform bool broad_neck = false;

void fragment() {
	vec2 relative = fract(UV * vec2(4.0, 2.0)) - neck_socket;
	float side = abs(relative.x);
	float neck = broad_neck ? 1.0 : 1.0 - smoothstep(0.235, 0.295, side);
	float hem = relative.y + collar_rise * smoothstep(0.0, 0.18, side);
	if (broad_neck && relative.y > -0.24) {
		float inset = mix(0.34, 0.177, smoothstep(-0.226, -0.077, relative.y));
		inset += 0.22 * (1.0 - smoothstep(-0.24, -0.19, relative.y));
		hem = max(hem, side - inset);
	}
	float contact = smoothstep(-0.054, 0.004, hem);
	COLOR.rgb *= 1.0 - neck * contact * 0.46;
	COLOR.a *= 1.0 - neck * smoothstep(-0.007, 0.004, hem);
}
