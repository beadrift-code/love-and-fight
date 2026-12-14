shader_type canvas_item;
render_mode unshaded, blend_mul;

uniform sampler2D sight : filter_linear, repeat_disable;
uniform vec2 sight_origin;
uniform vec2 eye;
uniform float district_x = -1.;
uniform float reach = 0.0;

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
	if (reach > 0.) {
		vec2 tile = UV / TEXTURE_PIXEL_SIZE;
		float d = distance(tile,eye);
		float open = texture(sight,(tile-sight_origin)/vec2(textureSize(sight,0))).r;
		float near = 1. - smoothstep(2.0,4.2,d);
		float focus = 1. - smoothstep(max(3.5,reach*.58), reach+4.,d);
		// Leave a coloured trace of distant fires but no detail behind rock.
		float air = mix(.31,1.,focus);
		float clarity = mix(.18,air,open);
		clarity = mix(clarity,1.,1.-smoothstep(8.,11.,tile.y));
		light = max(light,vec3(.63,.60,.60)*near);
		light = max(light,vec3(.27,.28,.35)*focus*open);
		light *= mix(clarity,1.,near);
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
