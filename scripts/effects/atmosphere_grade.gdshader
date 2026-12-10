shader_type canvas_item;
// 暗黑哥特 / 维多利亚全屏氛围后处理（挂于 UI 层之下，保证文字与界面 100% 锐利）：
// - 冷暖分离调色（暗部偏冷靛紫，高光偏暖琥珀金；纯黑岩壁保持泰拉瑞亚式纯黑）
// - 柔和呼吸感暗角（Vignette）与残血/中毒/血月情境边缘氛围

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec3 shadow_tint : source_color = vec3(0.08, 0.07, 0.16);
uniform vec3 highlight_tint : source_color = vec3(1.04, 0.96, 0.84);
uniform float grade_strength : hint_range(0.0, 1.0) = 0.28;
uniform float contrast_amt : hint_range(0.85, 1.25) = 1.05;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.36;
uniform vec3 vignette_color : source_color = vec3(0.04, 0.03, 0.08);
uniform float danger_pulse : hint_range(0.0, 1.0) = 0.0;
uniform float poison_pulse : hint_range(0.0, 1.0) = 0.0;
uniform float haze_strength : hint_range(0.0, 0.35) = 0.0;
uniform vec3 haze_color : source_color = vec3(0.16, 0.14, 0.24);
// PixelCore 胶片软肩高光压缩（低于 shoulder 原样保留，高于 shoulder 平滑收束不爆白）
uniform float shoulder : hint_range(0.55, 1.0) = 0.78;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec4 src = texture(screen_tex, uv);
	vec3 col = src.rgb;

	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	// 保护纯黑深渊岩壁（luma < 0.02 时不提亮，维持泰拉瑞亚式深邃黑暗）
	float lit_mask = smoothstep(0.018, 0.16, luma);

	// 1. 轻度胶片对比度
	vec3 graded = mix(vec3(0.5), col, contrast_amt);
	graded = clamp(graded, 0.0, 1.0);

	// 2. 冷暖分离调色（暗部冷靛紫、亮部暖琥珀金）
	float hi_w = smoothstep(0.32, 0.88, luma);
	float sh_w = (1.0 - hi_w) * lit_mask;
	vec3 split_col = graded;
	split_col = mix(split_col, split_col + shadow_tint * 0.22, sh_w * grade_strength);
	split_col = mix(split_col, split_col * highlight_tint, hi_w * grade_strength);

	// 3. 轻度群系/维多利亚空气薄雾
	split_col = mix(split_col, haze_color, haze_strength * lit_mask);

	// 4. 柔和暗角（中心通透，四角微收暗）
	vec2 centered = (uv - vec2(0.5)) * vec2(1.18, 1.0);
	float dist = length(centered);
	float vig = smoothstep(0.42, 0.94, dist);
	split_col = mix(split_col, vignette_color, vig * vignette_strength);

	// 5. 残血/流血暗红边缘脉动 & 菌窟中毒边缘绿晕
	if (danger_pulse > 0.001) {
		float edge_d = smoothstep(0.36, 0.86, dist) * danger_pulse;
		split_col = mix(split_col, vec3(0.62, 0.06, 0.12), edge_d * 0.42);
	}
	if (poison_pulse > 0.001) {
		float edge_p = smoothstep(0.38, 0.88, dist) * poison_pulse;
		split_col = mix(split_col, vec3(0.10, 0.46, 0.28), edge_p * 0.30);
	}

	// 6. PixelCore 胶片软肩高光压缩（保护暗部与中灰，柔和收束火把/彩窗/爆炸过曝高光）
	vec3 clamped = max(split_col, vec3(0.0));
	if (shoulder < 0.999) {
		float span = max(1.0 - shoulder, 0.001);
		vec3 rolled = shoulder + span * (1.0 - exp(-(clamped - vec3(shoulder)) / span));
		clamped = mix(clamped, rolled, step(vec3(shoulder), clamped));
	}

	COLOR = vec4(clamp(clamped, 0.0, 1.0), 1.0);
}
