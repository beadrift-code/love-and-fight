shader_type canvas_item;

// The costume atlas uses cool green fabric, with warm leather and brass fittings.
uniform vec4 dye : source_color = vec4(0.25, 0.4, 0.4, 1.0);
uniform sampler2D face_atlas : source_color, filter_linear, repeat_disable;
uniform vec2 face_cell;
varying vec4 light_tint;
void vertex() {
	light_tint = COLOR;
}
void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	float cloth = smoothstep(-0.003, 0.038, ink.g - ink.r) * smoothstep(-0.04, 0.012, ink.g - ink.b);
	float value = dot(ink.rgb, vec3(0.28, 0.54, 0.18));
	vec3 dyed = dye.rgb * (value / 0.31);
	vec3 fabric = mix(ink.rgb, dyed, cloth * 0.95);
	// Continue the neck into the recessed, ink-black opening of the headless garment.
	vec2 cell_uv = fract(UV * vec2(4.0, 2.0));
	float opening = (1.0 - smoothstep(0.018, 0.075, max(ink.r, max(ink.g, ink.b))))
		* (1.0 - smoothstep(0.13, 0.17, abs(cell_uv.x - 0.5)))
		* (1.0 - smoothstep(0.27, 0.32, cell_uv.y));
	float neck_x = clamp(0.5 + (cell_uv.x - 0.5) * 1.55, 0.39, 0.61);
	vec2 sample_uv = (face_cell + vec2(neck_x, 0.875 + 0.025 * sin(cell_uv.y * 25.0))) / vec2(4.0, 2.0);
	vec3 skin = texture(face_atlas, sample_uv).rgb;
	float collar_shadow = mix(0.87, 0.48, smoothstep(0.06, 0.27, cell_uv.y));
	COLOR = vec4(mix(fabric, skin * collar_shadow, opening), ink.a) * light_tint;
}
