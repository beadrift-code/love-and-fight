shader_type canvas_item;
render_mode unshaded;
uniform float clock;
float hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(.1031,.11369,.13787));
	v += dot(v, v.yzx + 19.19);
	return fract((v.x + v.y) * v.z);
}
float level(vec4 s){return max(s.r,s.g);}
void fragment(){
	vec2 grid = UV/TEXTURE_PIXEL_SIZE;
	vec2 c = (floor(grid)+.5)*TEXTURE_PIXEL_SIZE;
	vec2 p = floor(grid*16.);
	vec2 f = mod(p,16.);
	vec2 dx = vec2(TEXTURE_PIXEL_SIZE.x,0.);
	vec2 dy = vec2(0.,TEXTURE_PIXEL_SIZE.y);
	vec4 a = texture(TEXTURE,c);
	vec4 col = vec4(0.);
	float time = floor(clock*20.)*.05;
	if (a.a>.5){
		// Fine mineral cracks on the exposed side of the last layer of rock.
		vec4 l = texture(TEXTURE,c-dx);
		vec4 r = texture(TEXTURE,c+dx);
		vec4 u = texture(TEXTURE,c-dy);
		vec4 b = texture(TEXTURE,c+dy);
		vec2 seep = max(max(l.rg*(1.-r.a),r.rg*(1.-l.a)),u.rg*(1.-b.a));
		if(max(seep.x,seep.y)>.12){
			float k = hash(floor(grid));
			float vein = floor(7.+4.*sin(f.y*.36+k*8.)+2.*sin(f.y*1.16));
			float heat = step(seep.x,seep.y);
			float shine = .66+.32*sin(time*3.-f.y*.4+k*7.);
			float d = abs(f.x-vein);
			vec3 tint = mix(vec3(.13,.84,1.),vec3(1.,.32,.035),heat);
			col = vec4(tint,shine*(1.-smoothstep(.0,2.8,d))*step(2.,f.y));
			if(d<1. && shine>.78) col=vec4(mix(tint,vec3(1.,.97,.63),.55),.94);
		}
	} else if (level(a)>.0 || a.b>.0){
		vec4 up = texture(TEXTURE,c-dy);
		vec4 dn = texture(TEXTURE,c+dy);
		bool hot = a.g>a.r || (a.b>.5 && level(a)==0.);
		float volume = level(a);
		float film = fract(a.b*2.);
		bool stream = a.b>.0 && dn.a<.5 && (dn.b>.0 || level(dn)<.94);
		float t = time*(hot?.58:1.);
		float wave = sin(p.x*.26+t*3.)*.67 + sin(p.x*.61-t*2.)*.36;
		float surface = floor((1.-volume)*16.);
		if(volume>.18 && volume<.93) surface+=round(wave);
		float h = f.y-surface;
		if(level(up)>.0 && volume>.98) h+=16.;
		float phase = p.y-floor(t*64.);
		float grit = hash(floor(vec2(p.x*.5,phase*.12)));
		if(stream){
			// Taper water and hot strands into the adjacent cell.
			film = mix(film,fract(dn.b*2.),f.y*.05*step(.01,dn.b));
			float d = abs(f.x-7.5-round(sin(phase*.27)));
			float w = 1.4+sqrt(film)*5.7;
			if(d<=w){
				vec3 tint = hot?mix(vec3(1.,.23,.024),vec3(1.,.9,.32),grit):mix(vec3(.09,.60,.86),vec3(.72,1.,1.),grit);
				col = vec4(tint,d>w-1.? .96:.73);
			}
		} else if (h>=0. && volume>.0){
			float fleck = hash(floor(p*vec2(.33,.5)));
			float band = sin(p.y*.59+sin(p.x*.23-t)*1.8+t*2.);
			if(hot){
				float crust = sin(p.x*.32+sin(p.y*.56+t)+t*2.)+band+fleck*.68;
				vec3 base = mix(vec3(.58,.061,.047),vec3(1.,.31,.016),step(-.48,crust));
				if(crust>1.15) base = vec3(1.,.61,.06);
				if(crust<-.92) base = vec3(.35,.047,.071);
				if(h<3.) base = vec3(1.,.67,.07);
				if(h<1. || (crust>1.84 && fleck>.7)) base = vec3(1.,.96,.58);
				col = vec4(base,h<2.?.97:.76);
			} else {
				float refract = sin(p.x*.53+t+band)+sin(p.y*.54-t*1.6+sin(.34*p.x));
				vec3 tint = mix(vec3(.025,.16,.38),vec3(.02,.54,.69),clamp(.42+.12*refract+.18*band,0.,1.));
				if(refract>1.64) tint+=vec3(.08,.2,.22);
				if(h<3.) tint = vec3(.04,.67,.83);
				if(h<1.) tint = vec3(.60,.98,1.);
				if(h<5. && band>.8 && fleck>.63) tint=vec3(.85,1.,1.);
				col = vec4(tint,h<1.?.97:(h<3.?.73:.48));
			}
		}
	}
	COLOR=col;
}
