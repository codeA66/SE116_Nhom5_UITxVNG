// Vỏ mực bọc một con quái trong ký ức. Lúc hoá quái: vỏ kín rồi mực chảy tuột từ đầu xuống chân (drain), lộ màu thật bên dưới.
// Lúc chết: vỏ nứt ra ánh ấm từ bên trong (crack) rồi cháy tan từ chân lên (burn), linh hồn hiện ra.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled;

uniform vec4 ink_color : source_color = vec4(0.02, 0.026, 0.045, 1.0);
uniform vec4 rim_color : source_color = vec4(0.35, 0.95, 0.88, 1.0);
uniform vec4 heart_color : source_color = vec4(1.0, 0.74, 0.34, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.96, 0.8, 1.0);
// Chân và chiều cao con quái trong thế giới (code đặt lúc bắt đầu)
uniform float base_y = 0.0;
uniform float height = 1.6;
uniform float drain : hint_range(0.0, 1.0) = 0.0;
uniform float crack : hint_range(0.0, 1.0) = 0.0;
uniform float burn : hint_range(0.0, 1.0) = 0.0;
// Phình nhẹ để nằm trên lớp vật liệu gốc khi làm lớp phủ
uniform float grow : hint_range(0.0, 0.1) = 0.014;

varying vec3 v_world;

vec3 hash33(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

// Khoảng cách tới ranh giới giữa hai ô gần nhất: đường nứt sắc cạnh hợp với hình khối ít mặt
vec2 cells(vec3 p) {
	vec3 cell = floor(p);
	float first = 8.0;
	float second = 8.0;
	float id = 0.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 offset = vec3(float(x), float(y), float(z));
				vec3 point = hash33(cell + offset);
				float d = length(cell + offset + point - p);
				if (d < first) {
					second = first;
					first = d;
					id = point.x;
				} else if (d < second) {
					second = d;
				}
			}
		}
	}
	return vec2(second - first, id);
}

void vertex() {
	VERTEX += NORMAL * grow;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 cell = cells(v_world * 3.4);
	float h = clamp((v_world.y - base_y) / max(height, 0.01), 0.0, 1.0);
	float ragged = (cell.y - 0.5) * 0.3;
	if (h + ragged > 1.2 - drain * 1.4) {
		discard;
	}
	// Từng mảnh vỏ tan, mảnh gần chân trước
	float left = h * 0.55 + cell.y * 0.45 - (burn * 1.25 - 0.1);
	if (burn > 0.0 && left < 0.0) {
		discard;
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	vec3 color = ink_color.rgb + rim_color.rgb * rim * 0.55 * (1.0 - crack);
	color += rim_color.rgb * smoothstep(0.2, 0.0, 1.2 - drain * 1.4 - h - ragged) * step(0.001, drain) * 0.7;
	// Nứt lan từ ngực ra
	float reach = crack * 1.3 - abs(h - 0.55);
	float vein = (1.0 - smoothstep(0.03, 0.05 + crack * 0.16, cell.x)) * smoothstep(0.0, 0.25, reach);
	color = mix(color, mix(heart_color.rgb, hot_color.rgb, vein * crack), vein);
	color = mix(color, hot_color.rgb, smoothstep(0.22, 0.0, left) * step(0.001, burn));
	ALBEDO = color;
}
