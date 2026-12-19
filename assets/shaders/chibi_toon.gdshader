shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

// Crisp 2-tone flat cel shader matching just volleyball (never clips warm skin to white!)
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform bool use_texture = false;
uniform vec4 shadow_tint : source_color = vec4(0.78, 0.75, 0.85, 1.0);
uniform float cel_threshold : hint_range(-0.5, 0.5) = 0.02;
uniform float cel_smoothness : hint_range(0.005, 0.25) = 0.05;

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
}

void light() {
	// Only respond strongly to main directional key light so secondary fill lights never double-brighten skin
	float key_strength = clamp(max(LIGHT_COLOR.r, max(LIGHT_COLOR.g, LIGHT_COLOR.b)), 0.0, 1.0);
	if (key_strength > 0.35) {
		float ndl = dot(NORMAL, LIGHT);
		float lit = smoothstep(cel_threshold - cel_smoothness, cel_threshold + cel_smoothness, ndl);
		float att = clamp(ATTENUATION, 0.0, 1.0);
		float band = lit * att;
		vec3 target = mix(ALBEDO * shadow_tint.rgb * 0.84, ALBEDO * 0.88, band);
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, target);
	}
}
