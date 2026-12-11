shader_type canvas_item;

uniform float exposure = 1.0;
uniform float contrast = 1.0;
uniform float saturation = 1.0;
uniform float pivot = 0.18;
uniform float upper_edge = 0.0;
uniform float side_edge = 0.0;

void fragment() {
	vec3 rgb = COLOR.rgb;
	float value = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
	rgb = mix(vec3(value), rgb, saturation);
	rgb = (rgb - vec3(pivot)) * contrast + vec3(pivot);

	// Highlight interior edge pixels while preserving the silhouette and opacity.
	if (upper_edge > 0.0) {
		float above = texture(TEXTURE, UV - vec2(0.0, TEXTURE_PIXEL_SIZE.y)).a;
		float cloth = smoothstep(0.035, 0.16, value) * (1.0 - smoothstep(0.62, 0.9, value));
		float edge = upper_edge * (1.0 - above);
		if (side_edge > 0.0) {
			float left = texture(TEXTURE, UV - vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a;
			float right = texture(TEXTURE, UV + vec2(TEXTURE_PIXEL_SIZE.x, 0.0)).a;
			edge = max(edge, side_edge * (1.0 - min(left, right)));
		}
		rgb += vec3(0.81, 0.91, 1.0) * cloth * edge;
	}
	COLOR.rgb = clamp(rgb * exposure, 0.0, 1.0);
}
