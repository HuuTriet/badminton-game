shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// Soft volumetric arena spotlight shaft descending from overhead stadium floodlights!
uniform vec4 beam_color : source_color = vec4(0.95, 0.97, 1.0, 0.11);

void fragment() {
	// Cone / Cylinder UV.y: 0 = top lamp, 1 = bottom floor fade
	float v_fade = smoothstep(0.0, 0.14, UV.y) * (1.0 - smoothstep(0.45, 1.0, UV.y));
	float ndv = abs(dot(NORMAL, VIEW));
	float edge_soft = pow(clamp(ndv, 0.0, 1.0), 1.65);
	float shimmer = 0.92 + 0.08 * sin(TIME * 1.4 + UV.x * 12.0 + UV.y * 4.0);
	float a = v_fade * edge_soft * beam_color.a * shimmer;
	ALBEDO = beam_color.rgb * a;
	ALPHA = a;
}
