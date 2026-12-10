shader_type canvas_item;

uniform float u_reveal : hint_range(0.0, 1.0) = 1.0;
uniform float u_angle = 0.0;
uniform float u_tension : hint_range(0.0, 1.0) = 0.0;
uniform float u_pulse : hint_range(0.0, 1.0) = 0.0;

// 精密像素风机械齿轮 SDF：返回 x=实体遮罩, y=金属高光
vec2 gear_mask(vec2 p, vec2 center, float r_outer, float r_inner, float teeth, float tooth_h, float rot) {
	vec2 q = p - center;
	float r = length(q);
	float a = atan(q.y, q.x) + rot;
	// 梯形齿廓
	float tooth_wave = clamp(cos(a * teeth) * 2.6, -1.0, 1.0) * 0.5 + 0.5;
	float rad = r_outer + tooth_wave * tooth_h;

	float body = step(r, rad) * step(r_inner, r);
	// 镂空辐条（4 根机械辐条）
	float spoke_ring = step(r_inner * 1.45, r) * step(r, r_outer * 0.76);
	float spoke_ang = abs(sin(a * 2.0));
	float hole = spoke_ring * step(0.24, spoke_ang);
	float mask = body * (1.0 - hole);

	// 金属倒角与法线高光
	float rim = exp(-abs(r - r_outer) * 55.0) + exp(-abs(r - r_inner) * 65.0);
	float bevel = 0.5 + 0.5 * sin(a * 1.0 + 0.8);
	return vec2(mask, clamp(rim * 0.7 + bevel * 0.45, 0.0, 1.0));
}

void fragment() {
	vec2 res = vec2(320.0, 180.0);
	vec2 puv = (floor(UV * res) + 0.5) / res;
	vec2 d = puv - vec2(0.5, 0.5);
	d.x *= 16.0 / 9.0;
	float dist = length(d);

	// 暗黑哥特钟表深底
	vec3 col = vec3(0.016, 0.013, 0.026);

	// 暗金与血红压迫背光（随 00:00:03 倒计时脉冲增强）
	float core_glow = exp(-dist * 3.0) * (0.20 + 0.25 * u_tension + 0.22 * u_pulse);
	col += mix(vec3(0.52, 0.34, 0.14), vec3(0.75, 0.10, 0.16), u_tension * 0.72) * core_glow;

	// 5 个正反咬合旋转的精密机械齿轮
	vec3 bronze_dark = vec3(0.16, 0.11, 0.08);
	vec3 bronze_gold = vec3(0.78, 0.58, 0.28);
	vec3 iron_dark = vec3(0.10, 0.11, 0.16);
	vec3 iron_hi = vec3(0.42, 0.44, 0.54);

	// 1. 中心主齿轮（承接龙瞳半径 0.31，顺时针转动）
	vec2 g0 = gear_mask(d, vec2(0.0, 0.0), 0.31, 0.12, 16.0, 0.036, u_angle * 1.0);
	// 2. 左上咬合副齿轮（逆时针）
	vec2 g1 = gear_mask(d, vec2(-0.46, -0.22), 0.19, 0.06, 12.0, 0.030, -u_angle * 1.33 + 0.2);
	// 3. 右下咬合副齿轮（逆时针）
	vec2 g2 = gear_mask(d, vec2(0.46, 0.22), 0.19, 0.06, 12.0, 0.030, -u_angle * 1.33 + 0.5);
	// 4. 右上铁灰齿轮（顺时针快速）
	vec2 g3 = gear_mask(d, vec2(0.52, -0.28), 0.14, 0.04, 10.0, 0.025, u_angle * 1.6);
	// 5. 左下铁灰齿轮（顺时针快速）
	vec2 g4 = gear_mask(d, vec2(-0.52, 0.28), 0.14, 0.04, 10.0, 0.025, u_angle * 1.6);

	if (g3.x > 0.5) col = mix(iron_dark, iron_hi, g3.y) * 0.72;
	if (g4.x > 0.5) col = mix(iron_dark, iron_hi, g4.y) * 0.72;
	if (g1.x > 0.5) col = mix(bronze_dark, bronze_gold, g1.y) * 0.80;
	if (g2.x > 0.5) col = mix(bronze_dark, bronze_gold, g2.y) * 0.80;
	if (g0.x > 0.5) col = mix(bronze_dark, bronze_gold, g0.y) * 0.86;

	// 哥特宿命双圆环 + 旋转星盘刻度（精准压在齿轮之上）
	float ring_outer = exp(-pow((dist - 0.44) / 0.008, 2.0));
	float ring_inner = exp(-pow((dist - 0.31) / 0.007, 2.0));
	float a_rot = atan(d.y, d.x) - u_angle * 0.55;
	float ticks = step(0.86, cos(a_rot * 24.0)) * step(0.39, dist) * step(dist, 0.44);
	vec3 ring_col = mix(vec3(0.95, 0.78, 0.44), vec3(1.0, 0.32, 0.36), u_tension * 0.45 + u_pulse * 0.35);
	col += ring_col * (ring_outer * 0.95 + ring_inner * 0.85 + ticks * 0.55);

	// 中心压暗一点，保证前方暴涨的血红「00:00:03」倒计时读感极度清晰！
	float center_dim = smoothstep(0.05, 0.42, dist);
	col *= mix(0.42, 1.0, center_dim);
	// 边缘暗角
	col *= mix(0.24, 1.0, smoothstep(1.30, 0.45, dist));
	col *= u_reveal;

	COLOR = vec4(col, 1.0);
}
