shader_type canvas_item;
render_mode unshaded;

uniform sampler2D foreground : filter_nearest, repeat_disable;
uniform int solid_ids;
uniform float tile_size;
uniform int platform_id;
uniform bool edge_only = false;
varying vec2 world_pixel;
varying vec4 tint;

void vertex() {
	world_pixel = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	tint = COLOR;
}

void fragment() {
	vec2 coords = world_pixel / tile_size;
	ivec2 tile = ivec2(floor(coords));
	ivec2 bounds = textureSize(foreground, 0);
	if (all(greaterThanEqual(tile, ivec2(0))) && all(lessThan(tile, bounds))) {
		int id = int(round(texelFetch(foreground, tile, 0).r * 255.0));
		if (((solid_ids >> id) & 1) != 0 || (id == platform_id && fract(coords.y) < 0.25)) {
			discard;
		}
	}
	vec4 ink = texture(TEXTURE, UV) * tint;
	if (edge_only) {
		float peak = max(ink.r, max(ink.g, ink.b));
		ink.a *= smoothstep(0.55, 0.88, peak) * 0.80;
	}
	COLOR = ink;
}
