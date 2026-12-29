// Tiếng ngân thấy được: một gợn sáng loang trên sàn, theo sau là hai gợn mảnh hơn và vệt nóng tàn dần. Mép gợn lay theo nhiễu
// nên giống hơi nóng rung chứ không phải vòng tròn compa.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 ring_color : source_color = vec4(1.0, 0.42, 0.1, 1.0);
uniform vec4 crest_color : source_color = vec4(1.0, 0.82, 0.5, 1.0);
uniform float thickness : hint_range(0.005, 0.5) = 0.028;
uniform float strength = 1.7;
instance uniform float progress : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float crest(float r, float at, float width) {
	float d = (r - at) / width;
	return exp(-d * d);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float wave = (vnoise(normalize(p + 1e-4) * 4.0 + progress * 2.0) - 0.5) * 0.045 * progress;
	float edge = progress * 0.93 + wave;
	float first = crest(r, edge, thickness);
	float rest = crest(r, edge * 0.8, thickness * 0.7) * 0.45 + crest(r, edge * 0.62, thickness * 0.6) * 0.22;
	float heat = smoothstep(edge - 0.5, edge, r) * step(r, edge) * (0.1 + 0.16 * vnoise(p * 9.0 - progress * 3.0));
	float left = pow(1.0 - progress, 1.6);
	ALBEDO = (mix(ring_color.rgb, crest_color.rgb, first) * first + ring_color.rgb * (rest + heat)) * left * strength;
}
