shader_type canvas_item;
render_mode unshaded;

// A repeating wall is still visible in relief. The vista moves more slowly
// than the walls, independently of zoom. The mine lightmap is applied later.
uniform sampler2D skyline : source_color, filter_linear, repeat_disable;
uniform vec2 drift;
uniform float layer;
uniform vec3 tint : source_color = vec3(1.0);

void fragment() {
	vec2 view = (SCREEN_UV - 0.5) * vec2(0.75,0.84) + 0.5 + drift;
	float level = floor(layer);
	vec3 a = texture(skyline, vec2(view.x, (view.y + level) / 3.0)).rgb;
	if (fract(layer) > 0.0) {
		vec3 b = texture(skyline, vec2(view.x, (view.y + level + 1.0) / 3.0)).rgb;
		a = mix(a, b, fract(layer));
	}
	vec3 wall = COLOR.rgb;
	COLOR.rgb = wall * 0.44 + (a * 0.82 + vec3(0.045,0.036,0.08)) * tint;
}
