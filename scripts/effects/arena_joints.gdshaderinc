// Three two-link chains in the artwork's own pixel coordinates. UV follows Sprite2D.flip_h.
// Unpose each shoulder before its elbow. The soft capsule joins the limb to the intact torso.
uniform vec4 joints[6];
uniform float turns[6];
uniform float widths[6];
uniform vec2 sheet = vec2(1.0);

vec2 unwind(vec2 p, vec4 bone, float angle, float width) {
	vec2 axis = bone.zw - bone.xy;
	vec2 v = p - bone.xy;
	float t = dot(v,axis) / max(dot(axis,axis), 1.);
	vec2 d = v - axis * clamp(t,0.,1.);
	float w = smoothstep(-.14,.54,t) * (1. - smoothstep(.14,1.,dot(d,d)/max(1.,width*width)));
	// Small-angle rotation with a second-order length correction.
	float a = -w*angle;
	return p + vec2(-v.y,v.x)*a - .5*v*a*a;
}

vec2 joint_uv(vec2 uv, vec2 texel) {
	vec2 cell = floor(uv * sheet);
	vec2 size = 1. / (texel * sheet);
	vec2 point = fract(uv * sheet) * size;
	for (int i=0; i<6; i++) {
		point = unwind(point, joints[i], turns[i], widths[i]);
	}
	return (cell * size + clamp(point,vec2(.5),size-vec2(.5))) * texel;
}
