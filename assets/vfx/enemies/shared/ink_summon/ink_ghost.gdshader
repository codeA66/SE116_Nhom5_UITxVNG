// Bóng quái bằng mực: (1) đắp từ chân lên tới reveal_y, mép đắp gợn theo nhiễu và ánh tím;
// (2) rã theo nhiễu khi dissolve tăng 0 → 1 để lộ màu thật bên dưới (dùng làm material_overlay ở bước này).
// Đỉnh phình nhẹ theo pháp tuyến để nằm trên lớp vật liệu gốc, không z-fighting khi làm overlay.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;

uniform vec4 ink_color : source_color = vec4(0.02, 0.02, 0.035, 1.0);
uniform vec4 edge_color : source_color = vec4(0.72, 0.6, 1.0, 1.0);
// Viền tím mảnh quanh dáng bóng (nhìn xiên) để bóng đen không chìm vào sàn tối
uniform float silhouette_rim : hint_range(0.0, 1.0) = 0.55;
// Độ cao thế giới của mép đắp: phía trên chưa có mực
uniform float reveal_y = 1000.0;
uniform float edge_width : hint_range(0.01, 1.0) = 0.16;
// 0 = mực phủ kín, 1 = rã hết
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float noise_scale : hint_range(0.5, 20.0) = 4.0;
uniform float grow : hint_range(0.0, 0.1) = 0.012;

varying vec3 v_world;

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), u.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), u.x), u.y);
	float b = mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), u.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), u.x), u.y);
	return mix(a, b, u.z);
}

void vertex() {
	VERTEX += NORMAL * grow;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n = vnoise3(v_world * noise_scale) * 0.65 + vnoise3(v_world * noise_scale * 2.3) * 0.35;
	float front = reveal_y + (n - 0.5) * edge_width * 2.0;
	if (v_world.y > front || n < dissolve) {
		discard;
	}
	float form_edge = smoothstep(front - edge_width, front, v_world.y);
	float dissolve_edge = dissolve > 0.001 ? 1.0 - smoothstep(dissolve, dissolve + 0.1, n) : 0.0;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * silhouette_rim;
	ALBEDO = mix(ink_color.rgb, edge_color.rgb, clamp(max(max(form_edge, dissolve_edge), fres), 0.0, 1.0));
}
