shader_type spatial;
render_mode diffuse_burley, specular_disabled, cull_disabled;

// Shader lông đỏ Đòn 2 Phase 3:
// - materialize_t (0 -> 1): hình thành từng phần từ cuống dưới (-0.64) cháy rực lên mũi (+0.64).
// - glow_hot (0 -> 1): rực sáng báo hiệu ngay trước khi phóng laser / lao xuyên đấu trường.
// - dissolve_t (0 -> 1): cháy tan thành tro khi kết thúc chiêu.
uniform float materialize_t : hint_range(0.0, 1.0) = 1.0;
uniform float glow_hot : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve_t : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_col;
varying vec3 v_local;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n00 = mix(hash31(i), hash31(i + vec3(1, 0, 0)), f.x);
	float n10 = mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), f.x);
	float n01 = mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), f.x);
	float n11 = mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), f.x);
	return mix(mix(n00, n10, f.y), mix(n01, n11, f.y), f.z);
}

void vertex() {
	v_col = COLOR;
	v_local = VERTEX;
}

void fragment() {
	if (materialize_t <= 0.001 || dissolve_t >= 0.999) {
		discard;
	}
	float height_t = clamp((v_local.y + 0.64) / 1.28, 0.0, 1.0);
	float n = noise3(v_local * 7.5 - vec3(0.0, TIME * 5.2, 0.0));
	float front = materialize_t * 1.22 - 0.10 - (height_t + (n - 0.5) * 0.14);
	if (front < 0.0) {
		discard;
	}

	float burn_edge = 0.0;
	if (materialize_t < 0.999) {
		burn_edge = 1.0 - smoothstep(0.0, 0.22, front);
	}
	if (dissolve_t > 0.001) {
		float d_cut = (1.0 - dissolve_t) * 1.24 - 0.12 - n;
		if (d_cut < 0.0) {
			discard;
		}
		burn_edge = max(burn_edge, 1.0 - smoothstep(0.0, 0.24, d_cut));
	}

	vec3 hot_orange = vec3(1.0, 0.44, 0.05);
	vec3 blazing_crimson = vec3(1.0, 0.14, 0.06);
	vec3 gold_core = vec3(1.0, 0.88, 0.34);

	float pulse = 0.88 + 0.12 * sin(TIME * 14.0);
	vec3 albedo = mix(v_col.rgb, blazing_crimson, glow_hot * 0.45);
	vec3 emission = v_col.rgb * mix(1.05, 2.05, glow_hot) * pulse;
	emission += mix(hot_orange, gold_core, burn_edge) * burn_edge * 2.2;
	emission += hot_orange * glow_hot * 0.65;

	ALBEDO = mix(albedo, gold_core * 0.75, burn_edge * 0.6);
	EMISSION = emission;
	ROUGHNESS = 0.82;
}
