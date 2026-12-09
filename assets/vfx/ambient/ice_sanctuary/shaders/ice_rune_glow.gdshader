shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Vật liệu phát sáng nhịp nhẹ cho cổ tự Nordic và rãnh băng trung tâm đấu trường.
uniform vec4 core_color : source_color = vec4(0.14, 0.82, 1.00, 1.0);
uniform vec4 highlight_color : source_color = vec4(0.72, 0.96, 1.00, 1.0);
uniform float vertex_color_weight : hint_range(0.0, 1.0) = 0.65;
uniform float emission_strength : hint_range(0.0, 3.0) = 1.15;
uniform float pulse_speed : hint_range(0.0, 4.0) = 1.35;
uniform float pulse_amount : hint_range(0.0, 0.5) = 0.16;

varying vec3 v_world_pos;
varying vec3 v_color;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_color = COLOR.rgb;
}

void fragment() {
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.2);
	float pulse = 1.0 + pulse_amount * sin(TIME * pulse_speed + v_world_pos.x * 0.15 + v_world_pos.z * 0.15);
	vec3 base = mix(core_color.rgb, v_color, vertex_color_weight);

	ALBEDO = mix(base, highlight_color.rgb, fresnel * 0.45);
	ROUGHNESS = 0.18;
	SPECULAR = 0.68;
	EMISSION = mix(base, highlight_color.rgb, fresnel * 0.55) * emission_strength * pulse;
}
