shader_type canvas_item;
uniform bool obscured = false;
uniform bool examining = false;
uniform float unseal = 0.0;
varying vec4 vertex_tint;
void vertex() { vertex_tint = COLOR; }
uniform vec2 lens_uv = vec2(0.5);
uniform vec2 art_size = vec2(100.0);
uniform float gloss = 0.0;
uniform vec2 evidence_uv;
uniform vec2 opening0 = vec2(-1.0);
uniform vec2 opening1 = vec2(-1.0);
uniform vec2 opening2 = vec2(-1.0);

void fragment() {
	if (obscured) {
		vec2 size = max(art_size,vec2(1.));
		vec2 pixel = floor(UV*size);
		// A common, soft-edged bundle hides the exact silhouette even on
		// slender relics. Sample the actual item for the large mosaic blocks.
		vec2 step_uv = vec2(12.)/size;
		vec2 tile = (floor(UV/step_uv)+0.5)*step_uv;
		vec4 blur = vec4(0.);
		for (int y=-1; y<=1; ++y) {
			for (int x=-1; x<=1; ++x) {
				vec4 tex = texture(TEXTURE,clamp(tile+vec2(float(x),float(y))*step_uv*.67,vec2(.01),vec2(.99)));
				blur += vec4(tex.rgb*tex.a,tex.a)/9.;
			}
		}
		vec2 d = (tile-.5)*vec2(2.12,mix(2.67,2.03,smoothstep(.92,1.15,size.y/size.x)));
		float grain = fract(sin(dot(tile,vec2(16.27,71.81)))*978.7);
		float fade = max(smoothstep(.09,.58,blur.a),1.-smoothstep(.63,1.05,length(d)+grain*.17-.2*blur.a));
		vec3 base = mix(vec3(.44,.37,.32),vec3(.12,.10,.16),tile.y);
		vec3 tone = mix(base,blur.rgb+base*(1.-blur.a),.76)+vec3((grain-.5)*.12);
		tone = mix(tone,vec3(dot(tone,vec3(.3,.56,.14))),.38);
		float dist = min(length(pixel-opening0*size),min(length(pixel-opening1*size),length(pixel-opening2*size)));
		float open = 1.-smoothstep(12.,19.,dist+grain*3.);
		vec2 clear_uv = (floor(pixel/2.)*2.+1.)/size;
		vec4 detail = texture(TEXTURE,clear_uv);
		float sweep = abs((UV.x-evidence_uv.x)*size.x + (UV.y-evidence_uv.y)*size.y*.4 + (gloss-.5)*36.);
		tone = mix(tone,detail.rgb,detail.a*open*.94);
		tone += vec3(.47,.39,.26)*(1.-smoothstep(.2,2.2,sweep))*gloss*open;
		float lens = length(pixel-lens_uv*size);
		if (examining && lens < 23.) { tone += vec3(.055,.046,.024); }
		vec4 result = vec4(tone,max(fade,open*detail.a));
		if (unseal>0.) {
			float wave = unseal*1.44 - tile.y - .24*grain;
			result = mix(result,texture(TEXTURE,UV),smoothstep(.0,.18,wave));
			result.rgb += vec3(.66,.45,.15)*(1.-smoothstep(.01,.105,abs(wave-.06)));
		}
		COLOR = result*vertex_tint;
	}
}
