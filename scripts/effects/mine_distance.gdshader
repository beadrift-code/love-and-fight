shader_type canvas_item;
render_mode unshaded;

// A dim, distant stratum beyond the playable gallery. It contains no
// information about the foreground layout, ore veins or opponents.
uniform sampler2D ruins : source_color, filter_nearest, repeat_disable;
uniform vec2 center;
uniform vec2 hero;
uniform vec2 transitions;
uniform float surface;
varying vec2 world;

void vertex(){ world = VERTEX; }

vec3 cliffs(vec2 p, float stratum) {
	vec2 uv = (floor(clamp(p,vec2(1.),vec2(1022.,510.)))+.5)/vec2(1024.,1536.);
	return texture(ruins,uv+vec2(0.,stratum/3.)).rgb;
}

void fragment(){
	vec2 view = floor(world)-center;
	vec2 offset = (world-hero)*vec2(.78,1.);
	float depth = length(offset);
	float high = smoothstep(surface-75.,surface+35.,world.y);
	float mist = smoothstep(106.,360.,depth)*high;
	vec2 far_point = view*.54 + vec2(512.,240.) + floor((center-vec2(1280.,1440.))*.025);
	float crypt = smoothstep(transitions.x-128.,transitions.x+128.,center.y);
	float abyss = smoothstep(transitions.y-176.,transitions.y+176.,center.y);
	vec3 rock = cliffs(far_point,0.);
	if(crypt>0.) {rock = mix(rock,cliffs(far_point,1.),crypt);}
	if(abyss>0.) {rock = mix(rock,cliffs(far_point,2.),abyss);}
	vec3 shade = mix(vec3(.025,.034,.065),vec3(.06,.021,.045),abyss);
	// Keep the far silhouettes quiet under the cool near-black rock.
	float value = dot(rock,vec3(.25,.57,.18));
	vec3 pigment = mix(rock,vec3(value),.4);
	vec3 fog = shade + pigment*vec3(.22,.22,.23);
	COLOR = vec4(fog,mist*.76);
}
