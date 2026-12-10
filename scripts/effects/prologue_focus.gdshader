shader_type canvas_item;

uniform float u_reveal : hint_range(0.0, 1.0) = 0.0;
uniform float u_blur : hint_range(0.0, 1.0) = 1.0;
uniform float u_eyes_open : hint_range(0.0, 1.0) = 0.0;
uniform vec2 u_eye_left = vec2(0.455, 0.405);
uniform vec2 u_eye_right = vec2(0.545, 0.405);
uniform float u_time = 0.0;

void fragment() {
	vec2 uv = UV;
	// 12 方向双环散景失焦（从极度模糊平滑拉焦到锐利像素原画）
	vec4 sharp = texture(TEXTURE, uv);
	vec4 col = sharp;
	if (u_blur > 0.005) {
		vec2 px = TEXTURE_PIXEL_SIZE * (u_blur * 16.0);
		vec4 acc = sharp * 2.0;
		float w = 2.0;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.78539816;
			vec2 off = vec2(cos(a), sin(a));
			acc += texture(TEXTURE, uv + off * px * 0.55) * 1.2;
			acc += texture(TEXTURE, uv + off * px) * 0.8;
			w += 2.0;
		}
		col = acc / w;
	}

	// 黑屏消退：从纯黑浮现出薇薇安的脸庞
	vec3 final_col = col.rgb * u_reveal;

	// 黑屏期间先浮现一双摄人心魄的猩红眼眸（与原画双眼位置精准重合，随着画面亮起自然融入原画）
	float eye_solo = u_eyes_open * (1.0 - smoothstep(0.18, 0.72, u_reveal));
	if (eye_solo > 0.002) {
		float lid_h = mix(0.001, 0.022, smoothstep(0.0, 1.0, u_eyes_open));
		float pulse = 0.88 + 0.12 * sin(u_time * 2.8);
		for (int e = 0; e < 2; e++) {
			vec2 ec = (e == 0) ? u_eye_left : u_eye_right;
			vec2 ed = uv - ec;
			// 杏仁眼型 + 垂直睁眼裁切
			vec2 q = vec2(ed.x / 0.026, ed.y / max(lid_h, 0.001));
			float iris = exp(-dot(q, q) * 2.6);
			vec2 qp = vec2(ed.x / 0.009, ed.y / max(lid_h * 0.85, 0.001));
			float pupil = exp(-dot(qp, qp) * 5.0);
			// 柔和猩红眼周微辉（平滑衰减无硬圈）
			vec2 gh = vec2(ed.x * 1.777, ed.y);
			float glow = exp(-length(gh) * 16.0) * 0.42;

			vec3 crimson = vec3(0.95, 0.14, 0.24);
			vec3 core_glint = vec3(1.0, 0.65, 0.68);
			final_col += (crimson * (iris * 1.25 + glow) + core_glint * pupil * 0.85) * eye_solo * pulse;
		}
	}

	// 底部柔和暗渐层（让纯白台词不靠弹窗框也能绝对清晰）
	float bot_fade = smoothstep(0.68, 0.96, uv.y);
	final_col *= mix(1.0, 0.28, bot_fade * u_reveal);

	COLOR = vec4(final_col, 1.0);
}
