shader_type canvas_item;
render_mode blend_add;
// Nine Sols / Sekiro-Style Pixel-Quantized Combat Impact & Parry Burst Shader.
// ZERO skinny "+" lines — uses jagged asymmetric sunburst polygons, directional deflection crescents,
// and bold 45-degree diagonal diamond blade glints strictly snapped to the pixel grid!
// mode: 0 = Parry/Clash Jagged Sunburst + Directional Crescent Wave, 1 = Diagonal Diamond Glint, 2 = Execution Chest Seal, 3 = Execution Cross-Cut

uniform int mode = 0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float pixel_grid = 44.0;
uniform vec3 col_core : source_color = vec3(1.0, 0.99, 0.90);
uniform vec3 col_mid : source_color = vec3(1.0, 0.78, 0.28);
uniform vec3 col_edge : source_color = vec3(0.95, 0.28, 0.16);

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.12);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 q = (floor(UV * pixel_grid) + 0.5) / pixel_grid;
	vec2 p = q * 2.0 - 1.0;
	float n = hash21(floor(UV * pixel_grid));
	float fade = 1.0 - smoothstep(0.32, 1.0, progress);

	float mask = 0.0;
	float is_core = 0.0;

	if (mode == 0) {
		// Mode 0: Explosive Nine Sols / Sekiro Parry & Clash Sunburst + Directional Deflect Wave!
		float r = length(p);
		float ang = atan(p.y, p.x);
		float flash = 1.0 - smoothstep(0.0, 0.58, progress);

		// 1) Bold jagged asymmetric 9-spike impact sunburst core (NEVER a skinny + line!)
		float spikes = 0.44 + 0.34 * pow(abs(cos(ang * 4.5 + 0.35)), 1.7) + 0.20 * sin(ang * 7.0 - 0.8);
		float burst_r = mix(0.24, 0.88, pow(progress, 0.38)) * spikes;
		float inner_hollow = mix(0.0, 0.42, smoothstep(0.18, 0.85, progress)) * spikes;
		float sunburst = step(inner_hollow, r) * step(r, burst_r) * step(0.12, flash);

		// 2) Bold directional crescent shockwave blasting forward (+X axis, ~150 deg cone)
		float in_cone = step(abs(ang), 1.32);
		float wave_r = mix(0.32, 0.94, pow(progress, 0.45));
		float wave_w = mix(0.20, 0.05, progress) * cos(ang * 0.95);
		float erode = n * 0.12 * progress;
		float wave = in_cone * step(wave_r - wave_w + erode, r) * step(r, wave_r) * step(0.14, fade);

		mask = max(sunburst, wave);
		float core_r = mix(0.30, 0.08, progress) * (0.7 + 0.35 * abs(cos(ang * 4.5 + 0.35)));
		is_core = max(step(r, core_r) * step(0.15, flash), wave * step(wave_r - wave_w * 0.38, r) * step(progress, 0.55));
	} else if (mode == 1) {
		// Mode 1: Bold 45-Degree Sekiro Diagonal Diamond Blade Glint (compact, rich, NO skinny "+"!)
		float pulse = 1.0 - progress;
		// Rotate 45 degrees so rays sweep diagonally across the blade!
		vec2 rp = vec2(p.x * 0.7071 - p.y * 0.7071, p.x * 0.7071 + p.y * 0.7071);
		float d_dia = abs(rp.x) + abs(rp.y);
		float core_dia = step(d_dia, 0.48 * pulse);
		// Tapered diagonal flares (bold base tapering to razor pixel tips)
		float arm = mix(0.38, 0.94, pulse);
		float ray_a = step(abs(rp.y), 0.22 * pulse * pow(max(0.0, 1.0 - abs(rp.x) / arm), 1.5)) * step(abs(rp.x), arm);
		float ray_b = step(abs(rp.x), 0.22 * pulse * pow(max(0.0, 1.0 - abs(rp.y) / arm), 1.5)) * step(abs(rp.y), arm);
		mask = max(core_dia, max(ray_a, ray_b)) * step(0.08, pulse);
		is_core = step(d_dia, 0.26 * pulse);
	} else if (mode == 2) {
		// Mode 2: Tight Crimson-Gold Pixel Execution Diamond Seal on Boss chest
		float pulse = 0.78 + 0.22 * sin(progress * 6.2831853);
		float d = abs(p.x) * 1.15 + abs(p.y) * 0.86;
		float outer = step(d, 0.72 * pulse);
		float inner = step(d, 0.38 * pulse);
		mask = outer;
		is_core = inner;
		fade = pulse;
	} else {
		// Mode 3: Dramatic Execution Diagonal Pixel Spatial Flash + Burst Core
		float diag = abs((p.x + p.y) * 0.7071);
		float along = abs((p.x - p.y) * 0.7071);
		float w = mix(0.18, 0.02, progress) * (1.0 - along * 0.70);
		float cut = step(diag + n * 0.04 * progress, w) * step(along, 0.96);
		float flash = 1.0 - smoothstep(0.0, 0.55, progress);
		float r = length(p);
		float ang = atan(p.y, p.x);
		float star = step(r, 0.42 * flash * (0.65 + 0.35 * abs(cos(ang * 4.0))));
		mask = max(cut, star) * step(0.10, fade);
		is_core = max(step(diag, w * 0.40), step(r, 0.20 * flash));
	}

	if (mask < 0.5) {
		discard;
	}

	vec3 col = is_core > 0.5 ? col_core : (n > 0.62 ? col_edge : col_mid);
	float stepped_a = floor(clamp(fade * 1.2, 0.0, 1.0) * 4.0) / 4.0;
	COLOR = vec4(col, max(0.32, stepped_a));
}
