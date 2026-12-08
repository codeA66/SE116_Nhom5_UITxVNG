shader_type spatial;
// Shader ván gỗ cầu núi tuyết theo tọa độ cục bộ của cầu để ván luôn chạy ngang (GL Compatibility).

uniform vec4 wood_color : source_color = vec4(0.21, 0.145, 0.10, 1.0);
uniform vec4 wood_alt_color : source_color = vec4(0.175, 0.12, 0.085, 1.0);
uniform vec4 seam_color : source_color = vec4(0.085, 0.06, 0.045, 1.0);
uniform vec4 snow_frost_color : source_color = vec4(0.29, 0.37, 0.46, 1.0);
uniform float plank_width : hint_range(0.25, 1.5, 0.05) = 0.55;
uniform float gap_width : hint_range(0.01, 0.12, 0.005) = 0.045;
uniform float frost_edge : hint_range(0.0, 0.8, 0.02) = 0.28;

varying vec3 local_pos;
varying vec3 local_nrm;
varying vec3 world_seed;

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
	local_pos = VERTEX;
	local_nrm = NORMAL;
	world_seed = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Ván gỗ xếp ngang qua chiều rộng cầu (chia ván theo trục Z cục bộ)
	float plank_idx = floor(local_pos.z / plank_width);
	float plank_uv = fract(local_pos.z / plank_width);
	float edge = min(plank_uv, 1.0 - plank_uv);
	float aa = max(fwidth(edge), 0.004);
	float plank_mask = smoothstep(gap_width - aa, gap_width + aa, edge);

	float h = hash21(vec2(plank_idx, floor(world_seed.x * 0.25 + world_seed.z * 0.25)));
	float grain = noise2(vec2(local_pos.x * 1.4 + h * 7.0, local_pos.z * 6.5));
	vec3 timber = mix(wood_alt_color.rgb, wood_color.rgb, step(0.45, h));
	timber *= 0.88 + 0.22 * grain;

	vec3 deck_col = mix(seam_color.rgb, timber, plank_mask);

	// Tuyết đọng nhẹ rải rác ở 2 mép cầu & khe ván
	float edge_snow = smoothstep(1.3, 3.2, abs(local_pos.x)) * frost_edge * 2.2;
	float frost_noise = noise2(world_seed.xz * 0.65);
	float snow_mask = clamp(smoothstep(0.55 - edge_snow, 0.85 - edge_snow, frost_noise), 0.0, 0.82);
	float top_facing = smoothstep(0.45, 0.75, local_nrm.y);

	vec3 top_col = mix(deck_col, snow_frost_color.rgb, snow_mask * top_facing);
	vec3 side_col = wood_alt_color.rgb * 0.72;

	ALBEDO = mix(side_col, top_col, top_facing);
	ROUGHNESS = mix(0.84, 0.91, snow_mask * top_facing);
	SPECULAR = 0.06;
}
