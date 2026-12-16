shader_type canvas_item;
render_mode unshaded, blend_mul;

#include "res://scripts/effects/mine_openings.gdshaderinc"
uniform sampler2D sight : filter_linear, repeat_disable;
uniform vec2 sight_origin;
uniform float eye_depth = -1.;
uniform float district_x = -1.;


// Sample at world-pixel centres even when the window is scaled. Shape the
// shared intensity, not individual colour channels, to preserve torch hues.
void fragment(){
	vec2 cell = TEXTURE_PIXEL_SIZE/16.0;
	vec3 light_rgb = texture(TEXTURE,(floor(UV/cell)+.5)*cell).rgb;
	float v = max(light_rgb.r,max(light_rgb.g,light_rgb.b));
	float band = floor(v*16.0+.5)/16.0;
	float shaped = mix(v,band,.38);
	vec3 lit = light_rgb*(shaped/max(v,.001));
	// Cool, faint bounce within existing penumbrae. A fully occluded cell stays black.
	float bounce = smoothstep(.021,.24,v)*(1.-smoothstep(.24,.96,v));
	vec3 light = min(lit+vec3(.084,.108,.145)*bounce,vec3(1.));
	if (eye_depth>=0.) {
		vec2 tile = (floor(UV/cell)+.5)/16.;
		vec2 local = tile-sight_origin;
		vec2 size = vec2(textureSize(sight,0));
		vec3 mask = texture(sight,local/size).rgb;
		vec3 face = texture(sight,(floor(local)+.5)/size).rgb;
		float direct = mix(mask.r,face.r,.19);
		float indirect = max(0.,mix(mask.b,face.b,.12)-direct);
		float exposure = (direct+indirect*mix(.46,.89,mask.g))*step(.001,face.b);
		// Ambient colour belongs to the chamber, even if the hunter turns
		// off the headlamp or walks away. Light sources add local contrast.
		float mid = smoothstep(53.,67.,tile.y);
		float low = smoothstep(112.,128.,tile.y);
		vec3 ambient = mix(vec3(.25,.32,.38),vec3(.16,.18,.28),mid);
		ambient = mix(ambient,vec3(.115,.082,.11),low);
		vec3 haze = mix(vec3(.37,.48,.52),vec3(.29,.36,.47),mid);
		haze = mix(haze,vec3(.40,.18,.105),low);
		float hall = gallery(tile);
		float lip = face.g*(1.-mask.g);
		ambient += haze*hall*(1.-.52*face.g);
		ambient += vec3(.09,.095,.11)*face.g+vec3(.20,.20,.22)*lip;
		float fire = smoothstep(.16,.48,lit.r-lit.b);
		float flutter = sin(8.*TIME+tile.x*.3)+.5*sin(17.*TIME+tile.y*.25);
		vec3 key = lit*(1.26-.21*v+fire*.022*flutter);
		key *= 1.+.08*face.g+.30*lip;
		vec3 pool = ambient + max(vec3(0.),1.-ambient)*key;
		pool += bounce*mix(vec3(.018,.038,.057),vec3(.090,.036,.012),fire);
		float underground = smoothstep(6.,12.,eye_depth-7.);
		float surface = (1.-smoothstep(8.,11.,tile.y))*(1.-underground);
		light = mix(min(pool,vec3(1.))*exposure,light,surface);
		light *= mix(1.,smoothstep(7.8,12.,tile.y),underground);
	}
	// Open streets get skylight from the falls. Keep the drains dark.
	if (district_x>0. && UV.x/TEXTURE_PIXEL_SIZE.x>=district_x) {
		vec2 t = UV/TEXTURE_PIXEL_SIZE;
		float sky = smoothstep(17.,30.,t.x-district_x)*(1.-smoothstep(375.,386.,t.x-district_x));
		float col = t.x - district_x;
		float vault = smoothstep(78.,81.,col)*(1.-smoothstep(357.,360.,col));
		float under = smoothstep(92.,98.,t.y);
		sky *= 1.-under * mix(.14,.77,vault);
		light=max(light,vec3(.76,.83,.94)*sky);
	}
	COLOR = vec4(light,1.);
}
