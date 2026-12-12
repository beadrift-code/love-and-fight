shader_type canvas_item;

// Keep the three coloured coin glyphs legible on vellum, independent of dark ink.
void fragment() {
	if (textureSize(TEXTURE, 0) == ivec2(37, 12)) {
		COLOR.rgb = texture(TEXTURE, UV).rgb;
	}
}
