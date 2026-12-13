shader_type canvas_item;
render_mode unshaded, blend_mul;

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
	COLOR = vec4(min(lit+vec3(.084,.108,.145)*bounce,vec3(1.)),1.);
}
