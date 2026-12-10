shader_type canvas_item;

uniform float u_progress : hint_range(0.0, 1.0) = 0.0;
uniform float u_time = 0.0;
uniform float u_flash : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.05 + vec2(13.7, 7.3);
		a *= 0.5;
	}
	return v;
}

vec3 eval_scene(vec2 d, float prog, float t) {
	float dist = length(d);
	vec2 rdir = d / max(dist, 0.0001);

	// 1. 暴风夜空 + 越来越狂暴的径向冲刺云流（360° 无缝周期采样，零水平接缝）
	float sky_speed = 1.2 + prog * 7.5;
	float log_r = log(max(dist, 0.008)) * 1.9 - t * sky_speed;
	float clouds = fbm(rdir * 2.6 + vec2(log_r * 0.65, -log_r * 0.45));
	vec3 sky = mix(vec3(0.02, 0.015, 0.045), vec3(0.11, 0.06, 0.16), clouds * (0.45 + 0.55 * prog));

	// 径向速度线（陨石高速逼近时的空气撕裂，360° 无缝）
	float streak = smoothstep(0.60, 0.94, noise(rdir * 16.0 + vec2(dist * 3.5 - t * (6.0 + prog * 14.0), t * 2.1)));
	sky += vec3(0.95, 0.52, 0.25) * streak * smoothstep(0.12, 0.95, dist) * prog * prog * 0.45;

	// 2. 指数级扑面膨胀的陨石球体（从 1px 天空亮点 -> 吞没整个视野！）
	float radius = 0.006 + pow(prog, 2.75) * 1.48;
	float nd = dist / max(radius, 0.001);

	vec3 col = sky;

	// 外层炽热大气燃烧激波 + 烈焰尾环（360° 无缝湍流）
	float rot_a = t * 0.7;
	vec2 rrot = vec2(rdir.x * cos(rot_a) - rdir.y * sin(rot_a), rdir.x * sin(rot_a) + rdir.y * cos(rot_a));
	float turb = fbm(rrot * 3.8 + vec2(dist * 5.0 - t * (3.0 + prog * 7.5), -dist * 3.5 + t * 2.2));
	float halo = exp(-max(nd - 0.82, 0.0) * (2.6 - 1.1 * prog));
	float flare_ring = exp(-pow((nd - 1.12 - turb * 0.24) / 0.28, 2.0));
	vec3 fire_outer = mix(vec3(0.92, 0.22, 0.08), vec3(1.0, 0.68, 0.24), clamp(turb * 1.3, 0.0, 1.0));
	vec3 moon_ether = vec3(0.64, 0.90, 1.0);
	col += fire_outer * (halo * 0.85 + flare_ring * 0.95) * (0.35 + 0.85 * prog);
	col += moon_ether * exp(-max(nd - 0.95, 0.0) * 5.0) * (0.45 + 0.35 * (1.0 - prog));

	// 陨石球体表面（球面法线 + 苍白旧月岩壳 + 灼热岩浆裂缝）
	if (nd < 1.0) {
		float z = sqrt(max(0.0, 1.0 - nd * nd));
		vec2 sph_uv = (d / max(radius, 0.001)) * (1.0 / (0.45 + z)) + vec2(t * 0.35, -t * 0.22);
		float rock = fbm(sph_uv * 4.2);
		float crack_n = abs(fbm(sph_uv * 6.5 + vec2(3.1, 8.4)) - 0.5);
		float crack = smoothstep(0.11, 0.015, crack_n);

		// 外圈受空气压缩灼烧呈炽白/烈焰金，内部是裂开的暗月巨岩
		float rim = pow(1.0 - z, 1.6);
		vec3 crust = mix(vec3(0.14, 0.12, 0.19), vec3(0.55, 0.56, 0.68), rock);
		vec3 molten = mix(vec3(1.0, 0.35, 0.12), vec3(1.0, 0.96, 0.84), clamp(crack * 1.2 + prog * 0.45, 0.0, 1.0));
		vec3 sphere_col = mix(crust, molten, clamp(crack * 0.95 + rim * 0.85, 0.0, 1.0));
		// 初始亮点阶段偏冷白星光，扑近后转为灼目白炽火球
		vec3 star_core = vec3(1.0, 0.98, 0.95);
		col = mix(star_core, sphere_col, smoothstep(0.03, 0.28, prog));
		col += vec3(1.0, 0.72, 0.32) * rim * (0.55 + 0.75 * prog);
	}

	// 压迫感边缘暗角（撞击前夕收紧视野）
	float vig = smoothstep(1.35, 0.32, dist);
	col *= mix(0.28, 1.0, vig);
	return col;
}

void fragment() {
	vec2 res = vec2(320.0, 180.0);
	vec2 puv = (floor(UV * res) + 0.5) / res;
	vec2 d = puv - vec2(0.5, 0.5);
	d.x *= 16.0 / 9.0;

	// 随陨石逼近越来越猛烈的 RGB 色散撕裂
	float ca = pow(u_progress, 2.2) * 0.026;
	vec2 dir = normalize(d + vec2(0.0001));
	float r = eval_scene(d + dir * ca, u_progress, u_time).r;
	float g = eval_scene(d, u_progress, u_time).g;
	float b = eval_scene(d - dir * ca, u_progress, u_time).b;
	vec3 col = vec3(r, g, b);

	// 撞击瞬间白金过曝吞没全屏
	col = mix(col, vec3(1.0, 0.97, 0.90), clamp(u_flash, 0.0, 1.0));
	COLOR = vec4(col, 1.0);
}
