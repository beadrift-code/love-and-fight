shader_type canvas_item;
uniform bool obscured = false;
uniform bool examining = false;
uniform bool depressed = false;
uniform vec2 lens_uv = vec2(0.5);
uniform vec2 art_size = vec2(100.0);
uniform vec2 mark_0;
uniform vec2 mark_1;
uniform vec2 mark_2;
void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	if (obscured) {
		vec2 coarse_grid = max(vec2(2.0), floor(art_size/3.0));
		vec2 cell = floor(UV * coarse_grid);
		vec4 coarse = texture(TEXTURE, (cell + 0.5) / coarse_grid);
		float grain = fract(sin(dot(cell, vec2(12.7, 43.1))) * 6358.5);
		vec3 dust = mix(vec3(.16,.13,.13),vec3(.82,.67,.48),dot(coarse.rgb,vec3(.30,.55,.15))*.82 + grain*.16);
		texel = vec4(dust,coarse.a);
		float glint = min(length((UV-mark_0)*art_size),min(length((UV-mark_1)*art_size),length((UV-mark_2)*art_size)));
		if (examining && glint < 1.8) { texel = vec4(.76,.68,.48,1.0); }
		float distance_px = length((UV-lens_uv)*art_size);
		float radius = depressed ? 20.0 : 24.0;
		if (examining && distance_px < radius) {
			vec2 uv = clamp(lens_uv+(UV-lens_uv)/1.55,vec2(0.0),vec2(.999));
			vec2 grid = max(vec2(5.0),floor(art_size/1.5));
			vec2 centre = (floor(uv*grid)+.5)/grid;
			vec2 spread = .48/grid;
			vec4 zoom = .25 * (texture(TEXTURE,centre+spread) + texture(TEXTURE,centre-spread)
				+ texture(TEXTURE,centre+vec2(spread.x,-spread.y)) + texture(TEXTURE,centre+vec2(-spread.x,spread.y)));
			vec3 haze = mix(vec3(dot(zoom.rgb,vec3(.30,.55,.15))),zoom.rgb,.74);
			texel = vec4(mix(vec3(.23,.23,.21),haze,zoom.a*.95),1.0);
			if (glint < 1.8) { texel.rgb = mix(texel.rgb,vec3(.8,.70,.49),.64); }
			if (distance_px > radius - 2.0) { texel = vec4(.88,.73,.44,1.0); }
		}
	}
	COLOR = texel;
}
