shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

// AAA Stylized Anime Vector Ribbon Trail behind the Shuttlecock:
// - UV.x: 0.0 (tail tip) -> 1.0 (anchored at shuttle feathers)
// - UV.y: 0.0..1.0 across ribbon width
// Features sharp tapered vector silhouette, scrolling velocity chevrons, dark ink accent edge, and HDR glowing core!

uniform vec4 outer_color : source_color = vec4(0.24, 0.86, 1.0, 0.92);
uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 ink_color : source_color = vec4(0.06, 0.09, 0.16, 0.85);
uniform float ink_amount : hint_range(0.0, 1.0) = 0.45;
uniform float flow_speed : hint_range(0.0, 24.0) = 9.0;
uniform float hdr_boost : hint_range(1.0, 4.0) = 1.45;
uniform float chevron_strength : hint_range(0.0, 1.0) = 0.60;
uniform float alpha_scale : hint_range(0.0, 1.0) = 0.95;

void fragment() {
	float u = clamp(UV.x, 0.0, 1.0);
	float edge = abs(UV.y * 2.0 - 1.0); // 0 at centerline, 1 at outer border

	// Aerodynamic vector taper: razor point at tail, wide sleek ribbon mid-body, neatly tucked into shuttle head
	float tail_taper = pow(u, 0.62);
	float head_pinch = mix(1.0, 0.68, smoothstep(0.92, 1.0, u));
	float max_w = max(0.02, tail_taper * head_pinch);
	float norm_e = edge / max_w;

	if (norm_e > 1.0) {
		discard;
	}

	// Crisp vector anti-aliased edge
	float body_mask = 1.0 - smoothstep(0.86, 1.0, norm_e);

	// Inner white-hot vector spine
	float core_w = mix(0.22, 0.44, u);
	float core_mask = 1.0 - smoothstep(core_w * 0.65, core_w, norm_e);

	// Directional chevron / velocity vector dashes flowing down the tail!
	float chev_coord = u * 9.0 - norm_e * 0.85 - TIME * flow_speed;
	float chev_wave = smoothstep(0.32, 0.88, sin(chev_coord * 6.28318) * 0.5 + 0.5);
	float chev_boost = chev_wave * chevron_strength * smoothstep(0.10, 0.78, u);

	// Outer crisp vector ink rim (stronger on regular shots, subtle electric frame on HDR smashes)
	float ink_band = smoothstep(0.68, 0.88, norm_e) * ink_amount;

	vec3 col = mix(outer_color.rgb, core_color.rgb, clamp(core_mask * 0.85 + chev_boost * 0.45, 0.0, 1.0));
	col *= mix(1.0, hdr_boost, clamp(core_mask + chev_boost * 0.5, 0.0, 1.0));
	col = mix(col, ink_color.rgb, ink_band);

	float tail_fade = smoothstep(0.0, 0.22, u);
	float head_fade = 1.0 - smoothstep(0.96, 1.0, u) * 0.15;
	float a = body_mask * tail_fade * head_fade * outer_color.a * alpha_scale;
	if (a < 0.015) {
		discard;
	}

	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
