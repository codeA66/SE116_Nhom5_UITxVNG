shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(0.90, 0.99, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(0.15, 0.78, 0.95, 1.0);
uniform float alpha_scale : hint_range(0.0, 1.5) = 0.0;
uniform float wave_phase : hint_range(0.0, 1.0) = 0.0;
uniform float is_ring : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	if (alpha_scale <= 0.005) {
		discard;
	}
	float v = 0.0;
	if (is_ring > 0.5) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		if (r > 1.0) {
			discard;
		}
		float angle = atan(p.y, p.x);
		float main_band = 1.0 - smoothstep(0.015, 0.09, abs(r - 0.89));
		float inner_band = (1.0 - smoothstep(0.015, 0.075, abs(r - 0.72))) * 0.45;
		float spikes = 0.65 + 0.35 * sin(angle * 18.0 + wave_phase * 8.0);
		v = max(main_band, inner_band) * spikes * (1.0 - smoothstep(0.93, 1.0, r));
	} else {
		float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 2.1);
		float bands = 0.6 + 0.4 * sin(UV.y * 26.0 - wave_phase * TAU * 2.0);
		v = fresnel * bands;
	}
	float alpha = v * alpha_scale;
	if (alpha < 0.015) {
		discard;
	}
	ALBEDO = mix(rim_color.rgb, core_color.rgb, clamp(v * 1.25, 0.0, 1.0));
	ALPHA = clamp(alpha, 0.0, 1.0);
}
