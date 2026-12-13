shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Each plate carries two masks for local light and two for ink appearing / receding.
uniform sampler2D ink_a : filter_linear, repeat_disable;
uniform sampler2D ink_b : filter_linear, repeat_disable;
uniform sampler2D density_a : filter_linear, repeat_disable;
uniform sampler2D density_b : filter_linear, repeat_disable;
uniform sampler2D paper : filter_nearest, repeat_enable;
uniform vec4 shutter_a;
uniform vec4 shutter_b;
uniform vec4 beam_a;
uniform vec4 beam_b;
uniform float warmth_a;
uniform float warmth_b;
uniform bool overlap;
uniform bool quiet;
uniform float tick;

vec4 print_light(vec3 ink, vec4 m, vec4 shutter, vec4 beam, float warmth) {
	float entry = smoothstep(0.0, 1.0 - shutter.z, shutter.x - shutter.z * m.b);
	float exit_mask = smoothstep(0.0, 1.0 - shutter.w, shutter.y - shutter.w * m.a);
	float gain = max(0.0, beam.w + dot(beam.xy, m.rg));
	vec3 air = vec3(1.0, 1.0 - 0.342 * warmth, 1.09 - 0.754 * warmth);
	return vec4((ink * gain + m.r * beam.z * air) * entry * (1.0 - exit_mask), entry);
}

void fragment() {
	vec3 lit = print_light(texture(ink_a, UV).rgb,texture(density_a,UV),shutter_a,beam_a,warmth_a).rgb;
	if (overlap) {
		vec4 other = print_light(texture(ink_b,UV).rgb,texture(density_b,UV),shutter_b,beam_b,warmth_b);
		lit = lit * (1.0 - 0.73 * other.a) + other.rgb;
	}
	float fiber = (texture(paper, UV).r - 0.5) * 2.02;
	float grain = 0.0;
	if (!quiet) {
		grain = texture(paper, UV + vec2(19.0,7.0) * tick / vec2(1280.0,560.0)).b - 0.5;
	}
	lit += (vec3(4.66,4.12,5.25) + 1.62 * fiber + 1.72 * grain) / 255.0;
	lit += texture(TEXTURE,UV).r * vec3(1.0,0.87,0.65);
	COLOR = vec4(lit,1.0);
}
