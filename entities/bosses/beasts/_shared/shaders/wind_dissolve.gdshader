shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Shader tan biến xác Phong Tê: giữ màu đỉnh gốc của model, tan mềm từ dưới lên với viền phát sáng xanh-trắng.
uniform float dissolve_progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 edge_color : source_color = vec4(0.68, 0.98, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.96, 1.0, 1.0, 1.0);
uniform float edge_width : hint_range(0.02, 0.35) = 0.14;
uniform float edge_emission = 3.2;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.45;
uniform float metallic_value : hint_range(0.0, 1.0) = 0.14;
uniform bool use_vertex_color = true;
uniform vec4 base_albedo : source_color = vec4(0.18, 0.88, 0.90, 1.0);

varying vec3 local_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float n = noise3(local_pos * 2.4 + vec3(0.0, -TIME * 0.85, 0.0)) * 0.65
		+ noise3(local_pos * 5.2 + vec3(0.0, -TIME * 1.4, 0.0)) * 0.35;
	// Tan ưu tiên nhẹ từ thân dưới lên nhưng vẫn lốm đốm mịn trên toàn bề mặt.
	float height_bias = clamp((local_pos.y + 0.4) * 0.14, 0.0, 0.32);
	float threshold = n * 0.72 + height_bias;
	float cut = dissolve_progress * (1.0 + edge_width);

	if (threshold < cut - edge_width) {
		discard;
	}

	float edge = 1.0 - smoothstep(cut - edge_width, cut, threshold);
	float body_fade = 1.0 - smoothstep(0.65, 1.0, dissolve_progress);

	vec3 base_col = use_vertex_color ? COLOR.rgb : base_albedo.rgb;
	vec3 glow_col = mix(edge_color.rgb, core_color.rgb, clamp(edge * 1.25, 0.0, 1.0));

	ALBEDO = mix(base_col, glow_col, edge * 0.75);
	ROUGHNESS = roughness_value;
	METALLIC = metallic_value;
	EMISSION = glow_col * (edge * edge_emission + dissolve_progress * 0.45);
	ALPHA = clamp(max(body_fade, edge * 0.95) * (1.0 - smoothstep(0.92, 1.0, dissolve_progress)), 0.0, 1.0);
}
