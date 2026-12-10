shader_type canvas_item;

uniform float u_radius : hint_range(0.0, 1.2) = 0.0;
uniform float u_radius2 : hint_range(0.0, 1.2) = 0.0;
uniform float u_intensity : hint_range(0.0, 1.0) = 1.0;
uniform float u_pinpoint : hint_range(0.0, 1.0) = 0.0;
uniform float u_time = 0.0;

void fragment() {
	// 严格对齐 320x180 像素网格
	vec2 res = vec2(320.0, 180.0);
	vec2 puv = (floor(UV * res) + 0.5) / res;
	vec2 d = puv - vec2(0.5, 0.5);
	d.x *= 16.0 / 9.0;
	float dist = length(d);

	// 深黑镜面水底
	vec3 col = vec3(0.015, 0.012, 0.028);

	// 扩散/逆流多圈同心波纹（主波 + 尾随次波 + 微弱月光反射）
	if (u_radius > 0.002) {
		float wave_w = 0.055;
		float env1 = exp(-pow((dist - u_radius) / wave_w, 2.0));
		float env2 = exp(-pow((dist - u_radius * 0.68) / (wave_w * 0.85), 2.0)) * 0.62;
		float env3 = exp(-pow((dist - u_radius * 0.40) / (wave_w * 0.70), 2.0)) * 0.36;

		float osc = 0.5 + 0.5 * cos((dist - u_radius) * 58.0);
		float shimmer = 0.84 + 0.16 * sin(atan(d.y, d.x) * 6.0 + u_time * 3.0);
		float ring = (env1 * (0.45 + 0.55 * osc) + env2 + env3) * shimmer * u_intensity;

		// 远距衰减 + 中心微涟漪
		float falloff = smoothstep(1.05, 0.04, dist);
		ring *= falloff;

		vec3 water_tint = mix(vec3(0.32, 0.58, 0.78), vec3(0.86, 0.94, 1.0), clamp(ring * 1.15, 0.0, 1.0));
		col += water_tint * ring * 0.78;
	}

	// 第二滴水产生的回响干涉涟漪
	if (u_radius2 > 0.002) {
		float w2 = 0.044;
		float e1 = exp(-pow((dist - u_radius2) / w2, 2.0));
		float e2 = exp(-pow((dist - u_radius2 * 0.62) / (w2 * 0.8), 2.0)) * 0.52;
		float ring2 = (e1 + e2) * smoothstep(0.95, 0.03, dist) * u_intensity * 0.62;
		col += mix(vec3(0.42, 0.68, 0.92), vec3(0.92, 0.96, 1.0), clamp(ring2 * 1.2, 0.0, 1.0)) * ring2;
	}

	// 时光倒流缩回中心时的极亮单点微光（与第二幕天空亮点无缝 Match Cut）
	if (u_pinpoint > 0.001) {
		float core = exp(-dist * dist * (1400.0 - 950.0 * u_pinpoint));
		float halo = exp(-dist * 16.0) * 0.45;
		// 十字星芒
		float cross_h = exp(-abs(d.y) * 220.0) * exp(-abs(d.x) * 18.0);
		float cross_v = exp(-abs(d.x) * 220.0) * exp(-abs(d.y) * 18.0);
		float star = (core * 1.4 + halo + (cross_h + cross_v) * 0.55) * u_pinpoint;
		col += mix(vec3(0.62, 0.88, 1.0), vec3(1.0, 0.98, 0.94), clamp(core, 0.0, 1.0)) * star;
	}

	COLOR = vec4(col, 1.0);
}
