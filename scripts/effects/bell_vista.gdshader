shader_type canvas_item;
render_mode unshaded;
uniform vec2 drift;
uniform float reveal;
uniform float seconds;

void fragment() {
	vec2 at = floor(UV * vec2(768.,432.) + drift);
	vec3 rgb = texture(TEXTURE,(at+.5)*TEXTURE_PIXEL_SIZE).rgb;
	// Subtle moving highlights on blue waterfall pixels and warm pin lights.
	float spray = smoothstep(.22,.66,rgb.b-rgb.r)*smoothstep(.48,.89,rgb.g);
	float run = sin(at.y*.36 - seconds*5. + sin(at.x*1.73)*4.);
	float lamp = smoothstep(.24,.53,rgb.r-rgb.b);
	float pulse = .86+.14*sin(3.*seconds+floor(at.x/6.));
	float depth = smoothstep(145.,440.,at.y);
	vec3 sky = rgb * vec3(.84,.87,.92) + spray*.052*run;
	sky = mix(sky,vec3(.075,.21,.28),depth*.46);
	sky = mix(sky,rgb*vec3(1.2,1.1,.94)*pulse,lamp);
	float fog = .06 + .045*sin(at.x*.019 + seconds*.5 + sin(at.y*.077));
	sky += vec3(.20,.52,.56)*fog*depth;
	COLOR = vec4(mix(vec3(.036,.045,.08),sky,reveal),1.);
}
