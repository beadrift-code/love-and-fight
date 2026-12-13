shader_type canvas_item;
render_mode unshaded;

// This panel is between the tile backing and the solid terrain. No screen read,
// so actor sprites, map icons and enemy cues never enter the background pass.
uniform sampler2D ruins : source_color, filter_nearest, repeat_disable;
uniform vec2 center;
uniform vec2 transitions;
uniform float surface;
varying vec2 world;

void vertex(){
	world = VERTEX;
}

vec3 horizon(vec2 p, float row) {
	vec2 uv = (clamp(floor(p), vec2(1.0), vec2(1022.0,510.0))+0.5)/vec2(1024.0,1536.0);
	return texture(ruins, uv + vec2(0.0,row/3.0)).rgb;
}

void fragment(){
	vec2 p = floor(world);
	vec2 view = p - floor(center);
	float visibility = smoothstep(surface+24.0,surface+128.0,p.y);
	// Pan across the three original paintings, mixing only at a stratum boundary.
	vec2 far_point = view * 0.50 + vec2(512.0,230.0) + floor((center-vec2(1280.,1440.))*0.025);
	float crypt = smoothstep(transitions.x-128.0,transitions.x+128.0,center.y);
	float abyss = smoothstep(transitions.y-176.0,transitions.y+176.0,center.y);
	vec3 skyline = horizon(far_point,0.0);
	if (crypt>0.0) { skyline = mix(skyline,horizon(far_point,1.0),crypt); }
	if (abyss>0.0) { skyline = mix(skyline,horizon(far_point,2.0),abyss); }
	vec3 fog = mix(mix(vec3(.10,.19,.26),vec3(.19,.15,.29),crypt),vec3(.27,.10,.15),abyss);
	vec3 ink = fog*.22 + skyline*.60;
	// A broken aqueduct with masonry caps, a thin, moving fall and distant spray.
	vec2 col = mod(view + floor(center*.15) + vec2(48.,64.),vec2(232.,312.));
	float edge = min(col.x,232.-col.x);
	float arch = length(vec2(116.-edge,col.y-136.));
	float pier = float(edge < 12. || (col.y<136. && arch>104. && col.y>25.)
		|| (edge<17. && abs(col.y-137.)<5.) || abs(col.y-25.)<4.);
	ink = mix(ink,fog*.36,pier*.49);
	float fall = step(42.,col.x)*step(col.x,51.)*step(30.,col.y);
	float streak = step(.67,fract((col.y-floor(TIME*32.0)+col.x*15.)/37.));
	ink += fog*(.16+.19*streak)*fall*(1.0-smoothstep(92.,232.,col.y));
	// Slack hoist cable, hangers, timber uprights and iron chain links.
	vec2 rig = mod(view + floor(center*.35),vec2(302.,248.));
	float cable = abs(rig.y-70.+floor(pow(abs(rig.x-151.)/29.,2.0)));
	float chain = abs(rig.x-38.);
	float link = abs(mod(rig.y,10.)-5.);
	float timber = float(rig.x<6. || abs(rig.x-12.)<1. || cable<.9
		|| (chain<2.5 && (link>3. || chain>1.)) || (abs(rig.y-44.)<2. && (rig.x<27. || rig.x>292.)));
	ink = mix(ink,fog*.34,timber*.42);
	// Last recess before solid rock. Retain the local wall grain around each opening.
	vec2 bay = mod(view+floor(center*.65)+vec2(162.,156.),vec2(344.,260.));
	float lip = min(min(bay.x,344.-bay.x),min(bay.y,260.-bay.y));
	float window = smoothstep(3.,24.,lip);
	float mist = smoothstep(5.,54.,bay.y)*(1.-smoothstep(54.,122.,bay.y));
	ink += fog*.14*mist;
	COLOR = vec4(ink,visibility*(.25+.49*window));
}
