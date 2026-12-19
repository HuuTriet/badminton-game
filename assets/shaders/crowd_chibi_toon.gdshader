shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

// Per-instance MultiMesh cel-shaded Chibi Crowd shader matching heroes' 2-tone style.
// When draw_face = true (head sphere radius ~0.24), draws crisp anime eyes, rosy cheeks & cheering smile on +Z front!

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.76, 0.74, 0.85, 1.0);
uniform bool draw_face = false;
uniform float cheer_open : hint_range(0.0, 1.0) = 0.35;

varying vec3 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	vec3 col = albedo_color.rgb * COLOR.rgb;

	if (draw_face && v_local_pos.z > 0.13) {
		// Normalize front face coords relative to head sphere radius (0.24)
		vec2 p = v_local_pos.xy / 0.24;

		// Crisp dark-ink anime eyes (slightly oval)
		vec2 le = (p - vec2(-0.34, 0.08)) / vec2(0.11, 0.145);
		vec2 re = (p - vec2(0.34, 0.08)) / vec2(0.11, 0.145);
		float eye_mask = 1.0 - smoothstep(0.85, 1.05, min(length(le), length(re)));

		// Rosy coral anime blush cheeks
		vec2 lb = (p - vec2(-0.54, -0.14)) / vec2(0.17, 0.11);
		vec2 rb = (p - vec2(0.54, -0.14)) / vec2(0.17, 0.11);
		float blush_mask = (1.0 - smoothstep(0.70, 1.05, min(length(lb), length(rb)))) * 0.42;

		// Cheerful open-mouth smile that opens wider when cheering!
		float mouth_h = mix(0.11, 0.21, cheer_open);
		vec2 mp = (p - vec2(0.0, -0.24)) / vec2(0.20, mouth_h);
		float mouth_mask = (1.0 - smoothstep(0.82, 1.02, length(mp))) * step(p.y, -0.13);

		col = mix(col, vec3(0.98, 0.48, 0.52), blush_mask);
		col = mix(col, vec3(0.82, 0.22, 0.28), mouth_mask);
		col = mix(col, vec3(0.07, 0.08, 0.12), eye_mask);
	}

	ALBEDO = col;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}

void light() {
	float key_strength = clamp(max(LIGHT_COLOR.r, max(LIGHT_COLOR.g, LIGHT_COLOR.b)), 0.0, 1.0);
	if (key_strength > 0.35) {
		float ndl = dot(NORMAL, LIGHT);
		float lit = smoothstep(-0.04, 0.08, ndl);
		float att = clamp(ATTENUATION, 0.0, 1.0);
		float band = lit * att;
		vec3 target = mix(ALBEDO * shadow_tint.rgb * 0.84, ALBEDO * 0.90, band);
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, target);
	}
}
