shader_type canvas_item;
uniform vec3 rim : source_color = vec3(.6,.74,1.0);
void fragment() {
	vec3 ink = COLOR.rgb;
	float v = max(ink.r, max(ink.g,ink.b));
	// Keep the heavy ink outline, light the upper planes and the facing edge.
	float top = texture(TEXTURE, UV - vec2(0.0,2.0)*TEXTURE_PIXEL_SIZE).a;
	float face = texture(TEXTURE, UV + vec2(2.0,0.0)*TEXTURE_PIXEL_SIZE).a;
	float edge = max(1.0-top, (1.0-face)*.46);
	float cloth = smoothstep(.09,.32,v);
	COLOR.rgb = ink * (0.93 + .28*cloth) + rim*(.10*cloth + .33*edge);
}
