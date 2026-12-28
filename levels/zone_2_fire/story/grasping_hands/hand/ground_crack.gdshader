// Sàn vỡ dưới bàn tay. progress: vết nứt gãy khúc lan ra báo trước chỗ tay sắp trồi (0 = chưa có, 1 = hết cỡ).
// open: miệng hố toác ra lúc tay đâm lên, thấy dung nham bên dưới.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;

uniform vec4 crack_color : source_color = vec4(1.0, 0.24, 0.04, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.66, 0.24, 1.0);
uniform vec4 char_color : source_color = vec4(0.02, 0.008, 0.01, 1.0);
uniform float gain = 1.7;
uniform float hole_radius = 0.36;
instance uniform float progress : hint_range(0.0, 1.0) = 0.0;
instance uniform float open : hint_range(0.0, 1.5) = 0.0;
instance uniform float phase = 0.0;

vec2 hash2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i).x, hash2(i + vec2(1.0, 0.0)).x, f.x), mix(hash2(i + vec2(0.0, 1.0)).x, hash2(i + vec2(1.0, 1.0)).x, f.x), f.y);
}

// x = khoảng cách tới khe giữa hai mảnh, yz = tâm mảnh
vec3 shards(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	float first = 8.0;
	float second = 8.0;
	vec2 centre = vec2(0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 g = vec2(float(x), float(y));
			vec2 at = g + hash2(cell + g);
			float d = length(at - f);
			if (d < first) {
				second = first;
				first = d;
				centre = cell + at;
			} else if (d < second) {
				second = d;
			}
		}
	}
	return vec3(second - first, centre);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 q = p + (vec2(vnoise2(p * 5.0 + phase), vnoise2(p * 5.0 - phase)) - 0.5) * 0.12;
	vec3 s = shards(q * 2.5 + phase * 3.0);
	// Vỡ theo từng mảnh chứ không theo vòng tròn: mảnh nào xa thì nứt sau
	float shard_r = length((s.yz - phase * 3.0) / 2.5) * 0.6 + r * 0.4;
	float live = smoothstep(0.0, 0.12, progress * (0.72 + 0.28 * hash2(s.yz).x) - shard_r) * (1.0 - smoothstep(0.82, 0.98, r));
	float width = mix(0.1, 0.03, clamp(r / max(progress, 0.01), 0.0, 1.0));
	float line = (1.0 - smoothstep(width * 0.4, width, s.x)) * live;
	float pulse = 0.72 + 0.28 * sin(TIME * 11.0 + phase + r * 6.0);
	// Miệng hố răng cưa theo mảnh vỡ
	float edge = hole_radius * open * (0.82 + 0.4 * vnoise2(vec2(atan(p.y, p.x) * 2.6 + phase, 0.0)));
	float hole = smoothstep(0.02, -0.02, r - edge);
	float lava = vnoise2(p * 6.0 + vec2(TIME * 0.5, phase)) * 0.6 + vnoise2(p * 13.0 - TIME * 0.6) * 0.4;
	float depth = clamp(1.0 - r / max(edge, 0.01), 0.0, 1.0);
	vec3 pit = mix(char_color.rgb, mix(crack_color.rgb, core_color.rgb, lava), smoothstep(0.0, 0.5, depth + lava * 0.35 - 0.12)) * gain;
	float scorch = (1.0 - smoothstep(0.15, 1.0, r / max(progress, 0.01))) * 0.62 * step(0.01, progress);
	// Quầng nóng hắt lên mặt sàn quanh hố
	float halo = exp(-r * r * 5.0) * (0.22 * progress + 0.35 * open);
	vec3 light = mix(crack_color.rgb, core_color.rgb, line * (1.0 - r) * 0.7) * line * gain * pulse + crack_color.rgb * halo;
	light += char_color.rgb * scorch;
	ALBEDO = mix(light, pit, hole);
	ALPHA = clamp(max(max(scorch, line), hole), 0.0, 1.0);
}
