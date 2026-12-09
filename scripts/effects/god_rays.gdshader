shader_type canvas_item;
render_mode blend_add;
// GitHub GodotShaders 风格 2D 体积丁达尔光柱（God Rays）Shader：
// - 从天空光源点斜向辐射，用双频滚动噪声模拟穿过云缝的动态光束
// - 100% 柔和边缘与上下渐隐，彻底杜绝生硬多边形硬边
// - 轻度像素网格对齐，与像素画无缝融合

uniform float angle = -0.34;
uniform float position = 0.24;
uniform float spread : hint_range(0.0, 1.0) = 0.46;
uniform float cutoff : hint_range(-1.0, 1.0) = 0.14;
uniform float falloff : hint_range(0.0, 1.5) = 0.42;
uniform float edge_fade : hint_range(0.0, 0.5) = 0.20;
uniform float speed = 0.85;
uniform float ray1_density = 8.5;
uniform float ray2_density = 24.0;
uniform float ray2_intensity : hint_range(0.0, 1.0) = 0.38;
uniform float seed = 5.0;
uniform float intensity : hint_range(0.0, 1.5) = 0.46;
uniform float cam_parallax = 0.0;
uniform float pixel_w = 360.0;
uniform float pixel_h = 202.0;
uniform vec4 ray_color : source_color = vec4(1.0, 0.84, 0.56, 1.0);

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453123);
}

float noise1d(vec2 uv) {
	vec2 i = floor(uv);
	vec2 f = fract(uv);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

mat2 rot2d(float a) {
	return mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a)));
}

void fragment() {
	// 轻度像素对齐，让体积光既有丝滑过渡又不脱离像素网格
	vec2 uv = vec2(floor(UV.x * pixel_w) / pixel_w, floor(UV.y * pixel_h) / pixel_h);

	// 从高空云隙向外斜射的透视坐标变换
	vec2 centered = uv - vec2(position, 0.0);
	vec2 rot_uv = rot2d(angle) * centered;
	float persp = max(0.06, uv.y + spread);
	vec2 ray_uv = vec2(rot_uv.x / persp + cam_parallax, uv.y);

	// 双频滚动噪声光束（模拟云隙随风开合）
	vec2 r1 = vec2(ray_uv.x * ray1_density + sin(TIME * 0.11 * speed) * 0.8 + seed, 1.0);
	vec2 r2 = vec2(ray_uv.x * ray2_density + sin(TIME * 0.19 * speed) * 0.5 + seed * 1.7, 2.3);

	float n1 = noise1d(r1);
	float n2 = noise1d(r2);
	float rays = clamp(n1 + (n2 * ray2_intensity), 0.0, 1.0);
	rays = smoothstep(cutoff, 1.0, rays);

	// 柔和四边渐隐 + 顶部云层淡入 + 底部空气消散
	float cut = smoothstep(0.0, edge_fade, uv.x) * smoothstep(1.0, 1.0 - edge_fade, uv.x);
	float top_fade = smoothstep(0.0, 0.14, uv.y);
	float bot_fade = pow(clamp(1.0 - uv.y, 0.0, 1.0), 1.0 + falloff * 1.6);

	float beam = rays * cut * top_fade * bot_fade * intensity;
	COLOR = vec4(ray_color.rgb * beam, beam * ray_color.a);
}
