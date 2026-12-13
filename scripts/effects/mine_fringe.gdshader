shader_type canvas_item;
render_mode unshaded;

uniform vec2 center;
uniform vec2 half_view;
uniform vec2 hero;
uniform float surface;
varying vec2 world;

void vertex(){
	world = VERTEX;
}

void fragment(){
	vec2 p = floor(world);
	vec2 view = p-floor(center);
	vec2 edge = abs(view)/half_view;
	float margin = max(edge.x,edge.y);
	// Leave all of the central action unobstructed, including a player at a camera stop.
	float fade = smoothstep(.73,1.,margin) * smoothstep(88.,205.,distance(hero,p)) * smoothstep(surface+50.,surface+160.,p.y);
	vec2 cliff = view+floor(center*1.15);
	float chip = floor(fract(sin(floor(cliff.x/18.)*36.52)*249.)*44.);
	float point = max(0.,1.-abs(mod(cliff.x,18.)-9.)/9.);
	float tip = floor((19.+chip)*(point*.84+.16));
	float tooth = float(half_view.y+view.y<tip);
	float vine_x = abs(mod(cliff.x + floor(4.*sin(cliff.y*.047)),171.)-85.);
	float leaf = abs(mod(cliff.y,27.)-13.);
	float vine = float(vine_x<1.5 || (vine_x<6. && abs(leaf-vine_x)<2.));
	COLOR = vec4(vec3(.032,.039,.064),fade*max(tooth*.84,vine*.52));
}
