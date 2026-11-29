shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform sampler2D lava_pattern : source_color, filter_linear_mipmap, repeat_enable;
uniform float environment_heat : hint_range(0.0, 1.0) = 0.18;
uniform int surface_kind = 0;

const int CASCADE = 1;
const int FURNACE = 2;
const vec3 BASALT = vec3(0.025, 0.012, 0.018);
const vec3 EMBER_RED = vec3(0.58, 0.047, 0.010);
const vec3 FLAME_ORANGE = vec3(1.0, 0.23, 0.025);
const vec3 HOT_GOLD = vec3(1.0, 0.72, 0.24);

void fragment() {
	float heat = environment_heat;
	float time = TIME * 0.44;
	float glow;
	float core;

	if (surface_kind == FURNACE) {
		// Khe lò nóng nhất ở lõi và giữ nhịp lửa riêng theo vị trí.
		float flicker = 0.84 + 0.16 * sin(time * 8.0 + UV.y * 19.0 + UV.x * 13.0);
		glow = flicker;
		core = 0.72 + 0.28 * sin(time * 4.0 + UV.y * 23.0);
	} else {
		vec2 flow = vec2(0.020, -0.010);
		float low = 0.055;
		if (surface_kind == CASCADE) {
			// UV đứng của thác tăng theo cao độ, nên họa tiết trôi từ máng xuống hồ.
			flow = vec2(0.004, 0.23);
			low = 0.14;
		}
		vec2 drift_uv = UV + flow * time;
		drift_uv.x += 0.018 * sin(drift_uv.y * 11.0 + time * 1.5);
		float ink = texture(lava_pattern, drift_uv).r;
		glow = smoothstep(low, 0.61, ink);
		core = smoothstep(0.36, 0.71, ink);
	}

	vec3 hot = mix(EMBER_RED, FLAME_ORANGE, heat);
	hot = mix(hot, HOT_GOLD, core * heat * 0.84);
	ALBEDO = mix(BASALT, hot * 0.52, glow);
	ROUGHNESS = 0.91;
	EMISSION = hot * glow * mix(0.20, 1.42, heat);
}
