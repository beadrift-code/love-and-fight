shader_type canvas_item;
render_mode unshaded;

// Only the painted highlights catch light above the cave's multiplicative lightmap.
#include "res://scripts/effects/mine_foreground.gdshaderinc"
uniform vec4 glint : source_color = vec4(1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.65;
uniform float midtone : hint_range(0.0, 1.0) = 0.38;
uniform float contour : hint_range(0.0, 1.0) = 0.0;
uniform bool clip_to_terrain = false;
varying vec2 world_pixel;

void vertex() {
	world_pixel = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	if (clip_to_terrain && covered_by_mine_tile(world_pixel)) {
		discard;
	}
	vec4 ink = texture(TEXTURE, UV);
	float light = max(ink.r, max(ink.g, ink.b));
	float mask = smoothstep(midtone, 0.82, light);
	float edge = 0.0;
	if (contour > 0.0 && ink.a > 0.0) {
		// One painted pixel (the sprite sheets use a 2x nearest-neighbour export).
		vec2 dx = vec2(TEXTURE_PIXEL_SIZE.x * 2.0, 0.0);
		vec2 dy = vec2(0.0, TEXTURE_PIXEL_SIZE.y * 2.0);
		float sides = min(texture(TEXTURE, UV - dx).a, texture(TEXTURE, UV + dx).a);
		float ends = min(texture(TEXTURE, UV - dy).a, texture(TEXTURE, UV + dy).a);
		edge = contour * (1.0 - min(sides, ends));
	}
	COLOR = vec4(mix(ink.rgb, glint.rgb, 0.28 + 0.64 * edge), ink.a * max(mask, edge) * strength);
}
