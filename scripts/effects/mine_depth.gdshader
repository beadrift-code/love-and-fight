shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/effects/mine_openings.gdshaderinc"

// Natural rock all the way to the deepest background. Draw behind the
// playable terrain so no shaft, pollen or reflection can cover the hunter.
uniform sampler2D caverns : source_color, filter_nearest, repeat_disable;
uniform vec2 center;
uniform vec2 drift;
uniform bool reverse;
uniform vec2 transitions;
uniform float surface;
varying vec2 world;
void vertex() { world = VERTEX; }

float hash2(vec2 p) {
	vec3 q = fract(p.xyx*vec3(.1031,.103,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

vec3 panorama(vec2 pixel,float row){
	vec2 uv = clamp(floor(pixel),vec2(2.),vec2(1021.,509.))+.5;
	return texture(caverns,(uv+vec2(0.,row*512.))/vec2(1024.,1536.)).rgb;
}

void fragment(){
	vec2 p = floor(world);
	vec2 view = p-floor(center);
	float hall = gallery(p/16.);
	float mid = smoothstep(transitions.x-132.,transitions.x+132.,p.y);
	float low = smoothstep(transitions.y-144.,transitions.y+144.,p.y);
	float grove = mid-low;
	vec2 far = floor(view*vec2(1.04,.90)+vec2(512.+108.*low,342.+58.*low-47.*grove)+floor((center-vec2(1280.,1440.))*vec2(.104,.018)));
	far += drift;
	if (reverse) { far.x = 1023.-far.x; }
	// The deep shafts extend beyond the plate. Fade out before the edge
	// so no stretched columns of pixels appear when looking down a drop.
	vec2 border = min(far,vec2(1023.,511.)-far);
	float recess = 1.-smoothstep(3.,61.,min(border.x,border.y));
	vec3 ink = panorama(far,0.);
	if (mid>0.) { ink = mix(ink,panorama(far,1.),mid); }
	if (low>0.) { ink = mix(ink,panorama(far,2.),low); }
	vec3 mist = mix(mix(vec3(.06,.22,.24),vec3(.21,.13,.34),mid),vec3(.31,.085,.10),low);

	// Reflect the flow only within the painted water and lava, never on cliffs.
	float water = smoothstep(.13,.41,ink.g-ink.r)*smoothstep(.63,.92,ink.b)*(1.-mid);
	float magma = smoothstep(.50,.92,ink.r)*smoothstep(.12,.58,ink.g)*low;
	float flow = fract((far.y-floor(TIME*mix(62.,16.,low))+floor(far.x/2.)*23.)/47.);
	float glints = step(.88,hash2(vec2(floor(far.x/9.),far.y)+floor(TIME*6.)));
	float glimmer = mix(smoothstep(.87,.99,flow),glints,smoothstep(344.,410.,far.y));
	ink += mix(vec3(.45,.97,1.),vec3(1.,.62,.15),low)*(water+magma)*glimmer*.28;
	ink += vec3(.12,.62,.79)*grove*smoothstep(.42,.95,ink.b)*(.07+.07*sin(TIME*1.4+far.x*.021));

	// Staggered, independently drifting pockets of spores, condensation and ash.
	vec2 layer = view+floor(center*.43);
	vec2 id = floor(layer/vec2(58.,96.));
	float phase = hash2(id);
	float t = fract(TIME*(.10+phase*.21)+phase);
	float travel = mix(t,1.-t,mid);
	vec2 mote = floor(vec2(10.+phase*38.+sin(t*6.28+phase*12.)*8.,travel*94.));
	vec2 delta = abs(mod(layer,vec2(58.,96.))-mote);
	float sparkle = 1.-smoothstep(0.,3.,length(delta));
	vec3 hue = mix(mix(vec3(.69,1.,.65),vec3(.52,.96,1.),mid),vec3(1.,.51,.12),low);
	float haze = .5+.5*sin(p.x*.012+sin(p.y*.03)+TIME*.4);
	ink = mix(ink,mist,.10+.13*haze);
	ink = mix(ink,mist*.34,recess);
	ink *= (.77+.23*hall);
	ink += hue*sparkle*sin(3.14159*t)*.62;
	float depth = smoothstep(surface+12.,surface+108.,p.y);
	COLOR = vec4(ink,depth*mix(.68,1.,hall));
}
