// Mây khối dựng sẵn trong model (MeshInstance thường, không MultiMesh): tô màu theo độ cao + hướng nắng,
// viền sáng khi ngược nắng, mép hoà vào màu trời, trôi nhẹ trên GPU.
// Khác cloud_puff_3d: không cần INSTANCE_CUSTOM hay vertex color, nên dùng thẳng cho mây xuất từ Blender (Hub).
// Opaque + unshaded: không tốn bóng đổ, không trong suốt, an toàn cho WebGL2.
shader_type spatial;
render_mode unshaded, cull_disabled;

group_uniforms colors;
uniform vec3 shadow_color : source_color = vec3(0.33, 0.27, 0.45);
uniform vec3 mid_color : source_color = vec3(0.78, 0.52, 0.55);
uniform vec3 lit_color : source_color = vec3(1.0, 0.76, 0.52);
uniform vec3 rim_color : source_color = vec3(1.0, 0.9, 0.7);
uniform vec3 horizon_color : source_color = vec3(0.93, 0.6, 0.48);

group_uniforms lighting;
// Hướng TỚI mặt trời (world). Phải khớp DirectionalLight Sun của cảnh vì shader unshaded không đọc đèn.
uniform vec3 sun_direction = vec3(0.45, 0.41, 0.79);
// Mây thấp nhất / cao nhất (world Y): dưới tối, đỉnh đón nắng
uniform float base_y = -36.0;
uniform float top_y = -18.0;
uniform float height_weight : hint_range(0.0, 1.0) = 0.55;
uniform float sun_wrap : hint_range(0.0, 1.0) = 0.45;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.65;
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;
// Mép mây (nhìn xiên) ngả về màu trời để viền khối mềm, không cắt cứng trên nền
uniform float edge_soften : hint_range(0.0, 1.0) = 0.3;

group_uniforms distance;
uniform float horizon_fade_start : hint_range(20.0, 600.0) = 160.0;
uniform float horizon_fade_end : hint_range(40.0, 900.0) = 420.0;
uniform float horizon_fade_max : hint_range(0.0, 1.0) = 0.85;

group_uniforms drift;
uniform float drift_amp : hint_range(0.0, 4.0) = 0.6;
uniform float drift_speed : hint_range(0.0, 2.0) = 0.25;
// Tần số pha theo vị trí: thấp để các đỉnh của cùng một cụm lệch pha rất ít, cụm trôi nguyên khối không méo
uniform float drift_scale : hint_range(0.0, 0.5) = 0.04;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ph = dot(wp.xz, vec2(drift_scale, drift_scale * 0.7));
	float t = TIME * drift_speed;
	vec3 off = vec3(sin(t + ph), cos(t * 0.8 + ph * 1.3) * 0.35, cos(t * 0.9 + ph)) * drift_amp;
	// Biển mây phẳng ở đáy đứng yên, chỉ các cụm phía trên trôi
	off *= smoothstep(base_y - 1.0, base_y + 2.0, wp.y);
	// Mây Hub không xoay/scale: cộng thẳng vào toạ độ local, tránh inverse() mỗi đỉnh
	VERTEX += off;
	v_world_pos = wp + off;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_world_normal);
	if (!FRONT_FACING) {
		n = -n;
	}
	vec3 s = length(sun_direction) > 0.0001 ? normalize(sun_direction) : vec3(0.0, 1.0, 0.0);
	vec3 v = normalize(CAMERA_POSITION_WORLD - v_world_pos);

	float h = smoothstep(base_y, max(top_y, base_y + 0.1), v_world_pos.y);
	float ndl = clamp(dot(n, s) * (1.0 - sun_wrap) + sun_wrap, 0.0, 1.0);
	float shade = clamp(h * height_weight + ndl * (1.0 - height_weight) + n.y * 0.1, 0.0, 1.0);
	vec3 col = mix(shadow_color, mid_color, smoothstep(0.15, 0.55, shade));
	col = mix(col, lit_color, smoothstep(0.5, 0.95, shade));

	// Viền bạc: mạnh khi người xem nhìn về phía mặt trời (mây ngược sáng), yếu khi nắng sau lưng
	float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), rim_power);
	float backlit = clamp(dot(-v, s) * 0.5 + 0.5, 0.0, 1.0);
	col = mix(col, rim_color, fres * (0.35 + 0.65 * backlit) * rim_strength);
	col = mix(col, horizon_color, fres * edge_soften);

	float dist = length(v_world_pos.xz - CAMERA_POSITION_WORLD.xz);
	float far_t = smoothstep(horizon_fade_start, max(horizon_fade_end, horizon_fade_start + 1.0), dist);
	ALBEDO = mix(col, horizon_color, far_t * horizon_fade_max);
}
