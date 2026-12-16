shader_type canvas_item;
// 程序化像素风格大气天穹 Shader（支持「维多利亚暮色云海」与「永夜星月云雾」双模式）：
// - 低分辨率像素网格对齐（Pixel-Snapped），保持与像素美术 100% 统一
// - 双层视差 FBM 漂移云层 + 光源侧边缘金边/银边（Directional Silver/Golden Lining）
// - 太阳/满月 Mie 大气散射光晕 + 闪烁像素星辰（夜间模式）
// - 底部平滑透明过渡，完美保留远山与维多利亚古堡剪影

uniform float mode_night : hint_range(0.0, 1.0) = 0.0;
uniform float blood_moon : hint_range(0.0, 1.0) = 0.0;
uniform float cam_x : hint_range(-10000.0, 10000.0) = 0.0;
uniform float pixel_w = 360.0;
uniform float pixel_h = 202.0;

uniform vec2 light_pos = vec2(0.24, 0.30);
uniform vec3 zenith_col : source_color = vec3(0.15, 0.11, 0.25);
uniform vec3 mid_col : source_color = vec3(0.42, 0.25, 0.42);
uniform vec3 horizon_col : source_color = vec3(0.86, 0.50, 0.44);
uniform vec3 sun_col : source_color = vec3(1.0, 0.86, 0.62);
uniform vec3 cloud_dark : source_color = vec3(0.22, 0.15, 0.30);
uniform vec3 cloud_lit : source_color = vec3(0.96, 0.72, 0.58);
uniform float horizon_fade_top = 0.48;
uniform float horizon_fade_bottom = 0.74;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.04 + vec2(13.7, 7.3);
		a *= 0.48;
	}
	return v;
}

void fragment() {
	// 像素网格量化，防止平滑噪声破坏像素画质感
	vec2 puv = vec2(floor(UV.x * pixel_w) / pixel_w, floor(UV.y * pixel_h) / pixel_h);
	float aspect = pixel_w / pixel_h;

	// 1. 天穹三段渐变（天顶 -> 中天 -> 地平线暖/冷散射）
	float y_t = clamp(puv.y / max(0.01, horizon_fade_bottom), 0.0, 1.0);
	vec3 sky = mix(zenith_col, mid_col, smoothstep(0.0, 0.58, y_t));
	sky = mix(sky, horizon_col, smoothstep(0.45, 1.0, y_t));

	// 2. 太阳 / 满月方向距离与 Mie 大气散射辉光
	vec2 d_light = (puv - light_pos) * vec2(aspect, 1.0);
	float dist = length(d_light);
	float mie_wide = exp(-dist * 2.4) * (mode_night > 0.5 ? 0.36 : 0.58);
	float mie_core = exp(-dist * 7.5) * (mode_night > 0.5 ? 0.55 : 0.72);
	vec3 active_sun_col = mix(sun_col, vec3(1.0, 0.24, 0.30), blood_moon * mode_night);
	sky += active_sun_col * (mie_wide * 0.55 + mie_core * 0.75);

	// 3. 夜间像素星辰与满月圆盘（带像素陨石坑质感）
	if (mode_night > 0.5) {
		vec2 star_cell = floor(puv * vec2(pixel_w, pixel_h));
		float sh = hash21(star_cell);
		if (sh > 0.9935 && puv.y < 0.78) {
			float tw = 0.52 + 0.48 * sin(TIME * (1.8 + fract(sh * 91.7) * 3.0) + sh * 40.0);
			float s_fade = smoothstep(0.78, 0.15, puv.y);
			vec3 s_col = mix(vec3(0.78, 0.88, 1.0), vec3(1.0, 0.82, 0.68), fract(sh * 37.3));
			sky += s_col * tw * s_fade * 0.85;
		}
		// 满月/血月主体圆盘
		float moon_r = 0.048;
		if (dist < moon_r) {
			float rim = smoothstep(moon_r, moon_r * 0.78, dist);
			float crater = vnoise(d_light * 58.0 + vec2(4.2, 1.9));
			vec3 m_base = mix(vec3(0.95, 0.96, 1.0), vec3(0.96, 0.26, 0.30), blood_moon);
			vec3 m_crater = mix(vec3(0.76, 0.80, 0.90), vec3(0.58, 0.10, 0.16), blood_moon);
			vec3 m_col = mix(m_crater, m_base, smoothstep(0.32, 0.68, crater));
			sky = mix(sky, m_col, rim);
		}
	} else {
		// 维多利亚低悬柔和落日亮核（半隐于暮云之后）
		float sun_disc = smoothstep(0.085, 0.025, dist);
		sky = mix(sky, active_sun_col * 1.12, sun_disc * 0.55);
	}

	// 4. 双层视差流动像素云（远层高空薄云 + 近层立体暮云）
	vec2 sun_dir = normalize(light_pos - puv + vec2(0.0001));
	float px_shift1 = cam_x * 0.000045 + TIME * 0.0065;
	float px_shift2 = cam_x * 0.000095 + TIME * 0.0135;

	// 远层薄卷云
	vec2 uv_c1 = vec2(puv.x * 2.8 + px_shift1, puv.y * 4.4);
	float n1 = fbm(uv_c1);
	float c1 = smoothstep(0.50, 0.74, n1) * smoothstep(0.72, 0.14, puv.y);

	// 近层主云团 + 光源方向厚度导数（Silver/Golden Lining 亮边！）
	vec2 uv_c2 = vec2(puv.x * 2.1 + px_shift2, puv.y * 3.5 + 3.1);
	float n2 = fbm(uv_c2);
	float n2_sun = fbm(uv_c2 + sun_dir * vec2(0.10, 0.14));
	float c2 = smoothstep(0.47, 0.72, n2) * smoothstep(0.68, 0.10, puv.y);
	// 面向太阳/月亮一侧更薄 -> 强散射金边/银边
	float rim_light = clamp((n2 - n2_sun) * 3.4 + exp(-dist * 3.2) * 0.65, 0.0, 1.0);
	// 像素化色阶（3~4 阶平滑量化，让云朵更有手绘像素质感）
	float rim_q = floor(rim_light * 4.5 + 0.5) / 4.5;

	vec3 c1_col = mix(cloud_dark * 1.15, cloud_lit, 0.42 + exp(-dist * 2.6) * 0.45);
	vec3 c2_col = mix(cloud_dark, cloud_lit, rim_q);
	if (mode_night > 0.5 && blood_moon > 0.5) {
		c2_col = mix(vec3(0.16, 0.05, 0.09), vec3(0.82, 0.24, 0.30), rim_q);
	}

	sky = mix(sky, c1_col, c1 * (mode_night > 0.5 ? 0.38 : 0.52));
	sky = mix(sky, c2_col, c2 * (mode_night > 0.5 ? 0.52 : 0.72));

	// 5. 底部透明羽化（白昼领地留出远山古堡剪影；夜空模式完全覆盖天空区域）
	float alpha = 1.0;
	if (mode_night < 0.5) {
		alpha = 1.0 - smoothstep(horizon_fade_top, horizon_fade_bottom, puv.y);
		// 在远山上方保留一丝柔和的金色地平线空气透视
		alpha = max(alpha, (1.0 - smoothstep(horizon_fade_bottom - 0.10, horizon_fade_bottom + 0.12, puv.y)) * 0.22);
	}
	COLOR = vec4(clamp(sky, 0.0, 1.0), clamp(alpha, 0.0, 1.0) * COLOR.a);
}
