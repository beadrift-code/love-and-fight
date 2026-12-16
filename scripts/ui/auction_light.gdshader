shader_type canvas_item;
render_mode unshaded;

// One object-space pass. No framebuffer copies or full-screen post effects.
// Room features use a 402x322 grid, the plate uses the actual displayed pixels.
uniform float seconds;
uniform float call_glow;
uniform float sale;
// Warm backlight, closing skylight and a short red reflection on withdrawal.
uniform vec3 mood;
uniform float entered = -1.0;
uniform bool has_lot;
uniform sampler2D plate : source_color, filter_nearest, repeat_disable;
uniform vec2 grid = vec2(402.0,322.0);
uniform vec2 art_size = vec2(98.0,96.0);

float pool(vec2 d,vec2 radii) {
	d /= radii;
	return exp(-dot(d,d));
}

vec4 sample_lot(vec2 uv) {
	if (any(lessThan(uv,vec2(0.0))) || any(greaterThanEqual(uv,vec2(1.0)))) {
		return vec4(0.0);
	}
	return textureLod(plate,uv,0.0);
}

void fragment() {
	vec2 xy = floor(UV*grid)+0.5;
	vec2 p = floor(xy/grid*vec2(402.0,322.0))+0.5;
	float t = seconds;
	vec3 wall = texture(TEXTURE,UV).rgb;
	vec2 side = vec2(201.0-abs(p.x-201.0),p.y);
	float phase = step(201.0,p.x)*2.67;
	float wax = 0.97+0.059*sin(5.5*t+phase)+0.033*sin(t*9.3+phase*1.62);
	vec2 sconce = side-vec2(47.0,110.0);
	vec2 chandelier = side-vec2(81.0,43.0);
	float fire = (pool(sconce,vec2(27.0,41.0))+pool(chandelier,vec2(38.0,28.0)))*wax;
	float edge = smoothstep(0.0,103.0,side.x);
	vec3 amber = vec3(1.0,0.49,0.16);
	vec3 sun = vec3(1.0,0.842,0.589);
	vec3 c = wall*(vec3(.43,.54,.77)+.19*edge+.79*fire*vec3(1.0,.86,.66));
	c += amber*(.156*fire+.37*pool(sconce,vec2(7.0,12.0))*wax+.12*pool(chandelier,vec2(24.0,6.0))*wax);

	// A tall divided skylight. The penumbra widens down the shaft. Light
	// behind the cornice is occluded, with a narrow rim along the masonry.
	float depth = clamp(p.y/194.0,0.0,1.0);
	float u = (p.x-mix(169.0,201.0,depth))/mix(30.0,84.0,depth);
	float penumbra = .063+.24*depth;
	float beam = 1.0-smoothstep(.62,1.0+penumbra,abs(u));
	float bars = smoothstep(.012,.075+penumbra,abs(abs(u+.07)-.327));
	float shafts = beam*(.48+.52*bars)*(.96+.04*cos(u*42.0+.28*sin(.48*t)));
	float light = .95+.035*sin(t*.71)+call_glow*.23+sale*.48;
	float arc = length(p-vec2(201.0,107.0));
	float arch = smoothstep(80.0,83.0,arc)*(1.0-smoothstep(89.0,92.0,arc))*(1.0-step(108.0,p.y));
	float mist = shafts*(.42-.257*depth)*(1.0-smoothstep(181.0,204.0,p.y));
	float halo = pool(p-vec2(201.0,149.0),vec2(83.0,77.0));
	float cloth = pool(p-vec2(201.0,194.0),vec2(43.0,5.0));
	float stairs = pool(p-vec2(201.0,249.0),vec2(103.0,19.0));
	c += sun*light*(mist*(1.0-.73*arch)+.131*halo+.20*cloth+.113*stairs);
	c += wall*sun*light*(.65*arch*beam+.64*cloth+.52*stairs);
	c *= 1.0-.53*smoothstep(202.0,320.0,p.y);

	if (mood.x>0.0) {
		vec2 axis = p-vec2(201.,143.);
		float rays = pow(abs(cos(atan(axis.y,axis.x)*12.+seconds*.6)),6.);
		c += mood.x*(sun*halo*(.16+.31*rays)+amber*(fire*.29+stairs*.31+cloth*.68));
	}
	c = mix(c,c*vec3(.32,.46,.7),mood.y);
	c += mood.z*vec3(.47,.04,.015)*(fire+cloth+halo*.47);
	if (has_lot) {
		float lift = floor(6.0*pow(1.0-clamp((t-entered)/.18,0.0,1.0),3.0)+.5);
		vec2 foot = vec2(grid.x*.5,round(grid.y*195.0/322.0));
		vec2 delta = xy-foot;
		vec2 st = (delta+vec2(floor(art_size.x*.5),art_size.y+lift))/art_size;
		if (abs(delta.y)<7.0) {
			// Project the actual silhouette across the top of the velvet.
			vec2 projected = vec2((delta.x-5.0*delta.y)/art_size.x+.5,1.0-delta.y*.22);
			float shade = sample_lot(projected).a*smoothstep(-.5,.6,delta.y)*.43;
			float contact = pool(delta,vec2(.31*art_size.x,1.98));
			c *= 1.0-min(.86,(shade+.78*contact)*(1.0-.08*lift));
		}
		vec4 item = sample_lot(st);
		if (item.a>0.0) {
			vec2 px = 1.0/art_size;
			vec4 above = sample_lot(st-px);
			vec4 below = sample_lot(st+px);
			float luma = dot(item.rgb,vec3(.299,.587,.114));
			float rim = 1.0-above.a;
			float bevel = max(0.0,luma-dot(above.rgb,vec3(.299,.587,.114)))*above.a;
			float sheen = smoothstep(.36,.90,luma)*(.11+sale*.24+call_glow*.12);
			vec3 lit = item.rgb*mix(vec3(1.17,1.12,1.04),vec3(.92,.91,.99),st.y);
			lit += sun*light*((.235*rim+.24*bevel)*(1.0-.77*st.y)+sheen);
			lit += amber*(1.0-below.a)*st.y*.156;
			lit = mix(lit,vec3(luma)*vec3(.64,.71,.81),mood.y);
			lit += mood.x*sun*(rim*.36+bevel*.25);
			c = mix(c,lit,item.a);
		}
	}
	COLOR = vec4(floor(c*96.0+.5)/96.0,1.0);
}
