shader_type canvas_item;
render_mode unshaded;

#include "res://scripts/effects/arena_joints.gdshaderinc"

uniform vec4 accent : source_color = vec4(1.0, 0.75, 0.4, 1.0);
uniform float phase_glow : hint_range(0.0, 1.0) = 0.0;
varying vec4 tint;

void vertex() {
	VERTEX = pose_vertex(VERTEX, UV);
	UV = (cell + UV) / sheet;
	tint = COLOR;
}

void fragment() {
	vec2 at = UV;
	vec4 metal = texture(TEXTURE, at);
	vec2 px = TEXTURE_PIXEL_SIZE;
	float neighbors = min(min(texture(TEXTURE, at + vec2(px.x, 0.0)).a, texture(TEXTURE, at - vec2(px.x, 0.0)).a),
		min(texture(TEXTURE, at + vec2(0.0, px.y)).a, texture(TEXTURE, at - vec2(0.0, px.y)).a));
	float rim = 1.0 - neighbors;
	float spec = smoothstep(0.44, 0.90, max(metal.r, max(metal.g, metal.b)));
	float pulse = 0.55 + 0.45 * sin(TIME * 3.5 + UV.y * 76.0);
	vec3 lit = metal.rgb + accent.rgb * (rim * 0.14 + spec * (0.08 + phase_glow * 0.16 * pulse));
	COLOR = vec4(lit * tint.rgb, metal.a * tint.a);
}
