shader_type canvas_item;
// Keep the dark silhouette intact. Only a lit metal facet catches the travelling glint.
uniform float grade = 0.;
uniform float metal : hint_range(0,1) = 0.0;
uniform vec4 highlight : source_color = vec4(1.0);
uniform vec2 cell_size = vec2(40.0,48.0);
void fragment() {
	vec2 ip = floor(UV / TEXTURE_PIXEL_SIZE);
	vec2 p = mod(ip, cell_size);
	vec2 dx = vec2(TEXTURE_PIXEL_SIZE.x,0.0);
	vec2 dy = vec2(0.0,TEXTURE_PIXEL_SIZE.y);
	vec4 above = texture(TEXTURE,UV-dy) * step(1.0,p.y);
	vec4 left = texture(TEXTURE,UV-dx) * step(1.0,p.x);
	vec4 below = texture(TEXTURE,UV+dy) * step(p.y,cell_size.y-2.0);
	vec3 luma = vec3(.26,.57,.17);
	float value = dot(texture(TEXTURE,UV).rgb,luma);
	float cut = smoothstep(.025,.19,value-dot(above.rgb,luma));
	float lip = smoothstep(.02,.18,value-dot(left.rgb,luma));
	float bevel = max(cut,lip*.58) * smoothstep(.11,.34,value);
	float edge = max(1.0-above.a,1.0-left.a);
	float shade = (1.0-below.a)*.08;
	float surface = smoothstep(.15,.46,value);
	vec3 rgb = COLOR.rgb * (1.0-shade);
	rgb += highlight.rgb * surface * (.045*edge + bevel*mix(.035,.10,metal));
	if (grade>=5.0) {
		float stripe = mod(p.x + p.y*.58 - TIME*31., 136.);
		float foil = 1.-smoothstep(.3,2.6,abs(stripe-4.));
		float facet = max(bevel,.4*edge) * surface;
		rgb += highlight.rgb * foil * facet * mix(.08,.38,metal);
	}
	COLOR.rgb = rgb;
}
