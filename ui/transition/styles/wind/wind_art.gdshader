shader_type canvas_item;
uniform float camera_drift = 0.0;

float patch(vec2 uv, vec2 center, vec2 radius) {
	vec2 p = (uv - center) / radius;
	return 1.0 - smoothstep(0.15, 1.0, dot(p, p));
}

void fragment() {
	vec2 uv = UV;
	vec2 sample_uv = uv;
	// Chân cầu dịch rõ hơn dãy núi xa để giữ phối cảnh khi máy quay trôi.
	float depth = smoothstep(0.37, 0.92, uv.y);
	float edge = smoothstep(0.0, 0.10, uv.x) * (1.0 - smoothstep(0.90, 1.0, uv.x));
	sample_uv.x -= camera_drift * mix(0.006, 0.023, depth) * edge;
	float cloud = patch(uv, vec2(0.76, 0.72), vec2(0.30, 0.21));
	float veil = 0.085 * cloud * smoothstep(-0.3, 0.95, sin(uv.x * 20.0 - TIME * 1.4 + uv.y * 9.0));
	vec3 art = texture(TEXTURE, sample_uv).rgb;
	art = mix(art, vec3(0.76, 0.86, 0.84), veil);
	COLOR = vec4(art, COLOR.a);
}
