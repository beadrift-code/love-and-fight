shader_type canvas_item;
render_mode blend_add;
// Pixel-Quantized 2D Action Combat Slash Shader (inspired by GodotShaders Pixel Slash Shader & Blasphemous / Nine Sols).
// Every fragment snaps strictly to an integer pixel grid with 3-tone stepped color ramp and jagged pixel erosion.
// style: 0 = Curved Crescent Slash, 1 = 360 Perspective Spin, 2 = Razor Thrust / Iaido Cut, 3 = Ground Shockwave

uniform int style = 0;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float pixel_grid = 56.0;
uniform vec3 col_core : source_color = vec3(1.0, 0.98, 0.88);
uniform vec3 col_mid : source_color = vec3(1.0, 0.24, 0.40);
uniform vec3 col_edge : source_color = vec3(0.55, 0.06, 0.18);
uniform float flip_y = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	// Snap UV strictly to native pixel grid (zero blurry anti-aliasing!)
	vec2 q = (floor(UV * pixel_grid) + 0.5) / pixel_grid;
	vec2 p = q * 2.0 - 1.0;
	p.y *= flip_y;

	float n = hash21(floor(UV * pixel_grid));
	float mask = 0.0;
	float core_w = 0.0;
	float fade = 1.0 - smoothstep(0.45, 1.0, progress);

	if (style == 0) {
		// Style 0: Curved Crescent Blade Slash
		float r = length(p);
		float ang = atan(p.y, p.x); // -PI..PI
		float head = mix(-1.85, 1.45, clamp(progress * 1.45, 0.0, 1.0));
		float tail = mix(-2.25, head - 0.12, smoothstep(0.18, 0.95, progress));
		float in_arc = step(tail, ang) * step(ang, head);
		float u = clamp((ang - tail) / max(0.08, head - tail), 0.0, 1.0);
		// Crescent thickness tapers sharply at tail and curves tightly at leading razor edge
		float thick = mix(0.03, 0.24, pow(u, 0.65)) * (1.0 - progress * 0.45);
		float outer_r = 0.88 - (1.0 - u) * 0.06;
		float inner_r = outer_r - thick;
		// Pixelated jagged inner erosion
		float erode = n * 0.10 * (1.0 - u * 0.75) + progress * 0.08;
		float in_band = step(inner_r + erode, r) * step(r, outer_r);
		mask = in_arc * in_band * step(0.10, fade);
		// Razor-bright white core along leading outer rim
		core_w = step(outer_r - thick * 0.34, r) * step(0.45, u);
	} else if (style == 1) {
		// Style 1: Perspective Horizontal 360 Spin Sweep
		vec2 ep = vec2(p.x, p.y * 2.75);
		float r = length(ep);
		float ang = atan(ep.y, ep.x);
		float head = -2.6 + progress * 6.8;
		float rel = mod(head - ang + 6.2831853, 6.2831853);
		float sweep = mix(2.7, 1.2, progress);
		float in_arc = step(rel, sweep);
		float u = 1.0 - clamp(rel / max(0.1, sweep), 0.0, 1.0);
		float thick = mix(0.04, 0.22, u) * fade;
		float outer_r = 0.90;
		float inner_r = outer_r - thick + n * 0.08 * (1.0 - u);
		mask = in_arc * step(inner_r, r) * step(r, outer_r) * step(0.12, fade);
		core_w = step(outer_r - thick * 0.38, r) * step(0.42, u);
	} else if (style == 2) {
		// Style 2: Razor Spatial Thrust / Iaido Rift Cut (horizontal across quad)
		float half_w = mix(0.16, 0.02, progress) * (1.0 - abs(p.x) * 0.85);
		float d = abs(p.y);
		float len_mask = step(abs(p.x), mix(0.35, 0.96, min(1.0, progress * 2.4)));
		float erode = n * 0.05 * progress;
		mask = len_mask * step(d + erode, half_w) * step(0.10, fade);
		core_w = step(d, half_w * 0.36);
	} else {
		// Style 3: Ground Impact Shockwave Crescent (flat floor ellipse expanding outward)
		vec2 ep = vec2(p.x, (p.y - 0.15) * 3.1);
		float r = length(ep);
		float outer_r = mix(0.22, 0.94, pow(progress, 0.55));
		float thick = mix(0.20, 0.05, progress);
		float erode = n * 0.12 * progress;
		mask = step(outer_r - thick + erode, r) * step(r, outer_r) * step(0.12, fade);
		core_w = step(outer_r - thick * 0.35, r) * step(progress, 0.65);
	}

	if (mask < 0.5) {
		discard;
	}

	// Crisp 3-step pixel-art color ramp (no mushy gradients)
	vec3 col = col_mid;
	if (core_w > 0.5) {
		col = col_core;
	} else if (n > 0.62 || progress > 0.62) {
		col = col_edge;
	}
	float stepped_a = floor(clamp(fade * 1.15, 0.0, 1.0) * 4.0) / 4.0;
	COLOR = vec4(col, max(0.25, stepped_a));
}
