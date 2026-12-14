shader_type canvas_item;
render_mode unshaded;

uniform float seconds = 0.0;
uniform bool quiet = false;

float grain(vec2 p) {
    vec3 v = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
    v += dot(v, v.yzx + 33.33);
    return fract((v.x + v.y) * v.z);
}

void fragment() {
    vec2 p = floor(UV * vec2(640.,360.)) + 0.5;
    float t = seconds;
    if (t >= 6.0) {
        // Blue encodes the key frame; ornaments have no key and fade in gently.
        float ink = texture(TEXTURE,UV).g;
        float frame = floor(texture(TEXTURE,UV).b * 255. + .5);
        float onset = 6. + frame / 30.;
        float reveal = frame < .5 ? smoothstep(6.65,7.54,t) : smoothstep(onset-.006,onset+.025,t);
        float alpha = reveal*(1.-smoothstep(11.65,13.1,t));
        vec3 color = (p.y<135. || p.y>225.) ? vec3(.62,.41,.20) : vec3(.99,.851,.625);
        COLOR = vec4(color*alpha*ink,1.);
    } else {
        float intensity = smoothstep(.72,3.25,t)*(1.-smoothstep(4.6,6.,t));
        float glint = 0.;
        if (!quiet) {
            intensity *= .94 + .033*sin(13.*t)+.026*sin(27.*t)+.018*sin(37.*t);
            intensity *= 1.-.16*exp(-pow(abs(t-2.7)*7.,2.))-.19*exp(-pow(abs(t-5.05)*9.,2.));
            glint = exp(-pow(abs(p.x+0.38*p.y-37.-t*101.)*.021,2.));
        }
        float ink = texture(TEXTURE,UV).r;
        float metal = .55+.26*cos(p.y*.067-2.4)+.11*sin(p.y*.18+p.x*.05);
        metal += .20*(grain(floor(p*3.))-.5)+.09*(grain(floor(p*.94))-.5);
        vec3 gold = mix(vec3(.38,.16,.043),vec3(1.,.845,.535),metal);
        float rim = max(0.,ink-texture(TEXTURE,UV-TEXTURE_PIXEL_SIZE*vec2(0.,1.)).r);
        vec3 letter_color = (gold + rim*.23 + glint*vec3(.55,.43,.24))*intensity;
        if (p.y<136.) {
            letter_color += vec3(.43,.25,.09)*smoothstep(.15,1.8,t)*(1.-smoothstep(1.8,3.,t));
        }
        vec2 q = (p-vec2(320.,182.))/vec2(128.,105.);
        float glow = exp(-dot(q,q)) * intensity;
        vec3 base = glow*vec3(.085,.040,.013);
        if (!quiet) {
            vec2 cell = (p + vec2(3.*sin(t+p.y*.021),t*15.))/vec2(40.,36.);
            float seed = grain(floor(cell));
            float dust = 1.-smoothstep(.0,.025,length(fract(cell)-vec2(.18+.64*seed,.2+.62*fract(seed*57.))));
            float pulse = pow(max(0.,sin(seed*138.+t*2.)),4.);
            base += vec3(1.,.53,.14)*dust*pulse*intensity*exp(-dot(q,q)*.27);
        }
        COLOR = vec4(base+letter_color*ink,1.);
    }
}
