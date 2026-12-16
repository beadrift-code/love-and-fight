shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/effects/mine_foreground.gdshaderinc"
uniform vec2 transitions;
uniform float offset;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,0.,1.)).xy;
}

float grain(vec2 p) {
	vec3 a = fract(p.xyx*vec3(.1031,.1030,.0973));
	a += dot(a,a.yzx+33.33);
	return fract((a.x+a.y)*a.z);
}

void fragment(){
	vec2 p = floor(world);
	ivec2 tile = ivec2(floor(p/tile_size));
	int id = int(round(texelFetch(foreground,tile,0).r*255.));
	// Leave brickwork, ore silhouettes, the surface and city untouched.
	if (tile.x<160 && (id==2 || id==3 || id==4 || id==7 || id==8)) {
		float mid = smoothstep(transitions.x-80.,transitions.x+80.,p.y);
		float low = smoothstep(transitions.y-88.,transitions.y+88.,p.y);
		vec2 q = p+vec2(offset,0.);
		float chip = grain(floor(q/vec2(4.,3.)));
		float grit = grain(q);
		// Sedimentary beds, pitted mineral blooms, then steep obsidian faults.
		float slope = mix(.19,-.48,mid)+low*2.16;
		float vein = floor(q.y+slope*q.x+4.*sin(q.x*.064)+2.*chip+grit);
		float phase = mod(vein,13.+mid*6.+low*7.);
		float ridge = 1.-smoothstep(0.,2.,phase);
		float terrace = grain(floor(vec2(q.x*.022,vein*.052)));
		float moss = smoothstep(.38,.94,sin(q.x*.092)*cos(q.y*.12)+chip*.64);
		vec3 mineral = mix(mix(vec3(.32,.55,.35),vec3(.19,.66,.69),mid),vec3(.81,.26,.16),low);
		vec2 cell = mod(p,tile_size);
		float top = float(!covered_by_mine_tile(p-vec2(0.,16.)));
		float base = float(!covered_by_mine_tile(p+vec2(0.,16.)));
		float wet = top*(1.-smoothstep(1.,3.+5.*moss,cell.y));
		float line = (.20+.8*terrace)*ridge;
		vec3 rock = COLOR.rgb*(.76+.34*terrace+.22*chip+.13*grit+.32*line);
		rock *= 1.-.34*base*smoothstep(10.,15.,cell.y);
		rock += mineral*(wet*(.22+.28*chip)+line*(.11+.13*low)+moss*mid*(1.-low)*.13);
		COLOR.rgb = rock;
	}
}
