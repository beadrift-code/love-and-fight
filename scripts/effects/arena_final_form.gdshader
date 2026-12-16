shader_type canvas_item;

#include "res://scripts/effects/arena_joints.gdshaderinc"

uniform float energy : hint_range(0.0, 1.0) = 0.0;
uniform float style : hint_range(0.0, 2.0) = 0.0;
uniform vec4 accent : source_color = vec4(1.0);
uniform float parting = 0.0;
uniform bool quiet = false;
varying vec4 sprite_tint;

void vertex() {
	VERTEX = pose_vertex(VERTEX, UV);
	UV = (cell + UV) / sheet;
	sprite_tint = COLOR;
}

void fragment() {
	vec2 sample_uv = UV;
	// Split the last pose at the blood core before shedding it into embers.
	float seam = UV.y - .65 + (UV.x - .5)*.76;
	if (parting > 0.) {
		float offset = sign(seam)*smoothstep(.19,.75,parting);
		sample_uv -= vec2(.042,.092)*offset;
	}
	vec4 body = texture(TEXTURE, sample_uv);
	if (parting > 0.) {
		float gap = abs(seam)-.124*smoothstep(.19,.75,parting);
		body.a *= step(0.,gap)*step(0.,sample_uv.y)*step(sample_uv.y,1.);
		float gold = (1.-smoothstep(.01,.052,gap))*smoothstep(0.,.06,parting);
		body.rgb = mix(body.rgb,vec3(1.,.79,.37),gold);
		if (!quiet) body.rgb += vec3(.59,.38,.16)*(1.-smoothstep(.0,.15,parting));
	}
	float bright = smoothstep(0.15, 0.82, max(body.r, max(body.g, body.b)));
	vec4 above = texture(TEXTURE,sample_uv-vec2(0.,TEXTURE_PIXEL_SIZE.y));
	float ridge = clamp(bright - dot(above.rgb,vec3(.26,.57,.17)),0.,1.);
	vec3 hue = style < .5 ? vec3(.74,.39,1.) : (style < 1.5 ? vec3(1.,.15,.32) : vec3(.18,.72,1.));
	float sweep = pow(max(0.,sin(TIME*3.4+UV.y*11.+UV.x*4.)),6.);
	body.rgb += hue * (ridge*(.23+.20*sweep)+.24*energy*bright);
	body.rgb += accent.rgb*(1.-above.a)*(.39+.3*energy);
	COLOR = shed(body,UV,TEXTURE_PIXEL_SIZE) * sprite_tint;
}
