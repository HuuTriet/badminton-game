shader_type canvas_item;

// Full-screen Anime Manga Radial Speedlines + Dramatic Vignette overlay for Ultimate Skills & Jump Smashes!
uniform vec4 line_color : source_color = vec4(1.0, 0.84, 0.24, 1.0);
uniform vec4 tint_color : source_color = vec4(1.0, 0.34, 0.10, 0.25);
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float line_density : hint_range(16.0, 120.0) = 56.0;
uniform float inner_radius : hint_range(0.15, 0.75) = 0.38;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	if (intensity <= 0.002) {
		COLOR = vec4(0.0);
	} else {
		vec2 p = UV - vec2(0.5);
		p.x *= 1.65; // aspect balance for 16:9
		float r = length(p);
		float ang = atan(p.y, p.x);

		// Crisp anime stepped speed spikes around screen perimeter
		float sector = floor((ang + 3.14159265) / 6.2831853 * line_density);
		float jitter = hash11(sector + floor(TIME * 22.0) * 0.13);
		float local_ang = fract((ang + 3.14159265) / 6.2831853 * line_density);

		float spike_width = mix(0.12, 0.38, jitter);
		float spike = 1.0 - smoothstep(spike_width * 0.35, spike_width, abs(local_ang - 0.5));
		float radial_start = inner_radius + jitter * 0.24;
		float radial_mask = smoothstep(radial_start, radial_start + 0.26, r);

		float lines = spike * radial_mask;
		float vig = smoothstep(0.45, 1.08, r);

		vec3 col = mix(tint_color.rgb, line_color.rgb, clamp(lines * 1.15, 0.0, 1.0));
		float a = (lines * 0.78 + vig * tint_color.a) * intensity;
		COLOR = vec4(col, clamp(a, 0.0, 0.92));
	}
}
