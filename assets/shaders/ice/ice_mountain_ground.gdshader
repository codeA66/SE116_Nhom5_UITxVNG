shader_type spatial;
render_mode world_vertex_coords;
// Shader nền núi tuyết & đá lộ thiên theo world-space cho Map Băng (GL Compatibility).

uniform vec4 snow_color : source_color = vec4(0.27, 0.34, 0.42, 1.0);
uniform vec4 snow_alt_color : source_color = vec4(0.23, 0.30, 0.38, 1.0);
uniform vec4 rock_color : source_color = vec4(0.15, 0.20, 0.26, 1.0);
uniform vec4 rock_shadow_color : source_color = vec4(0.11, 0.15, 0.20, 1.0);
uniform float rock_amount : hint_range(0.0, 1.0, 0.02) = 0.26;
uniform float drift_strength : hint_range(0.0, 0.5, 0.02) = 0.14;
uniform float roughness_snow : hint_range(0.2, 1.0, 0.02) = 0.90;
uniform float roughness_rock : hint_range(0.2, 1.0, 0.02) = 0.86;

varying vec3 world_pos;
varying vec3 world_nrm;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), f.x),
		mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	world_pos = VERTEX;
	world_nrm = NORMAL;
}

void fragment() {
	vec2 p = world_pos.xz;
	// Mảng tuyết & đá núi tự nhiên đa tần số, không chia ô gạch
	float macro = noise2(p * 0.11);
	float detail = noise2(p * 0.37 + vec2(macro * 1.3, -macro * 0.9));
	float fbm = macro * 0.68 + detail * 0.32;

	// Vệt tuyết bị gió núi thổi xiên nhẹ
	vec2 wind_uv = vec2(p.x * 0.85 + p.y * 0.52, -p.x * 0.52 + p.y * 0.85);
	float wind_streak = noise2(vec2(wind_uv.x * 0.18, wind_uv.y * 0.62));

	float snow_blend = smoothstep(0.32, 0.72, wind_streak * 0.65 + detail * 0.35);
	vec3 snow_col = mix(snow_alt_color.rgb, snow_color.rgb, snow_blend);
	snow_col *= 1.0 + (wind_streak - 0.5) * drift_strength;

	// Vùng đá núi lộ thiên tại các điểm fbm thấp
	float rock_thresh = clamp(rock_amount * 1.15, 0.05, 0.85);
	float snow_mask = smoothstep(rock_thresh - 0.08, rock_thresh + 0.08, fbm);
	vec3 exposed_rock = mix(rock_shadow_color.rgb, rock_color.rgb, smoothstep(0.25, 0.75, detail));

	vec3 top_col = mix(exposed_rock, snow_col, snow_mask);
	float top_facing = smoothstep(0.45, 0.72, world_nrm.y);
	vec3 side_col = mix(rock_shadow_color.rgb, rock_color.rgb, smoothstep(0.2, 0.8, noise2(vec2(world_pos.x + world_pos.z, world_pos.y) * 0.45)));

	ALBEDO = mix(side_col, top_col, top_facing);
	ROUGHNESS = mix(roughness_rock, roughness_snow, snow_mask * top_facing);
	SPECULAR = 0.07;
}
