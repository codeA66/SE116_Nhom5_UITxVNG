// Chiếc đe và cây búa: sắt mang màu đỉnh, chỗ màu đỉnh có alpha (mặt đe) nóng đỏ theo heat. fade để đe hiện ra và tan đi
// cùng linh hồn ông gọi voi.
shader_type spatial;
render_mode cull_back;

uniform vec4 heat_color : source_color = vec4(1.0, 0.34, 0.07, 1.0);
uniform float heat_energy = 3.0;
instance uniform float heat : hint_range(0.0, 2.0) = 0.0;
instance uniform float fade : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_local;
varying float v_hot;

float hash3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }

void vertex() {
	v_local = VERTEX;
	v_hot = COLOR.a;
}

void fragment() {
	float n = hash3(floor(v_local * 14.0));
	if (n < fade * 1.02) {
		discard;
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.6;
	METALLIC = 0.1;
	// Viền ấm nhẹ: sàn khu Lửa rất tối, không có viền thì đe chìm hẳn
	EMISSION = heat_color.rgb * (heat * v_hot * heat_energy + rim * (0.12 + heat * 0.35)) + heat_color.rgb * smoothstep(0.12, 0.0, n - fade * 1.02) * step(0.001, fade) * 2.0;
}
