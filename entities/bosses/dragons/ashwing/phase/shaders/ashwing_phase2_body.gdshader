shader_type spatial;
render_mode diffuse_burley, specular_disabled, cull_disabled;

// Biến đổi toàn thân Ashwing Phase 2 lan dần từ ngực: tăng sáng cyan, phủ viền Fresnel khí lưu và vệt sóng quét.
uniform vec3 chest_world_pos = vec3(0.0, 3.4, 0.8);
uniform float reveal_radius = 0.0;
uniform float wave_active : hint_range(0.0, 1.0) = 0.0;
uniform float infusion_strength : hint_range(0.0, 1.0) = 1.0;
uniform vec3 rim_color : source_color = vec3(0.282, 0.949, 0.902);
uniform vec3 bright_color : source_color = vec3(0.88, 1.0, 0.99);
uniform float rim_strength : hint_range(0.0, 3.0) = 1.45;
uniform float body_cyan_sheen : hint_range(0.0, 1.5) = 0.45;

varying vec3 v_col;
varying vec3 v_world_pos;

void vertex() {
	v_col = COLOR.rgb;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = v_col;
	vec3 diff = v_world_pos - chest_world_pos;
	float dist = length(diff);
	float infused = (1.0 - smoothstep(reveal_radius - 1.05, reveal_radius + 0.35, dist)) * infusion_strength;
	float wave_band = exp(-pow((dist - reveal_radius) / 0.52, 2.0)) * wave_active;

	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndotv = clamp(abs(dot(n, v)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.15);
	float inner_rim = pow(1.0 - ndotv, 3.6);

	// Mạch dòng gió nhẹ trượt từ ngực ra cánh, chân và đuôi để thân rồng có sức sống liên tục mà vẫn giữ độ tương phản hình khối.
	float flow = 0.5 + 0.5 * sin(dist * 3.4 - TIME * 5.2 + v_world_pos.y * 1.4);
	float luma = dot(base, vec3(0.299, 0.587, 0.114));
	float pale_part = smoothstep(0.32, 0.72, luma);

	vec3 tinted_base = mix(base * vec3(0.95, 1.18, 1.34), vec3(0.09, 0.34, 0.44), body_cyan_sheen * 0.46);
	vec3 charged_albedo = mix(tinted_base, rim_color, (body_cyan_sheen * 0.24 + flow * 0.12) * infused);
	charged_albedo = mix(charged_albedo, bright_color, pale_part * 0.28 * infused);
	charged_albedo = mix(charged_albedo, rim_color, fresnel * 0.44 * infused);
	charged_albedo = mix(charged_albedo, bright_color, wave_band * 0.88);

	vec3 rim_emit = rim_color * fresnel * (rim_strength * 0.92) * infused;
	rim_emit += bright_color * inner_rim * (0.42 * rim_strength) * infused;
	vec3 body_emit = rim_color * (0.08 + 0.18 * flow) * body_cyan_sheen * infused;
	vec3 ridge_emit = rim_color * pale_part * 0.30 * infused;
	vec3 wave_emit = mix(rim_color, bright_color, wave_band) * wave_band * 2.1;

	ALBEDO = mix(base, charged_albedo, clamp(infused + wave_band, 0.0, 1.0));
	EMISSION = rim_emit + body_emit + ridge_emit + wave_emit;
	ROUGHNESS = mix(0.82, 0.48, infused);
}
