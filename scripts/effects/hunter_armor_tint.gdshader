shader_type canvas_item;
// Multi-Archetype Material-Calibrated Equipment Shader for ALL 5 Native 96-frame 64px Protagonist Atlases:
//   atlas_mode = 0: Medium Gothic Hunter Trenchcoat (hunter_gothic_atlas.png)
//   atlas_mode = 1: Heavy Plate Gothic Knight       (hunter_heavy_plate_atlas.png)
//   atlas_mode = 2: Light Hooded Shadow Assassin    (hunter_light_assassin_atlas.png)
//   atlas_mode = 3: Utility Miner/Delver Rig        (hunter_utility_rig_atlas.png)
//   atlas_mode = 4: Unarmored Civilian Delver       (hunter_unarmored_atlas.png)

uniform vec3 coat_tint : source_color = vec3(0.35, 0.45, 0.62);
uniform float coat_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec3 lining_tint : source_color = vec3(0.85, 0.22, 0.32);
uniform float lining_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec3 metal_tint : source_color = vec3(0.78, 0.74, 0.68);
uniform float metal_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec3 hat_tint : source_color = vec3(0.35, 0.42, 0.55);
uniform float hat_mix : hint_range(0.0, 1.0) = 0.0;
uniform vec3 legs_tint : source_color = vec3(0.42, 0.38, 0.36);
uniform float legs_mix : hint_range(0.0, 1.0) = 0.0;
uniform float sheen_strength : hint_range(0.0, 1.0) = 0.0;
uniform int atlas_mode = 0;
uniform float hurt_flash : hint_range(0.0, 1.0) = 0.0;

// Fragment COLOR already contains the texture. Preserve the vertex tint
// separately so dark fabric, sleeve joints and antialiased edges survive.
varying vec4 light_modulate;
void vertex() {
	light_modulate = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.05) {
		discard;
	}
	vec3 c = tex.rgb;
	float luma = dot(c, vec3(0.299, 0.587, 0.114));
	float maxc = max(c.r, max(c.g, c.b));
	float minc = min(c.r, min(c.g, c.b));
	float sat = maxc - minc;
	// Separate sleeve atlas. Keep its five rows in the torso dye band.
	bool arm_key = TEXTURE_PIXEL_SIZE.x > 0.005;
	float cell_y = arm_key ? 0.50 : fract(UV.y * 8.0);
	float not_ink = smoothstep(0.08, 0.14, luma);

	vec3 tinted = c;
	if (atlas_mode == 1) {
		// 1. HEAVY PLATE KNIGHT: forged steel PBR ramp + crimson knight cape + antique-gold cross filigree
		float is_cape = smoothstep(0.045, 0.11, c.r - max(c.g, c.b)) * not_ink;
		float is_gold = (1.0 - is_cape) * smoothstep(0.03, 0.08, c.r - c.g) * smoothstep(0.05, 0.12, c.g - c.b) * smoothstep(0.24, 0.36, luma);
		float is_steel = not_ink * (1.0 - is_cape) * (1.0 - is_gold);
		float is_helm_zone = (1.0 - smoothstep(0.32, 0.39, cell_y)) * is_steel;
		float is_greave_zone = smoothstep(0.68, 0.76, cell_y) * is_steel;
		float is_cuirass_zone = is_steel * (1.0 - is_helm_zone) * (1.0 - is_greave_zone);

		float plate_shade = clamp((luma - 0.10) / 0.42, 0.0, 1.45);
		float cape_shade = clamp((luma - 0.08) / 0.24, 0.0, 1.35);
		float gold_shade = clamp((luma - 0.14) / 0.40, 0.0, 1.40);
		float spec = smoothstep(0.44, 0.68, luma);
		vec3 plate_body = coat_tint * (0.20 + 0.88 * plate_shade) + mix(metal_tint, vec3(1.0), 0.35) * spec * 0.42;
		vec3 helm_body = hat_tint * (0.22 + 0.88 * plate_shade) + mix(metal_tint, vec3(1.0), 0.35) * spec * 0.42;
		vec3 greave_body = legs_tint * (0.20 + 0.86 * plate_shade) + mix(metal_tint, vec3(1.0), 0.30) * spec * 0.34;
		vec3 cape_body = lining_tint * (0.24 + 0.92 * cape_shade);
		vec3 trim_body = metal_tint * (0.42 + 0.82 * gold_shade);

		tinted = mix(tinted, plate_body, is_cuirass_zone * coat_mix * 0.82);
		tinted = mix(tinted, helm_body, is_helm_zone * hat_mix * 0.80);
		tinted = mix(tinted, greave_body, is_greave_zone * legs_mix * 0.78);
		tinted = mix(tinted, cape_body, is_cape * lining_mix * 0.88);
		tinted = mix(tinted, trim_body, is_gold * metal_mix * 0.85);

		if (sheen_strength > 0.01 && is_steel > 0.25) {
			float band = smoothstep(0.65, 1.0, sin((UV.x * 18.0 + UV.y * 9.0) - TIME * 3.8));
			tinted += metal_tint * band * sheen_strength * 0.28 * is_steel * (0.4 + 0.6 * spec);
		}
		tinted = tinted * 1.12 + vec3(0.014, 0.013, 0.018) * not_ink;
	} else if (atlas_mode == 2) {
		// 2. LIGHT HOODED ASSASSIN: quilted leather/silk jerkin + plum-crimson short scarf + pointed hood + asymmetric leather shoulder guard
		float in_eye_band = smoothstep(0.28, 0.31, cell_y) * (1.0 - smoothstep(0.36, 0.39, cell_y));
		float is_skin = in_eye_band * smoothstep(0.05, 0.12, c.r - c.b) * smoothstep(0.22, 0.34, luma);
		float is_scarf = (1.0 - is_skin) * smoothstep(0.04, 0.11, c.r - c.g) * smoothstep(0.02, 0.08, c.r - c.b) * not_ink;
		float is_leather_gear = (1.0 - is_skin) * (1.0 - is_scarf) * smoothstep(0.02, 0.07, c.r - c.b) * smoothstep(0.16, 0.30, luma);
		float is_hood = (1.0 - smoothstep(0.33, 0.39, cell_y)) * (1.0 - is_skin) * (1.0 - is_scarf) * not_ink;
		float is_legs = smoothstep(0.66, 0.74, cell_y) * (1.0 - is_scarf) * not_ink;
		float is_jerkin = not_ink * (1.0 - is_skin) * (1.0 - is_scarf) * (1.0 - is_leather_gear * 0.7) * (1.0 - is_hood) * (1.0 - is_legs * 0.8);

		float shade = clamp((luma - 0.09) / 0.32, 0.0, 1.38);
		float coat_bright = dot(coat_tint, vec3(0.299, 0.587, 0.114));
		float val_body = (0.24 + 0.14 * smoothstep(0.55, 0.85, coat_bright)) + 0.88 * shade;

		tinted = mix(tinted, coat_tint * val_body, is_jerkin * coat_mix * 0.85);
		tinted = mix(tinted, lining_tint * (0.28 + 0.92 * shade), is_scarf * lining_mix * 0.88);
		tinted = mix(tinted, metal_tint * (0.30 + 0.82 * shade), is_leather_gear * metal_mix * 0.65);
		tinted = mix(tinted, hat_tint * val_body, is_hood * hat_mix * 0.82);
		tinted = mix(tinted, legs_tint * val_body, is_legs * legs_mix * 0.80);
		if (sheen_strength > 0.01 && is_leather_gear > 0.20) {
			float band = smoothstep(0.65, 1.0, sin((UV.x * 16.0 + UV.y * 8.0) - TIME * 4.2));
			tinted += metal_tint * band * sheen_strength * 0.24 * is_leather_gear;
		}
		tinted = tinted * 1.28 + vec3(0.022, 0.020, 0.030) * not_ink;
	} else if (atlas_mode == 3) {
		// 3. UTILITY MINER / DELVER RIG: protects warm brass headlamp & chest compass, tints waxed-canvas jacket, miner helm, harness & trousers
		float is_glow_brass = smoothstep(0.52, 0.68, luma) * smoothstep(0.04, 0.12, c.r - c.b);
		float is_helm_zone = (1.0 - smoothstep(0.32, 0.38, cell_y)) * (1.0 - is_glow_brass) * not_ink;
		float is_legs = smoothstep(0.66, 0.74, cell_y) * not_ink;
		float is_leather_rig = not_ink * (1.0 - is_glow_brass) * (1.0 - is_helm_zone) * (1.0 - is_legs * 0.8);

		float shade = clamp((luma - 0.09) / 0.34, 0.0, 1.38);
		float val_body = 0.28 + 0.92 * shade;
		tinted = mix(tinted, coat_tint * val_body, is_leather_rig * coat_mix * 0.64);
		tinted = mix(tinted, hat_tint * val_body, is_helm_zone * hat_mix * 0.62);
		tinted = mix(tinted, legs_tint * val_body, is_legs * legs_mix * 0.68);
		// Keep glowing headlamp & brass compass crisp and warm!
		tinted = mix(tinted, c * 1.18 + vec3(0.08, 0.05, 0.0), is_glow_brass);
		tinted = tinted * 1.24 + vec3(0.020, 0.017, 0.020) * not_ink;
	} else if (atlas_mode == 4) {
		// 4. UNARMORED CIVILIAN: preserve natural skin, dark hair, linen shirt & trousers cleanly!
		float is_legs = smoothstep(0.64, 0.72, cell_y) * not_ink;
		float shade = clamp((luma - 0.09) / 0.34, 0.0, 1.30);
		if (legs_mix > 0.01) {
			tinted = mix(tinted, legs_tint * (0.24 + 0.86 * shade), is_legs * legs_mix * 0.55);
		}
		tinted = tinted * 1.06 + vec3(0.012, 0.011, 0.014) * not_ink;
	} else {
		// 0. MEDIUM GOTHIC HUNTER TRENCHCOAT (luma 0.09..0.36): protects eyes/skin, tints coat/lapels/metal/hat/legs
		float in_face_band = smoothstep(0.29, 0.32, cell_y) * (1.0 - smoothstep(0.36, 0.39, cell_y));
		float is_skin = in_face_band * smoothstep(0.03, 0.09, c.r - c.b) * smoothstep(0.16, 0.24, luma);
		float below_face = smoothstep(0.38, 0.42, cell_y);
		float is_lining = below_face * smoothstep(0.045, 0.12, c.r - max(c.g, c.b)) * not_ink;
		float is_metal = (1.0 - is_lining) * (1.0 - is_skin) * smoothstep(0.24, 0.35, luma) * (1.0 - smoothstep(0.12, 0.24, sat));
		float in_hat_band = 1.0 - smoothstep(0.30, 0.36, cell_y);
		float is_hat = in_hat_band * (1.0 - is_skin) * (1.0 - is_metal * 0.5) * not_ink;
		float in_leg_band = smoothstep(0.71, 0.78, cell_y);
		float is_legs = in_leg_band * (1.0 - is_lining) * (1.0 - is_metal * 0.5) * not_ink;
		float is_coat = not_ink * (1.0 - is_skin) * (1.0 - is_lining) * (1.0 - is_metal) * (1.0 - is_hat) * (1.0 - is_legs * 0.8);

		float shade = clamp((luma - 0.08) / 0.28, 0.0, 1.35);
		float coat_bright = dot(coat_tint, vec3(0.299, 0.587, 0.114));
		float val_body = (0.24 + 0.14 * smoothstep(0.55, 0.85, coat_bright)) + 0.90 * shade;
		float val_accent = 0.28 + 0.94 * shade;

		tinted = mix(tinted, coat_tint * val_body, is_coat * coat_mix);
		tinted = mix(tinted, lining_tint * val_accent, is_lining * lining_mix);
		tinted = mix(tinted, metal_tint * (0.34 + 0.82 * shade), is_metal * metal_mix);
		tinted = mix(tinted, hat_tint * val_body, is_hat * hat_mix);
		tinted = mix(tinted, legs_tint * val_body, is_legs * legs_mix);

		if (sheen_strength > 0.01 && is_metal > 0.20) {
			float band = smoothstep(0.60, 1.0, sin((UV.x * 18.0 + UV.y * 9.0) - TIME * 4.0));
			tinted += metal_tint * band * sheen_strength * 0.35 * is_metal;
		}
		tinted = tinted * 1.18 + vec3(0.020, 0.018, 0.026) * not_ink;
	}

	// The small brass cuff studs share hue with the coat lining. Retain
	// the hand-authored metal ramp so they don't flash red on rotation.
	if (arm_key) {
		float warm_trim = smoothstep(0.03,0.14,c.r-c.b);
		tinted = mix(tinted, c, 0.26 + warm_trim*0.65);
	}
	tinted = mix(tinted, vec3(1.9, 1.75, 1.65), hurt_flash);
	COLOR = vec4(tinted * mix(tex.rgb, vec3(1.0), 0.40), tex.a) * light_modulate;
}
