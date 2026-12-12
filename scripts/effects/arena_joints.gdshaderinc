// Six forward transforms on a continuous pixel mesh. The second segment
// rotates in its parent space. Skin weights use the undeformed coordinates.
uniform vec4 joints[6];
uniform float turns[6];
uniform float widths[6];
uniform vec2 sheet = vec2(1.0);
uniform vec2 cell = vec2(0.0);
uniform vec4 weight_shift;
uniform float shield_gap;
uniform int anatomy = 0;
uniform float crumble = 0.;
uniform vec4 ember : source_color = vec4(1.);

vec4 shed(vec4 color, vec2 uv, vec2 texel) {
	if (crumble > 0.) {
		vec2 shard = floor(uv/(texel*4.0));
		float grain = fract(sin(dot(shard,vec2(52.11,12.31)))*1496.2);
		float edge = .7 * uv.y + .3 * grain - 1.11 * crumble;
		color.rgb = mix(ember.rgb*1.7,color.rgb,smoothstep(.0,.13,edge));
		color.a *= step(0.,edge);
	}
	return color;
}


vec2 around(vec2 p, vec2 hinge, float a) {
	float c = cos(a);
	float s = sin(a);
	return hinge + mat2(vec2(c,s),vec2(-s,c)) * (p-hinge);
}

float influence(vec2 p, vec4 bone, float width) {
	vec2 axis = bone.zw - bone.xy;
	float t = dot(p-bone.xy,axis) / max(dot(axis,axis),1.);
	vec2 gap = p - (bone.xy + axis * clamp(t,0.,1.));
	return smoothstep(-.25,.70,t) * (1. - smoothstep(.10,1.8,dot(gap,gap)/(width*width)));
}

vec2 pose_vertex(vec2 p, vec2 uv) {
	vec2 v = p;
	for (int i=0; i<6; i+=2) {
		vec4 arm = joints[i];
		vec4 wrist = joints[i+1];
		float hand = influence(p,wrist,widths[i+1]);
		float shoulder = max(hand,influence(p,arm,widths[i]));
		vec2 tip = around(p,wrist.xy,turns[i+1]*hand);
		v += around(tip,arm.xy,turns[i]*shoulder) - p;
	}
	// Protect the soft abdomen. The painted implements rotate as a single
	// rigid piece around the grip transferred by the forearm.
	if (anatomy == 1) {
		float abdomen = (1.-smoothstep(23.,57.,abs(p.x-112.))) * smoothstep(45.,95.,p.y);
		v = mix(v,p,abdomen);
	} else if (anatomy == 2) {
		float staff = smoothstep(115.,135.,p.x)*(1.-smoothstep(43.,61.,p.y));
		v = mix(v,around(p,vec2(114.,49.),turns[4]),staff);
	} else if (anatomy == 3) {
		vec2 grip = vec2(208.,53.);
		vec2 hand = around(grip,vec2(180.,84.),turns[0]);
		vec2 blade = around(p,grip,turns[0]+turns[2])+hand-grip;
		float held = smoothstep(184.,206.,p.x)*(1.-smoothstep(56.,81.,p.y));
		v = mix(v,blade,held);
	}
	// The feet share a planted line. Only the advancing foot lifts.
	float flank = smoothstep(.44,.56,uv.x)*2.-1.;
	float foot = smoothstep(.64,1.,uv.y);
	v.x += foot*flank*weight_shift.z*4.0;
	v.y -= foot*max(0.,flank*weight_shift.w)*4.5;
	v += weight_shift.xy * (1. - smoothstep(.17,.69,uv.y));
	float plate = 1. - smoothstep(.10,.31,abs(uv.y-.625));
	v.x += shield_gap * flank * plate * (1.-smoothstep(.22,.38,abs(uv.x-.5)));
	return v;
}
