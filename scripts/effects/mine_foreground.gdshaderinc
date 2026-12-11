uniform sampler2D foreground : filter_nearest, repeat_disable;
uniform int solid_ids;
uniform float tile_size;
uniform int platform_ids;

bool covered_by_mine_tile(vec2 world_pixel) {
	vec2 coords = world_pixel / tile_size;
	ivec2 tile = ivec2(floor(coords));
	ivec2 bounds = textureSize(foreground, 0);
	if (any(lessThan(tile, ivec2(0))) || any(greaterThanEqual(tile, bounds))) {
		return false;
	}
	int id = int(round(texelFetch(foreground, tile, 0).r * 255.0));
	return ((solid_ids >> id) & 1) != 0 || (((platform_ids >> id) & 1) != 0 && fract(coords.y) < 0.25);
}
