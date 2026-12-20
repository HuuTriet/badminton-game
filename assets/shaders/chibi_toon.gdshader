shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

// Upgraded AAA Anime-Sports Chibi Cel Shader:
// - Crisp 2-tone cel lighting (warm skin protected from blowout!)
// - Stylised Fresnel anime rim light for dramatic silhouette pop against arena floodlights
// - Dynamic Hero Ultimate Aura pulse & rim energy boost

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform bool use_texture = false;
uniform vec4 shadow_tint : source_color = vec4(0.75, 0.72, 0.86, 1.0);
uniform float cel_threshold : hint_range(-0.5, 0.5) = 0.02;
uniform float cel_smoothness : hint_range(0.005, 0.25) = 0.045;

uniform vec4 rim_color : source_color = vec4(0.95, 0.98, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.26;
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;

uniform vec4 aura_color : source_color = vec4(1.0, 0.55, 0.14, 1.0);
uniform float aura_strength : hint_range(0.0, 2.5) = 0.0;

void fragment() {
	vec4 base = albedo_color;
	if (use_texture) {
		vec4 tex = texture(albedo_texture, UV);
		base.rgb *= tex.rgb;
		base.a *= tex.a;
	}
	ALBEDO = base.rgb;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;

	// Fresnel anime rim + glowing Ultimate Skill aura!
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, rim_power);
	float rim_band = smoothstep(0.32, 0.68, fres);

	vec3 em = rim_color.rgb * rim_band * rim_strength * 0.45;
	if (aura_strength > 0.001) {
		float pulse = 0.78 + 0.22 * sin(TIME * 14.0 + FRAGCOORD.y * 0.04);
		float aura_rim = smoothstep(0.16, 0.62, pow(1.0 - ndv, 2.1));
		em += aura_color.rgb * (aura_rim * 1.45 + 0.18) * aura_strength * pulse;
	}
	EMISSION = em;
}

void light() {
	// Respond cleanly to main directional key light so secondary fill lights never double-brighten skin
	float key_strength = clamp(max(LIGHT_COLOR.r, max(LIGHT_COLOR.g, LIGHT_COLOR.b)), 0.0, 1.0);
	if (key_strength > 0.35) {
		float ndl = dot(NORMAL, LIGHT);
		float lit = smoothstep(cel_threshold - cel_smoothness, cel_threshold + cel_smoothness, ndl);
		float att = clamp(ATTENUATION, 0.0, 1.0);
		float band = lit * att;
		// Subtle top specular accent on lit side for crisp sports-anime vibrancy
		float hi = smoothstep(0.76, 0.88, ndl) * att * 0.09;
		vec3 shadow_col = ALBEDO * shadow_tint.rgb * 0.82;
		vec3 lit_col = ALBEDO * 0.90 + vec3(hi) * LIGHT_COLOR;
		vec3 target = mix(shadow_col, lit_col, band);
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, target);
	}
}
