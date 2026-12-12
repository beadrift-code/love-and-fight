shader_type canvas_item;
// Only the brightest warm glass and mineral facets shimmer. The mine's lightmap still occludes them.
varying float phase;
void vertex() {
	phase = mod(MODEL_MATRIX[3].x*.037+MODEL_MATRIX[3].y*.061,6.28);
}
void fragment() {
	float key = smoothstep(.60,.96,max(max(COLOR.r,COLOR.g),COLOR.b));
	float pulse = .14 + .11*sin(TIME*2.1+phase) + .07*sin(TIME*4.5+phase*3.0);
	COLOR.rgb *= .91 + key*(pulse+.12);
}
