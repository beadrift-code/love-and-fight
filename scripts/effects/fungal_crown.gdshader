shader_type canvas_item;

#include "res://scripts/effects/arena_joints.gdshaderinc"

uniform float crown_motion : hint_range(-12.0, 12.0) = 0.0;
uniform float crown_light : hint_range(0.0, 1.4) = 0.0;
uniform float crown_side : hint_range(-1.0, 1.0) = 0.0;
uniform float open_core : hint_range(0.0, 1.0) = 0.0;
varying vec4 sprite_tint;

void vertex() {
	VERTEX = pose_vertex(VERTEX, UV);
	UV = (cell + UV) / sheet;
	sprite_tint = COLOR;
}

void fragment() {
	vec2 at = UV;
	float upper = 1.0 - smoothstep(0.05, 0.61, UV.y);
	float side_weight = 0.55 + 0.45 * (UV.x * 2.0 - 1.0) * crown_side;
	at.y -= crown_motion * TEXTURE_PIXEL_SIZE.y * upper * side_weight;
	at.x -= crown_motion * crown_side * TEXTURE_PIXEL_SIZE.x * upper * 0.28;
	vec4 paint = texture(TEXTURE, clamp(at, vec2(0.0), vec2(1.0)));
	if (at.y < 0.0 || at.y > 1.0 || at.x < 0.0 || at.x > 1.0) {
		paint.a = 0.0;
	}
	float gills = smoothstep(0.06, 0.27, paint.r - paint.b)
		* smoothstep(0.26, 0.66, paint.r) * (1.0 - smoothstep(0.44, 0.65, at.y));
	float lit_side = mix(1.0, smoothstep(-0.35, 0.4, (at.x * 2.0 - 1.0) * crown_side), abs(crown_side) * 0.78);
	float kernel = smoothstep(0.56, 0.93, paint.g) * smoothstep(0.64, 0.83, at.y);
	paint.rgb += vec3(1.0, 0.64, 0.20) * gills * lit_side * crown_light * 0.73;
	paint.rgb += vec3(0.60, 0.91, 0.22) * kernel * open_core * 0.58;
	vec4 upper_texel = texture(TEXTURE,at-vec2(0.,TEXTURE_PIXEL_SIZE.y));
	float edge = max(1.-upper_texel.a, clamp(paint.g-upper_texel.g,0.,1.));
	paint.rgb += vec3(.09,.74,.64)*(.35*edge+.07*crown_light);
	COLOR = shed(paint,UV,TEXTURE_PIXEL_SIZE) * sprite_tint;
}
