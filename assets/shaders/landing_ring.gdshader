shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

uniform vec4 ring_color : source_color = vec4(0.20, 0.95, 0.78, 0.95);
uniform float progress : hint_range(0.0, 1.0) = 0.5;

void fragment() {
	vec2 uv = UV * 2.0 - vec2(1.0);
	float dist = length(uv);

	// Crisp outer border ring
	float outer = smoothstep(0.98, 0.92, dist) * smoothstep(0.76, 0.82, dist);
	// Shrinking timing ring converging toward center
	float timing_r = mix(0.84, 0.14, clamp(progress, 0.0, 1.0));
	float inner_ring = smoothstep(timing_r + 0.05, timing_r, dist) * smoothstep(timing_r - 0.09, timing_r - 0.03, dist);
	// Soft inner glow disc
	float fill = smoothstep(timing_r, 0.0, dist) * 0.24;

	float pulse = 0.88 + 0.12 * sin(TIME * 9.0);
	float alpha = clamp((outer * 0.95 + inner_ring * 0.85 + fill) * pulse, 0.0, 1.0) * ring_color.a;
	if (alpha < 0.02) {
		discard;
	}
	ALBEDO = mix(ring_color.rgb, vec3(1.0), inner_ring * 0.45);
	ALPHA = alpha;
}
