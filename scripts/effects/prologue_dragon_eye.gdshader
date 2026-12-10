shader_type canvas_item;

uniform float u_shatter : hint_range(0.0, 1.0) = 1.0;
uniform float u_eye_open : hint_range(0.0, 1.0) = 0.0;
uniform float u_pupil_focus : hint_range(0.0, 1.0) = 0.0;
uniform float u_ring_morph : hint_range(0.0, 1.0) = 0.0;
uniform float u_time = 0.0;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash1(i), hash1(i + vec2(1.0, 0.0)), f.x),
		mix(hash1(i + vec2(0.0, 1.0)), hash1(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = p * 2.05 + vec2(7.1, 11.3);
		a *= 0.5;
	}
	return v;
}

// Voronoi 碎玻璃网格：返回 x=边缘距离, y=碎片ID, z=中心放射裂纹
vec3 glass_voronoi(vec2 p) {
	// 极坐标拉伸制造从撞击点中心爆裂的放射状碎玻璃片
	float r = length(p);
	vec2 sp = p * (4.2 + 1.8 / (0.35 + r));
	vec2 n = floor(sp);
	vec2 f = fract(sp);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash2(n + g);
			vec2 diff = g + o - f;
			float d = dot(diff, diff);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = hash1(n + g);
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	float edge = sqrt(d2) - sqrt(d1);
	// 叠加从正中爆开的 9 条放射主裂纹
	float ang = atan(p.y, p.x);
	float spoke = abs(sin(ang * 4.5 + noise(vec2(r * 5.0, ang)) * 0.7));
	float radial_crack = smoothstep(0.055, 0.008, spoke * (0.35 + r * 1.4));
	return vec3(edge, id, radial_crack);
}

// 渲染碎裂玻璃背后的「熔岩暗金巨龙竖瞳」
vec3 eval_dragon_eye(vec2 p, float open_amt, float focus, float morph, float t) {
	// 杏仁状掠食者巨龙眼睑开合曲线
	float eye_w = 0.64;
	float max_h = 0.28 * open_amt;
	float x_norm = clamp(p.x / eye_w, -1.0, 1.0);
	float arch = max(0.0, 1.0 - x_norm * x_norm);
	// 微微上挑的冷酷龙眼轮廓
	float tilt_y = p.y - p.x * 0.07;
	float lid_h = max_h * pow(arch, 0.82);

	// 眼睑外的暗黑龙鳞皮肤
	float scale_n = fbm(p * 14.0 + vec2(0.0, 2.0));
	vec3 skin = mix(vec3(0.02, 0.015, 0.025), vec3(0.08, 0.05, 0.04), scale_n * open_amt);
	// 眼眶边缘微弱熔岩反光
	float lid_dist = abs(tilt_y) - lid_h;
	float rim_glow = exp(-max(lid_dist, 0.0) * 28.0) * open_amt * 0.45;
	skin += vec3(0.85, 0.36, 0.08) * rim_glow;

	if (abs(tilt_y) > lid_h || abs(p.x) > eye_w || open_amt < 0.01) {
		return skin;
	}

	// 眼球内部：熔岩暗金虹膜 + 燃烧纹路 + 竖直猫/龙瞳
	float r = length(p);
	float iris_r = 0.31;
	vec3 eye_col = vec3(0.04, 0.015, 0.01);

	if (r < iris_r * 1.15) {
		vec2 rdir = p / max(r, 0.0001);
		// 360° 无缝熔岩虹膜放射纹理
		float veins = fbm(rdir * 6.5 + vec2(r * 11.0 - t * 0.45, t * 0.25));
		float magma = fbm(p * 16.0 - vec2(0.0, t * 0.55));
		float iris_ring = smoothstep(iris_r * 1.05, iris_r * 0.82, r);
		float inner_fire = exp(-abs(r - 0.14) * 14.0);

		vec3 dark_bronze = vec3(0.26, 0.08, 0.02);
		vec3 molten_orange = vec3(0.92, 0.38, 0.06);
		vec3 liquid_gold = vec3(1.0, 0.84, 0.34);

		vec3 iris = mix(dark_bronze, molten_orange, smoothstep(0.28, 0.72, veins));
		iris = mix(iris, liquid_gold, smoothstep(0.50, 0.88, veins * 0.65 + magma * 0.55) + inner_fire * 0.45);
		// 虹膜外圈深焦黑边框
		iris *= mix(0.22, 1.0, smoothstep(iris_r * 1.02, iris_r * 0.76, r));
		eye_col = mix(eye_col, iris, iris_ring);

		// 锋利竖直龙瞳（随 u_pupil_focus 猛然收窄锁定玩家！）
		float slit_w = mix(0.085, 0.026, focus);
		float slit_h = 0.24;
		float sy = clamp(p.y / slit_h, -1.0, 1.0);
		float local_w = slit_w * sqrt(max(0.0, 1.0 - sy * sy));
		float slit_mask = smoothstep(local_w + 0.008, local_w - 0.006, abs(p.x)) * step(abs(p.y), slit_h);
		// 竖瞳边缘灼热金线
		float slit_rim = exp(-abs(abs(p.x) - local_w) * 75.0) * step(abs(p.y), slit_h) * 0.85;
		eye_col = mix(eye_col, vec3(0.015, 0.008, 0.012), slit_mask);
		eye_col += vec3(1.0, 0.88, 0.42) * slit_rim * (1.0 - slit_mask * 0.7);

		// 眼球湿润冷白高光反光点
		float glint1 = exp(-dot(p - vec2(-0.11, -0.09), p - vec2(-0.11, -0.09)) * 420.0);
		float glint2 = exp(-dot(p - vec2(0.14, 0.06), p - vec2(0.14, 0.06)) * 900.0) * 0.5;
		eye_col += vec3(1.0, 0.96, 0.86) * (glint1 + glint2);
	}

	// 上眼睑自然投影阴影
	float lid_shadow = smoothstep(0.0, 0.08, lid_h - abs(tilt_y));
	eye_col *= mix(0.25, 1.0, lid_shadow);

	// 变形过渡到下一幕齿轮圆环：龙瞳外环亮起灼目暗金星环
	if (morph > 0.01) {
		float gold_ring = exp(-pow((r - iris_r) / 0.022, 2.0));
		eye_col = mix(eye_col, vec3(0.02, 0.015, 0.025), morph * 0.75);
		eye_col += vec3(0.98, 0.78, 0.38) * gold_ring * morph * 1.45;
	}
	return eye_col;
}

void fragment() {
	vec2 res = vec2(320.0, 180.0);
	vec2 puv = (floor(UV * res) + 0.5) / res;
	vec2 d = puv - vec2(0.5, 0.5);
	d.x *= 16.0 / 9.0;

	// 计算碎玻璃碎片与折射位移
	vec3 g = glass_voronoi(d);
	float shard_id = g.y;
	vec2 refract_off = (hash2(vec2(shard_id * 37.0, shard_id * 91.0)) - 0.5) * 0.042 * u_shatter * (1.0 - u_ring_morph);

	vec3 col = eval_dragon_eye(d + refract_off, u_eye_open, u_pupil_focus, u_ring_morph, u_time);

	// 叠加碎裂玻璃锋利反光裂纹（随变形成齿轮逐渐消散）
	float glass_vis = u_shatter * (1.0 - u_ring_morph);
	if (glass_vis > 0.01) {
		float crack_v = smoothstep(0.075, 0.015, g.x);
		float crack = max(crack_v, g.z * 0.95);
		// 碎片斜面微弱冷灰镜面反光
		float facet = smoothstep(0.72, 0.98, shard_id) * 0.14 * glass_vis;
		col += vec3(0.75, 0.84, 0.96) * facet;
		col = mix(col, vec3(0.90, 0.95, 1.0), crack * 0.82 * glass_vis);
	}

	// 边缘暗角
	col *= mix(0.28, 1.0, smoothstep(1.32, 0.42, length(d)));
	COLOR = vec4(col, 1.0);
}
