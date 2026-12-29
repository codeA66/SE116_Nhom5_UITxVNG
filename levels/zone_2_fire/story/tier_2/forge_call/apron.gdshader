// Tạp dề da treo trên tường. Màu đỉnh: rgb = màu da, a = chỗ đung đưa được (0 ở móc, 1 ở gấu). kick = vừa có tiếng búa.
shader_type spatial;
render_mode cull_disabled;

uniform vec4 leather : source_color = vec4(1.0, 0.86, 0.74, 1.0);
// Phòng trong tháp gần như đen: da tự sáng một chút thì mới thấy cả dãy
uniform float glow = 0.34;
uniform vec4 ember : source_color = vec4(1.0, 0.4, 0.12, 1.0);
instance uniform float kick : hint_range(0.0, 2.0) = 0.0;

varying float v_tint;

void vertex() {
	float seed = fract(sin(float(INSTANCE_ID) * 78.23) * 43.7);
	v_tint = 0.75 + seed * 0.45;
	float loose = COLOR.a * COLOR.a;
	float t = TIME * 5.2 + seed * 1.6;
	VERTEX.x += loose * (sin(t) * 0.17 * kick + sin(TIME * 0.8 + seed * 6.28) * 0.012);
	VERTEX.z += loose * abs(sin(t * 0.8)) * 0.2 * kick;
}

void fragment() {
	vec3 skin = COLOR.rgb * leather.rgb * v_tint;
	ALBEDO = skin;
	ROUGHNESS = 0.9;
	EMISSION = skin * glow + ember.rgb * COLOR.a * kick * 0.16;
}
