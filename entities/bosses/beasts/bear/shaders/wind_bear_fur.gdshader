shader_type spatial;
render_mode cull_disabled;

// Chuyển bộ lông gấu gốc (tọa độ local Y theo đơn vị cm: ~0 bàn chân -> ~340 bờm vai)
// sang bảng màu Thần Thú Mây Đền Trời: chân xanh thông đậm -> bờm vai mây trắng bạc + móng vuốt ngọc phát sáng!
uniform vec4 color_paw : source_color = vec4(0.04, 0.11, 0.17, 1.0);
uniform vec4 color_leg : source_color = vec4(0.08, 0.28, 0.33, 1.0);
uniform vec4 color_mid : source_color = vec4(0.48, 0.66, 0.70, 1.0);
uniform vec4 color_mane : source_color = vec4(0.86, 0.92, 0.93, 1.0);
uniform vec4 color_claw : source_color = vec4(0.55, 0.96, 0.90, 1.0);
uniform vec4 color_spirit_glow : source_color = vec4(0.14, 0.92, 0.82, 1.0);
uniform float y_min = 40.0;
uniform float y_max = 265.0;
uniform float spirit_boost : hint_range(0.0, 2.0) = 0.0;
uniform float claw_boost : hint_range(0.0, 2.5) = 0.0;

varying vec3 local_pos;
varying vec4 v_col;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
		f.z
	);
}

void vertex() {
	local_pos = VERTEX;
	v_col = COLOR;
}

void fragment() {
	// Giữ lại cấu trúc sáng-tối của đỉnh gốc (mũi đen, mắt, mõm, kẽ răng) từ vertex color.
	float cmax = max(v_col.r, max(v_col.g, v_col.b));
	float cmin = min(v_col.r, min(v_col.g, v_col.b));
	float sat = (cmax > 0.001) ? (cmax - cmin) / cmax : 0.0;
	float val = cmax;

	// Chuyển bậc màu mây tự nhiên theo chiều cao local_pos.y (bám vĩnh viễn theo bộ lông ở mọi animation!)
	float wisp = (noise3(local_pos * 0.018) - 0.5) * 46.0;
	float h = clamp((local_pos.y + wisp - y_min) / max(y_max - y_min, 1.0), 0.0, 1.0);

	vec3 fur_col = mix(color_paw.rgb, color_leg.rgb, smoothstep(0.05, 0.40, h));
	fur_col = mix(fur_col, color_mid.rgb, smoothstep(0.40, 0.70, h));
	fur_col = mix(fur_col, color_mane.rgb, smoothstep(0.70, 0.92, h));

	float shade_mul = mix(0.32, 1.20, clamp((val - 0.04) / 0.58, 0.0, 1.0));
	vec3 shaded_fur = fur_col * mix(1.0, shade_mul, 0.78);

	// Tách móng vuốt & răng nanh (độ bão hòa thấp, độ sáng khá cao) để tạo móng linh gió ngọc lam!
	float claw_mask = (1.0 - smoothstep(0.18, 0.36, sat)) * smoothstep(0.35, 0.56, val);
	vec3 final_albedo = mix(shaded_fur, color_claw.rgb, claw_mask);

	float low_paw = 1.0 - smoothstep(24.0, 62.0, local_pos.y);
	float claw_emit = claw_mask * low_paw * (1.25 + claw_boost * 1.9);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.8);
	float rim_emit = fresnel * (0.24 + spirit_boost * 0.75);

	ALBEDO = final_albedo;
	ROUGHNESS = 0.66;
	METALLIC = 0.04;
	EMISSION = color_spirit_glow.rgb * (claw_emit + rim_emit);
}
