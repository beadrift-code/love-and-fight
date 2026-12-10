shader_type canvas_item;
render_mode unshaded;

#include "res://scripts/effects/mine_foreground.gdshaderinc"
uniform bool edge_only = false;
varying vec2 world_pixel;
varying vec4 tint;

void vertex() {
	world_pixel = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	tint = COLOR;
}

void fragment() {
	if (covered_by_mine_tile(world_pixel)) {
		discard;
	}
	vec4 ink = texture(TEXTURE, UV) * tint;
	if (edge_only) {
		float peak = max(ink.r, max(ink.g, ink.b));
		ink.a *= smoothstep(0.55, 0.88, peak) * 0.80;
	}
	COLOR = ink;
}
