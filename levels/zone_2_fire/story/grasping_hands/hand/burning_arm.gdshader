// Cánh tay cháy: vỏ than nứt thành mảng, bên trong là dung nham. Dáng tay uốn trong shader nên một mesh dùng cho mọi tư thế:
// curl = quắp ngón (âm = xoè), lean = cả cẳng tay vươn về phía +Z. Lúc nào cũng cựa quậy nhẹ, không đứng đờ.
// Mesh: UV = (gốc ngón, độ dài tính từ gốc), UV2 = (nhịp riêng, 1 = ngón / 2 = ngón cái), màu đỏ = sắt và móng.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 crust_color : source_color = vec4(0.27, 0.12, 0.105, 1.0);
uniform vec4 iron_color : source_color = vec4(0.17, 0.12, 0.13, 1.0);
uniform vec4 seam_color : source_color = vec4(1.0, 0.24, 0.04, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.72, 0.32, 1.0);
/// Bàn tay đỏ rực còn cẳng tay là than: nhìn từ camera xa vẫn ra ngay hình bàn tay
uniform vec4 ember_color : source_color = vec4(0.86, 0.2, 0.05, 1.0);
uniform float seam_gain = 1.9;
uniform float finger_length = 0.75;
/// Độ cựa quậy khi đứng yên
uniform float writhe = 0.22;
instance uniform float heat : hint_range(0.0, 1.0) = 0.0;
instance uniform float fade : hint_range(0.0, 1.0) = 0.0;
instance uniform float curl = 0.0;
instance uniform float lean = 0.0;
instance uniform float phase = 0.0;

varying vec3 v_rest;
varying float v_iron;
varying float v_height;

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

// Khoảng cách tới ranh giới giữa hai mảng gần nhất: 0 = đúng khe nứt
float plates(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	float first = 8.0;
	float second = 8.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 g = vec3(float(x), float(y), float(z));
				vec3 d = g + hash3(cell + g) - f;
				float dist = dot(d, d);
				if (dist < first) {
					second = first;
					first = dist;
				} else if (dist < second) {
					second = dist;
				}
			}
		}
	}
	return sqrt(second) - sqrt(first);
}

// Uốn một đoạn thẳng đứng dài length_m thành cung tròn tổng góc angle quanh trục X, bẻ về +Z
void bend(inout vec3 p, inout vec3 n, float along, float angle, float length_m) {
	float k = angle / length_m;
	float a = k * along;
	float c = cos(a);
	float s = sin(a);
	vec2 centre = abs(k) < 0.001 ? vec2(along, 0.0) : vec2(sin(a) / k, (1.0 - c) / k);
	float across = p.z;
	p.y = centre.x - across * s;
	p.z = centre.y + across * c;
	n = vec3(n.x, n.y * c - n.z * s, n.y * s + n.z * c);
}

void vertex() {
	v_rest = VERTEX;
	v_iron = COLOR.r;
	float t = TIME * 3.1 + phase;
	float grip = curl + sin(t + UV2.x) * writhe * 0.7 + sin(t * 2.3 + UV2.x * 2.0) * writhe * 0.3;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	if (UV2.y > 1.5) {
		// Ngón cái khép vào lòng bàn tay
		vec3 base = vec3(0.26, 1.12, 0.03);
		float a = grip * 0.75;
		vec2 xz = p.xz - base.xz;
		p.xz = base.xz + vec2(xz.x * cos(a) - xz.y * sin(a), xz.x * sin(a) + xz.y * cos(a));
		n.xz = vec2(n.x * cos(a) - n.z * sin(a), n.x * sin(a) + n.z * cos(a));
	} else if (UV2.y > 0.5) {
		vec3 local = vec3(p.x, p.y - UV.x, p.z);
		// Phần bề dày nằm quanh trục ngón, UV.y là độ dài dọc ngón
		local.y -= UV.y;
		vec3 bent = local;
		bend(bent, n, UV.y, grip * 1.75, finger_length);
		bent.y += local.y;
		// Xoè thì các ngón dạt ra
		bent.x += sign(p.x) * max(-grip, 0.0) * UV.y * 0.35;
		p = bent + vec3(0.0, UV.x, 0.0);
	}
	float above = max(p.y, 0.0);
	if (above > 0.0) {
		bend(p, n, above, lean + sin(t * 0.7) * 0.07, 1.9);
		p.x += sin(t * 0.9 + 1.0) * 0.05 * above;
	}
	v_height = above;
	VERTEX = p;
	NORMAL = n;
}

void fragment() {
	// Tan thành mảnh từ khe nứt ra
	float gap = plates(v_rest * vec3(3.2, 2.6, 3.2) + 3.0);
	float chip = hash3(floor(v_rest * 9.0)).x;
	if (chip * 0.7 + gap * 0.6 < fade * 1.35) {
		discard;
	}
	vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	// Ánh lửa hắt từ miệng hố lên: mặt nhìn xuống và phần chân tay sáng nhất
	float from_pit = clamp(0.55 - world_normal.y * 0.55, 0.0, 1.0) * exp(-v_height * 1.5);
	float from_sky = 0.5 + 0.55 * clamp(dot(world_normal, normalize(vec3(0.35, 0.85, 0.4))), 0.0, 1.0);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	float breath = 0.78 + 0.22 * sin(TIME * 4.2 + phase + v_rest.y * 4.0);
	// Lòng bàn tay nóng nhất, càng ra đầu ngón càng nguội
	float core = exp(-pow((v_rest.y - 1.25) * 1.7, 2.0));
	float width = mix(0.035, 0.1, core) + heat * 0.12;
	float seam = 1.0 - smoothstep(width * 0.35, width, gap);
	float hot = seam * (0.45 + 0.65 * core + heat * 0.5) * breath;
	float hand = smoothstep(0.75, 1.15, v_rest.y);
	vec3 skin = mix(crust_color.rgb, ember_color.rgb * (1.0 + heat * 0.6), hand);
	vec3 body = mix(skin, iron_color.rgb, v_iron) * from_sky;
	body += seam_color.rgb * (from_pit * 1.1 + rim * (0.75 + 0.4 * heat) * breath);
	vec3 glow = mix(seam_color.rgb, hot_color.rgb, clamp(hot * 0.75 + heat * 0.25, 0.0, 1.0)) * seam_gain;
	vec3 colour = mix(body, glow, clamp(hot, 0.0, 1.0) * (1.0 - v_iron));
	colour += seam_color.rgb * heat * 0.35 * (1.0 - v_iron);
	ALBEDO = colour + hot_color.rgb * smoothstep(0.0, 0.3, fade) * (1.0 - fade) * 0.9;
}
