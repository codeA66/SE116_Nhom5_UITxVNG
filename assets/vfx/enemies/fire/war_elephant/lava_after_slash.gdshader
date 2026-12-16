shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 core_color : source_color = vec4(1.95, 1.68, 0.82, 1.0);
uniform vec4 hot_color : source_color = vec4(1.52, 0.74, 0.05, 1.0);
uniform vec4 body_color : source_color = vec4(1.12, 0.22, 0.01, 1.0);
uniform vec4 edge_color : source_color = vec4(0.32, 0.04, 0.01, 1.0);

uniform float clock = 0.0;
uniform float progress = 0.0;
uniform float dissolve = 0.0;
uniform float opacity = 1.0;

uniform float reach = 5.4;
uniform float forward_offset = 0.85;
uniform float inner_ratio = 0.42;
uniform float arc_radians = 2.88;
uniform float sweep_sign = 1.0;
uniform float tilt_radians = 0.19;
uniform float echo_scale = 0.86;
uniform float echo_height = 0.24;
uniform float echo_delay = 0.025;
uniform float sweep_duration = 0.09;
uniform float hold_duration = 0.09;
uniform float release_duration = 0.24;

varying float v_kind;
varying float v_strand;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	return noise2d(p) * 0.62 + noise2d(p * 2.13 + vec2(5.2, 1.3)) * 0.38;
}

void vertex() {
	v_kind = UV2.y;
	v_strand = UV2.x;
	float u = UV.x;
	float side = UV.y;
	float angle = (u - 0.5) * arc_radians * sweep_sign;
	vec3 p = vec3(0.0);

	if (v_kind > 1.5) {
		float tip_u = clamp(progress * 1.15, 0.0, 1.0);
		float a = (tip_u - 0.5) * arc_radians * sweep_sign;
		float tip_r = reach * 0.90;
		p = vec3(sin(a) * tip_r, 0.10, cos(a) * tip_r + forward_offset);
		float fsize = 0.85 * (1.0 - smoothstep(0.55, 1.0, tip_u));
		p += vec3((u - 0.5) * fsize, (side - 0.5) * fsize, 0.0);
	} else if (v_kind > 0.5) {
		float seed = fract(v_strand * 0.618034);
		float speed_seed = mix(0.7, 1.4, fract(v_strand * 0.381966));
		float phase = clamp(seed * 0.88 + clock * 0.45 * speed_seed, 0.0, 1.0);
		float a = (phase - 0.5) * arc_radians * sweep_sign;
		float radial_out = mix(0.66, 1.08, fract(v_strand * 0.7548)) + clock * 1.35 * speed_seed;
		float r = reach * radial_out;
		float y_arc = sin(v_strand * 1.9 + clock * 5.0) * 0.32 + clock * 0.65 * speed_seed;
		p = vec3(sin(a) * r, y_arc, cos(a) * r + forward_offset);
		float esize = 0.17 * (1.0 - clamp(dissolve * 0.75, 0.0, 1.0));
		p += vec3((u - 0.5) * esize, (side - 0.5) * esize, (side - 0.5) * esize);
	} else {
		float echo = step(0.5, v_strand);
		float stroke_scale = reach * mix(1.0, echo_scale, echo);
		float taper = pow(max(sin(u * 3.141593), 0.0), 0.55);
		float base_inner = mix(inner_ratio, inner_ratio + 0.16, echo);
		float r = 1.0 - (1.0 - base_inner) * taper * (1.0 - side);
		float tongue = pow(max(sin(u * 6.283185 * 7.0 + sin(u * 11.0)), 0.0), 3.0);
		r += tongue * 0.085 * taper * side;
		float blade_depth = mix(0.32, 0.18, echo);
		p = vec3(sin(angle) * r, (side - 0.5) * blade_depth * taper, cos(angle) * r) * stroke_scale;
		p.z += forward_offset;
		p.y += echo * echo_height;
		p.y += p.x * sin(tilt_radians) * sweep_sign * mix(1.0, -0.85, echo);
		p.y += sin(u * 17.0 - clock * 12.0) * 0.07 * sin(side * 3.141593);
	}
	VERTEX = p;
}

void fragment() {
	float aa = max(fwidth(UV.y), 0.002);
	float alpha = 0.0;
	vec3 col = hot_color.rgb;

	if (v_kind > 1.5) {
		vec2 q = abs(UV - vec2(0.5));
		float star = min(q.x + q.y * 3.2, q.y + q.x * 3.2);
		alpha = (1.0 - smoothstep(0.14, 0.22, star)) * (1.0 - step(sweep_duration, clock));
		col = core_color.rgb;
	} else if (v_kind > 0.5) {
		vec2 q = abs(UV - vec2(0.5));
		alpha = (1.0 - smoothstep(0.32, 0.48, q.x + q.y)) * (1.0 - step(fract(v_strand * 0.2917), dissolve));
		col = mix(hot_color.rgb, core_color.rgb, fract(v_strand * 0.67));
	} else {
		float echo = step(0.5, v_strand);
		float local_age = max(clock - echo * echo_delay, 0.0);
		float stroke_progress = clamp(local_age / max(sweep_duration, 0.001), 0.0, 1.0);
		float stroke_dissolve = clamp((local_age - sweep_duration - hold_duration) / max(release_duration, 0.001), 0.0, 1.0);

		float head = min((1.0 - pow(1.0 - stroke_progress, 4.0)) * 1.05, 1.0);
		alpha = 1.0 - smoothstep(head - aa * 2.0, head + aa * 2.0, UV.x);

		float flow = fbm(vec2(UV.x * 8.5 - clock * 3.4, UV.y * 3.6 + echo * 1.7));
		float ridge = 1.0 - abs(flow * 2.0 - 1.0);
		float drift = sin(UV.x * 13.0 - clock * 9.0) * 0.045;
		float tongue_edge = 0.05 + max(sin(UV.x * 22.0 - clock * 7.5), 0.0) * 0.08;
		alpha *= smoothstep(tongue_edge - aa, tongue_edge + aa, UV.y + drift * (1.0 - UV.y));
		alpha *= 1.0 - smoothstep(1.0 - aa * 2.0, 1.0, UV.y);

		float erode = UV.y * 0.62 + UV.x * 0.22 + flow * 0.28 + sin(UV.x * 21.0 + echo * 2.0) * 0.06;
		alpha *= smoothstep(stroke_dissolve * 1.28 - 0.03, stroke_dissolve * 1.28 + 0.03, erode + 0.14);

		// Dải dung nham tương phản rõ: viền xỉ sẫm -> thân cam nóng có gân chảy -> dải vàng rực -> cạnh cắt trắng-vàng bén.
		float heat = UV.y * 0.56 + flow * 0.34 + pow(ridge, 2.5) * 0.18 + (1.0 - stroke_dissolve) * 0.08;
		col = mix(edge_color.rgb, body_color.rgb, smoothstep(0.14, 0.36, heat));
		col = mix(col, hot_color.rgb, smoothstep(0.52, 0.80, heat));
		col = mix(col, core_color.rgb, smoothstep(0.84, 0.98, heat + smoothstep(0.86, 0.98, UV.y) * 0.24));
		float outer_rim = smoothstep(0.065, 0.012, abs(UV.y - 0.965));
		col = mix(col, core_color.rgb, outer_rim * (1.0 - stroke_dissolve) * 0.85);
		if (echo > 0.5) {
			col = mix(body_color.rgb, hot_color.rgb, smoothstep(0.50, 0.88, UV.y + flow * 0.2));
			alpha *= 0.85;
		}
	}

	if (alpha < 0.01) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha * opacity;
}
