shader_type spatial;
// Lưỡi kiếm phát sáng kiểu "đèn LED" (tham khảo Death's Door): lưỡi bỏ chi tiết texture, lõi sáng chạy giữa lưỡi,
// viền màu bão hoà; độ sáng vượt 1.0 để glow của khu toả quầng. Chuôi và đốc giữ texture gốc.
// Dùng chung cho mọi kiếm cùng model KayKit sword_1handed: mỗi kiếm chỉ đổi màu trong ShaderMaterial.
render_mode cull_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
// Toạ độ model: lưỡi bẹt theo trục X, chạy theo trục Y từ đỉnh đốc lên mũi
uniform float blade_start = 0.37;
uniform float blade_tip = 1.42;
uniform float blade_half_width = 0.157;
// Texel bão hoà màu hơn mức này (chuôi da...) không phát sáng dù nằm trong vùng lưỡi
uniform float saturation_cutoff = 0.3;
// Bề rộng lõi so với nửa bề rộng lưỡi
uniform float core_ratio = 0.32;
uniform vec3 core_color : source_color = vec3(1.0, 0.95, 0.78);
uniform vec3 rim_color : source_color = vec3(1.0, 0.32, 0.04);
uniform float core_gain = 2.4;
uniform float rim_gain = 2.3;
uniform float pulse_speed = 2.2;
uniform float pulse_amount = 0.15;

varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec3 tex = texture(albedo_texture, UV).rgb;
	float hi = max(max(tex.r, tex.g), tex.b);
	float lo = min(min(tex.r, tex.g), tex.b);
	float saturation = hi > 0.001 ? (hi - lo) / hi : 0.0;
	float along = clamp((local.y - blade_start) / (blade_tip - blade_start), 0.0, 1.0);
	float mask = smoothstep(blade_start - 0.01, blade_start + 0.01, local.y)
			* (1.0 - smoothstep(saturation_cutoff, saturation_cutoff + 0.12, saturation));
	// Lưỡi thu nhỏ về mũi: lõi co theo để mũi vẫn có lõi sáng
	float half_width = blade_half_width * (1.0 - smoothstep(0.75, 1.0, along) * 0.85);
	float across = abs(local.x) / max(half_width, 0.005);
	float core = 1.0 - smoothstep(core_ratio * 0.7, core_ratio, across);
	float pulse = 1.0 + pulse_amount * sin(TIME * pulse_speed - along * 6.0);
	vec3 glow = mix(rim_color * rim_gain, core_color * core_gain, core) * pulse;
	ALBEDO = mix(tex, vec3(0.0), mask);
	EMISSION = glow * mask;
	ROUGHNESS = 0.5;
}
