shader_type canvas_item;

// The costume atlas uses cool green fabric, with warm leather and brass fittings.
uniform vec4 dye : source_color = vec4(0.25, 0.4, 0.4, 1.0);
uniform vec2 collar_socket;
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
	// The dark recess is the lining under the painted neck and collar.
	vec2 cell_uv = fract(UV * vec2(4.0, 2.0));
	vec2 offset = cell_uv - collar_socket;
	float opening = (1.0 - smoothstep(0.024, 0.088, max(ink.r, max(ink.g, ink.b))))
		* (1.0 - smoothstep(0.12, 0.18, abs(offset.x)))
		* (1.0 - smoothstep(0.08, 0.17, offset.y));
	// Use the stitched shirt in the first coat as an underlayer, inside the atlas opening only.
	vec2 lining_uv = (vec2(128.0, 91.0) + clamp(offset, vec2(-0.18), vec2(0.18)) * 235.0) * TEXTURE_PIXEL_SIZE;
	vec3 cloth_sample = texture(TEXTURE, lining_uv).rgb;
	float shade = mix(0.48, 0.22, smoothstep(-0.025, 0.12, offset.y));
	vec3 lining = cloth_sample * shade * (vec3(0.64) + dye.rgb);
	COLOR = vec4(mix(fabric, lining, opening), ink.a) * light_tint;
}
