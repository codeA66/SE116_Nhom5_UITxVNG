shader_type canvas_item;
uniform float travel_phase = 0.0;
uniform float drift_speed = 0.24;

void fragment() {
	// Lớp sương gần lướt nhanh hơn cầu và che cú nối của vòng lặp.
	vec2 uv = UV;
	float x = uv.x + TIME * drift_speed;
	float crest = 0.78 + 0.058 * sin(x * 13.0) + 0.034 * sin(x * 27.0 + 2.1);
	float bank = smoothstep(crest - 0.10, crest + 0.14, uv.y);
	float veil = smoothstep(0.79, 0.97, travel_phase);
	float crossing = smoothstep(0.24, 0.90, uv.x) * exp(-12.0 * abs(uv.y - 0.43));
	COLOR = vec4(vec3(0.94, 0.91, 0.81), COLOR.a * min(0.76, 0.38 * bank + 0.63 * crossing * veil));
}
