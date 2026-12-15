shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float charge_level : hint_range(0.0, 1.0) = 0.0;
uniform float implode_progress : hint_range(0.0, 1.0) = 0.0;
uniform float glint_progress : hint_range(0.0, 1.0) = 0.0;
uniform float clock = 0.0;
uniform float quad_scale = 3.8;
uniform vec4 core_color : source_color = vec4(2.1, 1.95, 1.25, 1.0);
uniform vec4 gold_color : source_color = vec4(1.65, 0.86, 0.08, 1.0);
uniform vec4 orange_color : source_color = vec4(1.15, 0.24, 0.01, 1.0);

void vertex() {
	// Billboard quay thẳng về camera và đẩy nhẹ về phía mắt để không bị đầu/ngà che khuất.
	vec3 cam_pos = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 billboard_pos = cam_pos + vec3(VERTEX.x, VERTEX.y, 0.35) * vec3(quad_scale, quad_scale, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(billboard_pos, 1.0);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float angle = atan(p.y, p.x);

	// 1. Năng lượng dung nham tụ vào đầu vòi: quầng cam cháy -> lõi vàng rực -> tia xoáy hút vào tâm.
	float c = clamp(charge_level, 0.0, 1.0);
	float swirl_a = sin(angle * 6.0 - clock * 14.0 + r * 9.0) * 0.5 + 0.5;
	float swirl_b = sin(angle * 4.0 + clock * 10.0 - r * 6.0) * 0.5 + 0.5;
	float energy_threads = pow(swirl_a * 0.65 + swirl_b * 0.35, 2.2) * smoothstep(0.62, 0.06, r);
	float tighten_r = mix(0.42, 0.14, c);
	float tighten_ring = exp(-pow((r - tighten_r) * 16.0, 2.0)) * (0.45 + 0.55 * swirl_a);
	float outer_aura = exp(-r * r * mix(10.0, 6.5, c));
	float inner_orb = exp(-r * r * mix(26.0, 13.0, c));

	vec3 col = orange_color.rgb * (outer_aura * 0.85 + energy_threads * (0.65 + 0.55 * c) + tighten_ring * 0.7);
	col = mix(col, gold_color.rgb, clamp(inner_orb * (0.55 + 0.65 * c) + tighten_ring * c * 0.75, 0.0, 1.0));
	col += core_color.rgb * exp(-r * r * 42.0) * c * 0.75;
	float alpha = clamp((outer_aura * 0.72 + energy_threads * 0.55 + tighten_ring * 0.72 + inner_orb * 0.65) * smoothstep(0.0, 0.12, c), 0.0, 0.96);

	// 2. Nhịp hút chảy ngược khi nạp đầy: 2 vòng nén siết mạnh vào tâm + tia năng lượng hội tụ.
	if (implode_progress > 0.001) {
		float im = clamp(implode_progress, 0.0, 1.0);
		float ring1_r = mix(0.94, 0.08, im * im);
		float ring2_r = mix(0.66, 0.04, clamp(im * 1.15 - 0.10, 0.0, 1.0));
		float implode_ring1 = exp(-pow((r - ring1_r) * 18.0, 2.0));
		float implode_ring2 = exp(-pow((r - ring2_r) * 24.0, 2.0)) * 0.85;
		float inward_rays = pow(abs(sin(angle * 5.0 + clock * 4.0)), 6.0) * smoothstep(0.92, 0.08, r) * (1.0 - im * 0.45);
		float snap_core = exp(-r * r * mix(22.0, 7.5, im)) * im;
		float im_a = clamp((implode_ring1 + implode_ring2 + inward_rays * 0.65 + snap_core) * sin(min(im, 0.98) * 3.141593), 0.0, 1.0);
		vec3 im_col = mix(gold_color.rgb, core_color.rgb, clamp(snap_core + implode_ring2 * 0.75, 0.0, 1.0));
		col = mix(col, im_col, clamp(im_a, 0.0, 1.0));
		alpha = max(alpha, im_a);
	}

	// 3. Tia chói sao 4 cánh bén gắt ở nhịp cuối ngay trước khi quật vòi.
	if (glint_progress > 0.001) {
		float g = clamp(glint_progress, 0.0, 1.0);
		float spike_env = pow(max(sin(g * 3.141593), 0.0), 0.45);
		vec2 ap = abs(p);
		float blade_h = exp(-ap.y * 30.0) * smoothstep(0.98, 0.03, ap.x);
		float blade_v = exp(-ap.x * 30.0) * smoothstep(0.98, 0.03, ap.y);
		vec2 diag = abs(vec2(p.x + p.y, p.x - p.y) * 0.707107);
		float blade_d1 = exp(-diag.y * 36.0) * smoothstep(0.44, 0.02, diag.x);
		float blade_d2 = exp(-diag.x * 36.0) * smoothstep(0.44, 0.02, diag.y);
		float star = clamp((blade_h + blade_v) * 1.15 + (blade_d1 + blade_d2) * 0.48, 0.0, 1.6);
		float star_halo = exp(-min(ap.x, ap.y) * 12.0) * smoothstep(0.92, 0.05, max(ap.x, ap.y)) * 0.55;
		float shock_ring_r = mix(0.08, 0.80, g);
		float shock_ring = exp(-pow((r - shock_ring_r) * 18.0, 2.0)) * (1.0 - g * 0.7);
		float flash_core = exp(-r * r * 18.0);

		vec3 glint_col = mix(orange_color.rgb, gold_color.rgb, clamp(star_halo + shock_ring + star * 0.5, 0.0, 1.0));
		glint_col = mix(glint_col, core_color.rgb, clamp(star * 0.85 + flash_core, 0.0, 1.0));
		float glint_a = clamp((star * 1.05 + star_halo * 0.65 + flash_core + shock_ring * 0.82) * spike_env, 0.0, 1.0);
		col = mix(col, glint_col, clamp(glint_a, 0.0, 1.0));
		alpha = max(alpha, glint_a);
	}

	alpha *= smoothstep(1.0, 0.82, r);
	if (alpha < 0.01) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
