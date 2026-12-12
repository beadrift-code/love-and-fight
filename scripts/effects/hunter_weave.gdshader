shader_type canvas_item;
// A one-pixel bevel inside each opaque island. Clip samples at each atlas boundary.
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
	float pattern = mod(ip.x+2.0*ip.y,4.0);
	float fibre = mix(.93,1.05,step(1.0,pattern));
	float edge = (1.0-above.a)*.10+(1.0-left.a)*.05;
	float shade = (1.0-below.a)*.14;
	vec3 rgb = COLOR.rgb * (mix(fibre,1.0,metal)-shade);
	rgb += highlight.rgb * (edge + bevel*mix(.11,.26,metal));
	if (grade>=5.0) {
		float stripe = mod(p.x + p.y*.58 - TIME*38., 96.);
		float foil = (1.-smoothstep(.3,3.7,abs(stripe-4.)))*smoothstep(.14,.58,value);
		vec3 hue = grade>=6. ? vec3(1.,.22,.39) : vec3(1.,.71,.22);
		rgb += hue*(edge*2.+foil*.68)+vec3(1.,.9,.65)*foil*.25;
	}
	COLOR.rgb = rgb;
}
