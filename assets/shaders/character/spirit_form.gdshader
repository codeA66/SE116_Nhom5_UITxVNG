shader_type spatial;
// Hình hồn trong mờ, viền sáng, hiện dần từ dưới lên. unshaded: bản web biên dịch nhanh hơn hẳn shader có đèn.
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled;

uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform vec4 spirit_color : source_color = vec4(0.25, 0.72, 1.0, 1.0);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.5;
uniform float body_opacity : hint_range(0.0, 1.0) = 0.75;
uniform float rim_power : hint_range(0.5, 8.0) = 2.2;
uniform float rim_strength : hint_range(0.0, 4.0) = 0.8;
// 0 = chưa hiện, 1 = hiện đủ
uniform float shown : hint_range(0.0, 1.0) = 1.0;
// Cao độ thế giới của chân và chiều cao thân (m)
uniform float base_height = 0.0;
uniform float body_height = 2.6;

varying float world_height;

void vertex() {
	world_height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec4 base = texture(albedo_texture, UV) * albedo_color;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float height = clamp((world_height - base_height) / max(body_height, 0.01), 0.0, 1.0);
	float cut = shown * 1.3;
	float visible_part = 1.0 - smoothstep(cut - 0.3, cut, height);
	float edge = visible_part * (1.0 - visible_part) * 4.0;
	ALBEDO = mix(base.rgb, spirit_color.rgb, tint_amount) + spirit_color.rgb * (rim * rim_strength + edge);
	ALPHA = clamp(body_opacity + rim * 0.5, 0.0, 1.0) * visible_part;
}
