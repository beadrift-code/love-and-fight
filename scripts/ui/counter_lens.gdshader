shader_type canvas_item;
uniform bool obscured = false;
uniform bool examining = false;
uniform vec2 lens_uv = vec2(0.5);
uniform vec2 art_size = vec2(100.0);
uniform vec2 mark_0;
uniform vec2 mark_1;
uniform vec2 mark_2;
void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	if (obscured) {
		vec2 cell = floor(UV * 14.0);
		vec4 coarse = texture(TEXTURE, (cell + 0.5) / 14.0);
		float grain = fract(sin(dot(cell, vec2(12.7, 43.1))) * 6358.5);
		vec3 dust = mix(vec3(.19,.16,.16),vec3(.48,.40,.31),dot(coarse.rgb,vec3(.30,.55,.15))*.55 + grain*.28);
		texel = vec4(dust,coarse.a);
		float glint = min(length((UV-mark_0)*art_size),min(length((UV-mark_1)*art_size),length((UV-mark_2)*art_size)));
		if (examining && glint < 1.8) { texel = vec4(.76,.68,.48,1.0); }
		float distance_px = length((UV-lens_uv)*art_size);
		if (examining && distance_px < 19.0) {
			vec4 zoom = texture(TEXTURE,lens_uv+(UV-lens_uv)/1.75);
			texel = vec4(mix(vec3(.22,.24,.23),zoom.rgb,zoom.a),1.0);
			if (distance_px > 17.0) { texel = vec4(.88,.73,.44,1.0); }
		}
	}
	COLOR = texel;
}
