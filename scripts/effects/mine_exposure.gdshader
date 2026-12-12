shader_type canvas_item;
render_mode blend_mul, unshaded;

uniform vec3 bounce;
void fragment() {
	// Compress midtones only. Pitch black stays black even behind the camera.
	vec3 light = COLOR.rgb;
	float key = max(light.r, max(light.g,light.b));
	vec3 fill = light + light * (1.0 - light) * 0.68;
	COLOR.rgb = min(vec3(1.0), fill + bounce * key * (1.0 - light) * 0.39);
}
