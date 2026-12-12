shader_type canvas_item;
render_mode unshaded, blend_add;
// Local to the arena interior. Light shafts meet a low layer of drifting dust.
uniform vec4 tint : source_color;
uniform vec2 focus = vec2(.5);
uniform vec2 extent;
uniform float charge;
uniform float presence;
uniform float stage;
uniform float clock;
void fragment(){
	vec2 p = floor(UV * extent);
	vec2 uv = p / extent;
	float t = clock;
	float d = length((uv-focus)*extent/vec2(174.,124.));
	float source = exp(-d*d*1.45)*presence;
	float x = p.x + p.y * (.26+sin(t*.39)*.044) + 9.*sin(t*.43);
	float wave = .49 + .25*sin(x*.042+t*.45)+.22*cos(x*.103-t*.31)+.04*sin(x*.28);
	float shafts = pow(max(wave,0.),3.)*(1.-smoothstep(.05,1.,uv.y));
	float low = .88 + .026*sin(p.x*.028+t)+.034*cos(p.x*.015-t*.62);
	float mist = smoothstep(low-.32,low+.07,uv.y) * (.65+.25*sin(x*.032+t*.34));
	float strength = .035 + shafts*.27 + .19*mist + source*(.23+.25*charge+.065*stage);
	vec3 hue = mix(tint.rgb,vec3(.4,.6,.94),smoothstep(.33,.98,uv.y)*.25);
	COLOR = vec4(hue*strength + source*charge*.055,1.);
}
