shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform sampler2D paper : filter_nearest, repeat_disable;
uniform vec4 print_rect;
uniform vec3 pigment;
uniform vec2 progress;
uniform float entry_width;
uniform float exit_width;
uniform float gleam;
uniform float blue_light;

void fragment() {
	// The three stacked masks carry the ink and its two diffusion radii.
	vec2 mask_uv = vec2(UV.x,UV.y/3.0);
	float ink = texture(TEXTURE,mask_uv).r;
	float core = texture(TEXTURE,mask_uv+vec2(0.0,1.0/3.0)).r;
	float haze = texture(TEXTURE,mask_uv+vec2(0.0,2.0/3.0)).r;
	vec2 film = print_rect.xy + UV * print_rect.zw;
	vec3 stock = texture(paper,(film - vec2(0.0,80.0))/vec2(1280.0,560.0)).rgb - vec3(0.5);
	float grain = stock.b;
	float fibers = stock.r * 2.02;
	float bend = 0.115 * (UV.y-0.5) + 0.348 * stock.g + 0.093 * fibers;
	float r = clamp((progress.x-entry_width*(0.086+0.81*UV.x+bend))/(1.0-entry_width),0.0,1.0);
	float f = clamp((progress.y-exit_width*(0.085+0.83*UV.x-bend))/(1.0-exit_width),0.0,1.0);
	if (progress.x >= 1.0) { r = 1.0; }
	if (progress.y <= 0.0) { f = 0.0; }
	float laid = smoothstep(0.0,1.0,r);
	float lost = smoothstep(0.0,1.0,f);
	float expose = smoothstep(-0.03,0.91,r+0.13*(core-0.38)+0.085*fibers);
	float lift = smoothstep(0.02,0.96,f+0.15*(0.31-core)+0.10*fibers);
	float crisp = smoothstep(0.0,1.0,r*1.36-0.19) * (1.0-smoothstep(0.0,1.0,f*1.43-0.06));
	float coverage = expose * (1.0-lift) * mix(core*0.79,ink,crisp);
	float kiss = laid*(1.0-laid)*4.0*(1.0-lost);
	float ebb = lost*(1.0-lost)*4.0;
	float shine = (kiss*(0.083+0.21*clamp(ink-core+0.16,0.0,1.0))+0.08*ebb)*ink;
	float reflected = haze*(kiss*gleam+ebb*0.135)+core*0.15*kiss;
	vec3 letters = pigment * coverage * (1.0+0.046*grain+0.042*fibers);
	letters += (reflected+shine)*0.502*vec3(1.0,0.76,blue_light);
	COLOR = vec4(letters,clamp(coverage*1.27,0.0,1.0));
}
