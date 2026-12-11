shader_type canvas_item;

uniform float tension : hint_range(-1.0, 1.0) = 0.0;
uniform float direction : hint_range(-1.0, 1.0) = 1.0;
uniform float energy : hint_range(0.0, 1.0) = 0.0;
uniform float style : hint_range(0.0, 2.0) = 0.0;
uniform vec4 accent : source_color = vec4(1.0);
varying vec4 sprite_tint;

void vertex() {
	sprite_tint = COLOR;
}

void fragment() {
	vec2 sample_uv = UV;
	float upper = 1.0 - smoothstep(0.12, 0.78, UV.y);
	float edge = clamp(abs(UV.x - 0.5) * 2.0, 0.0, 1.0);
	if (style < 0.5) {
		sample_uv.y += tension * upper * (0.025 + edge * 0.052);
		sample_uv.x -= tension * (UV.x - 0.5) * 0.11;
	} else if (style < 1.5) {
		sample_uv.x += direction * tension * (0.022 + UV.y * edge * 0.10);
		sample_uv.y -= tension * upper * 0.031;
	} else {
		sample_uv.x -= tension * (UV.x - 0.5) * (0.17 - UV.y * 0.11);
		sample_uv.y += tension * (1.0 - UV.y) * 0.036;
	}
	vec4 body = texture(TEXTURE, clamp(sample_uv, vec2(0.0), vec2(1.0)));
	if (sample_uv.x < 0.0 || sample_uv.x > 1.0 || sample_uv.y < 0.0 || sample_uv.y > 1.0) {
		body.a = 0.0;
	}
	float bright = smoothstep(0.15, 0.82, max(body.r, max(body.g, body.b)));
	body.rgb += accent.rgb * bright * energy * (0.16 + upper * 0.33);
	COLOR = body * sprite_tint;
}
