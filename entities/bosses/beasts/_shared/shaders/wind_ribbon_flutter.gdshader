shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, blend_mix;

uniform vec4 base_color : source_color = vec4(0.86, 0.98, 0.97, 1.0);
uniform vec4 glow_color : source_color = vec4(0.20, 0.94, 0.88, 1.0);
uniform float emission_strength = 0.85;
uniform float alpha_amount : hint_range(0.0, 1.0) = 0.84;
uniform float flutter_amp = 0.08;
uniform float flutter_speed = 4.6;
uniform float flutter_freq = 7.5;
uniform float wave_origin_uv = 0.0;

void vertex() {
	// UV.x = 0 tại điểm gắn vào thân/vòng, tăng dần ra đầu dải để gốc đứng yên còn đuôi bay phấp phới
	float dist_factor = abs(UV.x - wave_origin_uv);
	float phase = TIME * flutter_speed - UV.x * flutter_freq + VERTEX.x * 2.5;
	float wave = sin(phase) * flutter_amp * dist_factor;
	float wave2 = cos(phase * 1.45 + 1.1) * flutter_amp * 0.45 * dist_factor;
	VERTEX += NORMAL * wave + vec3(wave2, wave * 0.35, wave2);
}

void fragment() {
	float edge = smoothstep(0.0, 0.16, UV.y) * smoothstep(1.0, 0.84, UV.y);
	float tip_fade = 1.0 - smoothstep(0.84, 1.0, UV.x) * 0.35;
	float shimmer = 0.82 + 0.18 * sin(UV.x * 12.0 - TIME * flutter_speed * 1.4);
	ALBEDO = base_color.rgb;
	ROUGHNESS = 0.38;
	EMISSION = glow_color.rgb * emission_strength * shimmer;
	ALPHA = clamp(alpha_amount * mix(0.62, 1.0, edge) * tip_fade, 0.0, 1.0);
}
