shader_type canvas_item;

// Warning geometry uses the same local coordinates as the hunter anchor.
// Keep the warning visible through the silhouette without washing out the pose.
uniform vec2 hunter_center;
varying vec2 local_point;

void vertex() {
	local_point = VERTEX;
}

void fragment() {
	vec2 offset = (local_point - hunter_center) / vec2(16.0, 23.0);
	float outside = smoothstep(0.48, 1.60, dot(offset, offset));
	COLOR.a *= mix(0.32, 1.0, outside);
}
