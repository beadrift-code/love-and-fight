// Sill-centred fields in tile coordinates. The sight pass occludes
// gallery light at the first rock face.
uniform vec4 openings[3];
float gallery(vec2 tile){
	float value = 0.;
	for (int i=0; i<3; i++){
		vec4 hall = openings[i];
		vec2 delta = (tile-hall.xy)/max(hall.zw,vec2(1.));
		vec2 q = vec2(delta.x,(delta.y+.37)*1.34);
		value = max(value,(1.-smoothstep(.58,1.13,length(q)))*step(1.,hall.z));
	}
	return value;
}
