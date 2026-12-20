shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Dynamic Interactive Badminton Net Mesh Shader:
// Physically ripples along Z with damped waves radiating outward from exact shuttle impact UV!

uniform sampler2D net_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 net_color : source_color = vec4(0.11, 0.14, 0.20, 1.0);
uniform vec2 uv_tile = vec2(14.0, 2.4);

uniform vec2 impact_uv = vec2(0.5, 0.5);
uniform float impact_strength : hint_range(0.0, 1.0) = 0.0;
uniform float impact_age : hint_range(0.0, 5.0) = 5.0;
uniform float impact_dir : hint_range(-1.0, 1.0) = 1.0;

void vertex() {
	if (impact_strength > 0.002 && impact_age < 1.4) {
		// Pin net rigidly at left/right posts (UV.x = 0 and 1) and top/bottom cords partially
		float edge_pin = sin(clamp(UV.x, 0.0, 1.0) * 3.14159265);
		float d = distance(UV, impact_uv);
		float wave = cos(d * 22.0 - impact_age * 28.0) * exp(-d * 4.2) * exp(-impact_age * 3.8);
		float push = impact_strength * 0.22 * edge_pin * wave * impact_dir;
		VERTEX.z += push;
		VERTEX.y += abs(push) * 0.12;
	}
}

void fragment() {
	vec4 tex = texture(net_texture, UV * uv_tile);
	if (tex.a < 0.22) {
		discard;
	}
	// Subtle specular rim highlight at impact spot for tactile feedback
	float spot = 0.0;
	if (impact_strength > 0.01 && impact_age < 0.5) {
		float d = distance(UV, impact_uv);
		spot = exp(-d * 10.0) * impact_strength * (1.0 - impact_age * 2.0) * 0.55;
	}
	ALBEDO = mix(net_color.rgb, vec3(0.95, 0.98, 1.0), clamp(spot, 0.0, 0.75));
	ALPHA = tex.a;
	ROUGHNESS = 0.82;
}
