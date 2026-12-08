shader_type canvas_item;
render_mode unshaded;

// Only the painted highlights catch light above the cave's multiplicative lightmap.
uniform vec4 glint : source_color = vec4(1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.65;

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	float light = max(ink.r, max(ink.g, ink.b));
	float mask = smoothstep(0.38, 0.86, light);
	COLOR = vec4(mix(ink.rgb, glint.rgb, 0.28), ink.a * mask * strength);
}
