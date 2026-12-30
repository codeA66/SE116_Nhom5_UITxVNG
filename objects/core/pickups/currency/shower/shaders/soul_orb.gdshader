shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// Đốm Ngọc Hồn: cùng một họ với viên ngọc quái thường rơi (lõi trắng, thân hồng).
// Tự phát sáng nên nổi như nhau ở mọi map, không cần đèn.

varying float glint;

void vertex() {
	glint = INSTANCE_CUSTOM.x;
}

void fragment() {
	// 0 ở tâm, 1 ở mép
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float edge = sqrt(1.0 - facing * facing);
	vec3 hue = COLOR.rgb;
	vec3 pale = mix(hue, vec3(1.0, 0.95, 0.93), 0.45);
	vec3 color = mix(vec3(1.0), pale, smoothstep(0.1, 0.42, edge));
	color = mix(color, hue, smoothstep(0.38, 0.72, edge));

	ALBEDO = mix(color, vec3(1.0), clamp(glint, 0.0, 1.0) * 0.45);
}
