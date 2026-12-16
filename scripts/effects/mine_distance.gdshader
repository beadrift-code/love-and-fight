shader_type canvas_item;
render_mode unshaded, blend_add;

// Unexplored rock has a faint world-locked grain. Never composite a panorama
// above the terrain or sample the real tile IDs (which would give away rooms).
uniform float eye_depth;
uniform vec2 transitions;
uniform sampler2D sight : filter_linear, repeat_disable;
uniform vec2 sight_origin;
uniform sampler2D illumination : filter_linear, repeat_disable;
uniform sampler2D fluids : filter_linear, repeat_disable;
uniform float surface;
varying vec2 world;

void vertex() { world = VERTEX; }

float grain(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(.1031,.1030,.0973));
	p += dot(p,p.yzx + 33.33);
	return fract((p.x+p.y)*p.z);
}

// Seed changes the outcrop, never the actual contents of a sealed chamber.
uniform float offset;

float field(vec2 p) {
	vec2 id = floor(p);
	vec2 t = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(grain(id),grain(id+vec2(1.,0.)),t.x),
		mix(grain(id+vec2(0.,1.)),grain(id+1.),t.x),t.y);
}

// Water-worn shale. Beds fold together, then split into shorter shelves
// of different thickness. Only a few broken lips catch the green patina.
vec3 shale(vec2 p, float warp, float chips, float grit) {
	float joint = field(p/vec2(39.,62.));
	float y = p.y + 33.*warp + 12.*joint + 1.6*chips;
	// Occasional offsets interrupt long continuous bands.
	float fault = (p.x-.32*p.y+14.*joint+chips)/114.;
	y += floor(fault)*5.;
	float lamina = y*.125 + 1.6*field(vec2(p.x*.009,y*.034));
	float bed = floor(lamina);
	float phase = fract(lamina);
	float size = 21.+51.*grain(vec2(bed,3.));
	float cut = (p.x+.54*y)/size+grain(vec2(bed,21.));
	float block = grain(vec2(floor(cut),bed));
	float lip = (1.-smoothstep(.04,.27,phase))*(.35+chips)*smoothstep(.18,.71,block);
	float mass = .42+.36*block+.24*grain(vec2(1.,bed))+.18*chips;
	mass *= .61+.39*smoothstep(.0,.048,fract(fault));
	float lens = .67*floor(4.*smoothstep(.62,.97,joint+.11*chips))*.25;
	mass = mix(mass,.47+.50*floor(chips*4.)*.25+.23*grit,lens);
	mass *= .64+.36*smoothstep(0.,.09,fract(cut));
	mass *= 1.-.38*smoothstep(.63,.96,phase);
	vec3 ink = mix(vec3(.037,.052,.081),vec3(.039,.093,.084),smoothstep(.34,.86,warp+.34*lens));
	return ink*mass + vec3(.034,.049,.049)*lip*(.7+.5*grit)*(1.-lens)+vec3(.030,.038,.022)*lens*chips;
}

// Pressure fractures in violet limestone. Intergrown nodules have shaded
// cores and thin, discontinuous blue mineral rims on their upper facets.
vec3 limestone(vec2 p, float warp, float chips, float grit) {
	vec2 v = vec2(p.x-.44*p.y,p.y+.29*p.x);
	v += floor(vec2(32.*warp,24.*field(p*.019))+vec2(2.*chips,grit));
	v /= vec2(26.,20.);
	vec2 base = floor(v);
	float near_d = 5.;
	float next_d = 5.;
	float type = 0.;
	vec2 normal = vec2(0.);
	for (int j=-1;j<=1;j++) {
		for (int i=-1;i<=1;i++) {
			vec2 id = base+vec2(float(i),float(j));
			vec2 d = v-id-.13-.74*vec2(grain(id),grain(id+15.));
			float r = dot(d,d);
			if (r<near_d) {
				next_d = near_d;
				near_d = r;
				normal = d;
				type = grain(id-12.);
			} else { next_d = min(next_d,r); }
		}
	}
	float gap = next_d-near_d;
	float lip = (1.-smoothstep(.03,.19,gap))*clamp(.26-normal.y-.53*normal.x,0.,1.);
	float mass = .44+.36*type+.24*chips-.35*normal.y+.29*warp;
	mass *= .48+.52*smoothstep(.0,.11,gap);
	float vein = smoothstep(.55,.92,type)*smoothstep(.27,.81,chips)*lip;
	return mix(vec3(.054,.044,.090),vec3(.081,.057,.11),warp)*mass+
		vec3(.045,.039,.062)*lip+vec3(.017,.067,.083)*vein;
}

// Tilted basalt columns interrupted by transverse breaks and rust seams.
// The seams are pigment, so they cannot be mistaken for exposed magma.
vec3 basalt(vec2 p, float warp, float chips, float grit) {
	float fault = field(p/vec2(53.,33.));
	float x = p.x+.27*p.y+40.*warp+5.*field(p/vec2(24.,58.))+chips;
	x += 6.*floor(fault*2.3);
	float split = x*.067+1.15*field(vec2(x*.031,p.y*.006));
	float id = floor(split);
	float u = fract(split);
	float pitch = 25.+grain(vec2(id,51.))*47.;
	float z = (p.y-.38*p.x+1.4*chips+5.*abs(u-.42))/pitch+grain(vec2(id,23.));
	float face = grain(vec2(id,floor(z)));
	float side = smoothstep(.11,.21,u)-smoothstep(.49,.58,u);
	float breakage = 1.-smoothstep(.01,.13,fract(z));
	float ridge = 1.-smoothstep(.03,.17,u);
	float iron = smoothstep(.46,.8,face)*smoothstep(.4,.86,chips);
	float seam = floor(4.*smoothstep(.60,.82,fault)*smoothstep(.48,.89,chips))*.25;
	float mass = .36+.35*face+.16*chips+.22*side+.22*breakage;
	mass *= .54+.46*smoothstep(.02,.11,u);
	mass *= 1.-.38*smoothstep(.85,.98,fract(z));
	return mix(vec3(.066,.042,.076),vec3(.116,.049,.042),warp)*mass
		+vec3(.095,.034,.016)*((ridge+.42*breakage)*iron+seam*.66)*(.76+.4*grit);
}

void fragment() {
	vec2 p = floor(world);
	vec2 local = p/16.-sight_origin;
	vec2 size = vec2(textureSize(sight,0));
	vec3 mask = texture(sight,local/size).rgb;
	vec2 q = floor(p*.5)+vec2(offset,0.);
	float warp = field(q/vec2(109.,84.));
	float chips = field(q/vec2(5.,3.));
	float grit = grain(q);
	float depth = p.y+64.*(warp-.5)+12.*(chips-.5);
	float mid = smoothstep(transitions.x-94.,transitions.x+94.,depth);
	float low = smoothstep(transitions.y-102.,transitions.y+102.,depth);
	vec3 stone = vec3(0.);
	if (mid<1.) { stone += shale(q,warp,chips,grit)*(1.-mid); }
	if (mid>0. && low<1.) { stone += limestone(q,warp,chips,grit)*(mid-low); }
	if (low>0.) { stone += basalt(q,warp,chips,grit)*low; }
	float mass = field(q/vec2(65.,43.)+19.);
	stone *= (.54+.58*mass+.16*grit);
	// Let visible faces take over gradually. Never reveal hidden material IDs.
	stone *= 1.-smoothstep(.01,.84,mask.b);
	// Reflections are limited to exposed cells and the first rock face.
	// The diffuse light map is the incident light. Water cannot create it.
	vec3 glow = vec3(0.);
	float front = texture(sight,(floor(local)+.5)/size).r;
	if (front>.01) {
		vec2 texel = 1./vec2(textureSize(fluids,0));
		vec2 uv = (p+.5)/16.*texel;
		vec3 incident = texture(illumination,uv).rgb;
		float lum = dot(incident,vec3(.29,.59,.12));
		float warm = smoothstep(.12,.61,incident.r-incident.b);
		float pulse = .93+.05*sin(TIME*5.3+p.x*.03)+.02*sin(TIME*13.);
		float rim = .52+.48*mask.g;
		glow += vec3(.15,.055,.009)*warm*incident.r*rim*pulse;
		vec2 below = texture(fluids,uv+vec2(0.,1.1)*texel).rg*texture(sight,(local+vec2(0.,1.1))/size).r;
		vec2 next = texture(fluids,uv+vec2(0.,2.1)*texel).rg*texture(sight,(local+vec2(0.,2.1))/size).r;
		float caustic = sin(p.x*.29+TIME*2.)+sin(p.y*.21+sin(p.x*.12+TIME*1.8));
		float water = below.r+.48*next.r;
		glow += vec3(.042,.16,.22)*water*lum*(.48+.48*smoothstep(.38,1.7,caustic));
		glow += vec3(.117,.046,.005)*(below.g+.53*next.g)*warm*pulse;
		glow *= mask.r;
	}
	float buried = smoothstep(6.,12.,eye_depth-7.);
	float cover = mix(smoothstep(surface,surface+20.,p.y),1.,buried);
	COLOR = vec4(stone+glow,cover);
}
