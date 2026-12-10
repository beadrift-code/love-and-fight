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
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

// 单通道渲染：正对镜头高速旋转穿刺而来的三棱黑铁破魔箭矢
vec3 eval_arrow(vec2 d, float prog, float t) {
	float dist = length(d);
	vec2 rdir = d / max(dist, 0.0001);

	// 1. 暗沉压迫的夜空 + 360° 无缝高速气流速度线
	vec3 col = vec3(0.018, 0.014, 0.028);
	float streak = smoothstep(0.56, 0.94, noise(rdir * 22.0 + vec2(dist * 3.8 - t * (10.0 + prog * 24.0), t * 3.1)));
	col += mix(vec3(0.55, 0.68, 0.85), vec3(0.95, 0.25, 0.22), prog * 0.7) * streak * smoothstep(0.06, 0.85, dist) * (0.20 + 0.65 * prog * prog);

	// 2. 指数级扑面放大的三棱箭头（带高速自旋）
	float scale = 0.008 + pow(prog, 2.85) * 1.15;
	float spin = t * 5.2 + prog * 3.6;
	mat2 rot = mat2(vec2(cos(spin), -sin(spin)), vec2(sin(spin), cos(spin)));
	vec2 q = (rot * d) / max(scale, 0.001);
	float qr = length(q);

	// 音爆激波锥环
	float shock1 = exp(-pow((qr - 1.18) / 0.14, 2.0)) * (0.35 + 0.65 * prog);
	float shock2 = exp(-pow((qr - 1.65) / 0.22, 2.0)) * 0.28 * prog;
	col += vec3(0.76, 0.86, 1.0) * shock1 * 0.75 + vec3(0.95, 0.28, 0.22) * shock2 * 0.65;

	// 三棱破甲箭簇（3 片呈 120° 的锋利金属刃 + 血槽 + 中心针尖寒芒）
	float blade_mask = 0.0;
	float edge_glint = 0.0;
	float blood_groove = 0.0;
	for (int i = 0; i < 3; i++) {
		float a = float(i) * 2.0943951;
		vec2 dir_b = vec2(cos(a), sin(a));
		vec2 perp_b = vec2(-dir_b.y, dir_b.x);
		float along = dot(q, dir_b);
		float side = abs(dot(q, perp_b));
		// 锥形刃宽随径向收尖
		float max_w = mix(0.24, 0.015, clamp(along / 1.05, 0.0, 1.0));
		if (along > -0.06 && along < 1.05 && side < max_w) {
			blade_mask = 1.0;
			// 刀脊冷钢高光
			float ridge = 1.0 - smoothstep(0.0, max_w * 0.35, side);
			edge_glint = max(edge_glint, ridge * (0.65 + 0.35 * (1.0 - along)));
			// 刃边血槽微红反光
			if (along > 0.12 && along < 0.78 && abs(side - max_w * 0.55) < 0.03) {
				blood_groove = 1.0;
			}
		}
	}

	// 后方模糊尾羽剪影（3 片羽翼）
	float fletch = 0.0;
	for (int i = 0; i < 3; i++) {
		float a = float(i) * 2.0943951 + 1.0471975;
		vec2 dir_f = vec2(cos(a), sin(a));
		vec2 perp_f = vec2(-dir_f.y, dir_f.x);
		float along = dot(q, dir_f);
		float side = abs(dot(q, perp_f));
		if (along > 0.28 && along < 1.25 && side < 0.09) {
			fletch = max(fletch, smoothstep(1.25, 0.4, along));
		}
	}
	if (fletch > 0.01 && blade_mask < 0.5) {
		col = mix(col, vec3(0.28, 0.06, 0.09), fletch * 0.82 * smoothstep(0.18, 0.55, prog));
	}

	// 金属箭簇着色（暗黑精钢 + 刺目银白刃锋 + 猩红血槽）
	if (blade_mask > 0.5) {
		vec3 steel = mix(vec3(0.11, 0.12, 0.18), vec3(0.78, 0.84, 0.94), edge_glint);
		steel = mix(steel, vec3(0.95, 0.18, 0.22), blood_groove * 0.85);
		// 逼近时金属反光加剧
		steel += vec3(0.92, 0.96, 1.0) * pow(edge_glint, 3.0) * (0.4 + 0.6 * prog);
		col = steel;
	}

	// 中心极锐利箭尖寒芒（与上一幕水波中心亮点无缝 Match Cut）
	float tip_core = exp(-qr * qr * 16.0);
	float star_h = exp(-abs(d.y) * 200.0) * exp(-abs(d.x) * (16.0 - 10.0 * prog));
	float star_v = exp(-abs(d.x) * 200.0) * exp(-abs(d.y) * (16.0 - 10.0 * prog));
	col += vec3(0.96, 0.98, 1.0) * (tip_core * 1.15 + (star_h + star_v) * (0.65 - 0.35 * prog));

	// 边缘压迫暗角
	col *= mix(0.22, 1.0, smoothstep(1.28, 0.28, dist));
	return col;
}

void fragment() {
	vec2 res = vec2(320.0, 180.0);
	vec2 puv = (floor(UV * res) + 0.5) / res;
	vec2 d = puv - vec2(0.5, 0.5);
	d.x *= 16.0 / 9.0;

	float ca = pow(u_progress, 2.1) * 0.028;
	vec2 dir = normalize(d + vec2(0.0001));
	float r = eval_arrow(d + dir * ca, u_progress, u_time).r;
	float g = eval_arrow(d, u_progress, u_time).g;
	float b = eval_arrow(d - dir * ca, u_progress, u_time).b;
	vec3 col = vec3(r, g, b);

	// 撞击玻璃瞬间冷白闪光
	col = mix(col, vec3(0.96, 0.98, 1.0), clamp(u_flash, 0.0, 1.0));
	COLOR = vec4(col, 1.0);
}
