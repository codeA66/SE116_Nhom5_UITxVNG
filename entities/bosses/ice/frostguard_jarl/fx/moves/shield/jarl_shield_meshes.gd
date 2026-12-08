class_name JarlShieldMeshes
extends RefCounted
## Bộ mesh và vật liệu dùng chung (cache static) cho các hiệu ứng Khiên Băng:
## - Mũi lao băng pha lê đa diện sắc nét cho 10 tia băng phản công
## - Vỏ nón xé gió bám quanh từng tia lao băng
## - Mũi cày khí băng chữ V bọc trước mặt khiên khi thực hiện đòn Húc Khiên
## - Hạt lấp lánh sao 4 cánh cho hào quang khiên và vệt sao của 10 tia băng

const ICE_WEAPON_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/ice_crystal_weapon.gdshader")
const TETHER_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/jarl_ice_tether.gdshader")

static var _lance_mesh: ArrayMesh
static var _lance_cone_mesh: ArrayMesh
static var _charge_plow_mesh: ArrayMesh
static var _lance_crystal_mat: ShaderMaterial
static var _lance_cone_mat: ShaderMaterial
static var _sparkle_tex: ImageTexture
static var _sparkle_mat: StandardMaterial3D
static var _shield_halo_mesh: ArrayMesh
static var _shield_halo_mat: StandardMaterial3D


static func get_lance_mesh() -> ArrayMesh:
	if _lance_mesh == null:
		_lance_mesh = _build_lance_mesh()
	return _lance_mesh


static func get_lance_cone_mesh() -> ArrayMesh:
	if _lance_cone_mesh == null:
		_lance_cone_mesh = _build_slipstream_cone(0.32, 0.03, 1.85, 10)
	return _lance_cone_mesh


static func get_charge_plow_mesh() -> ArrayMesh:
	if _charge_plow_mesh == null:
		_charge_plow_mesh = _build_charge_plow_mesh(3.1, 2.55, 2.35)
	return _charge_plow_mesh


static func get_shield_halo_mesh() -> ArrayMesh:
	if _shield_halo_mesh == null:
		_shield_halo_mesh = _build_halo_disc_mesh(1.22, 16)
	return _shield_halo_mesh


static func get_lance_crystal_material() -> ShaderMaterial:
	if _lance_crystal_mat == null:
		_lance_crystal_mat = ShaderMaterial.new()
		_lance_crystal_mat.shader = ICE_WEAPON_SHADER
		_lance_crystal_mat.set_shader_parameter(&"vertex_color_weight", 0.78)
		_lance_crystal_mat.set_shader_parameter(&"deep_color", Color(0.012, 0.12, 0.46, 1.0))
		_lance_crystal_mat.set_shader_parameter(&"core_color", Color(0.14, 0.68, 1.0, 1.0))
		_lance_crystal_mat.set_shader_parameter(&"edge_color", Color(0.92, 0.99, 1.0, 1.0))
		_lance_crystal_mat.set_shader_parameter(&"fresnel_power", 2.1)
		_lance_crystal_mat.set_shader_parameter(&"fresnel_strength", 1.95)
		_lance_crystal_mat.set_shader_parameter(&"emission_strength", 0.72)
		_lance_crystal_mat.set_shader_parameter(&"glow_boost", 0.55)
		_lance_crystal_mat.set_shader_parameter(&"sparkle_strength", 1.65)
		_lance_crystal_mat.set_shader_parameter(&"aura_pulse", 0.55)
		_lance_crystal_mat.set_shader_parameter(&"conjure_min_y", -1.0)
		_lance_crystal_mat.set_shader_parameter(&"conjure_max_y", 1.0)
		_lance_crystal_mat.set_shader_parameter(&"conjure_progress", 1.0)
	return _lance_crystal_mat


static func get_lance_cone_material() -> ShaderMaterial:
	if _lance_cone_mat == null:
		_lance_cone_mat = ShaderMaterial.new()
		_lance_cone_mat.shader = TETHER_SHADER
		_lance_cone_mat.set_shader_parameter(&"mode", 1)
		_lance_cone_mat.set_shader_parameter(&"deep_color", Color(0.04, 0.34, 0.88, 1.0))
		_lance_cone_mat.set_shader_parameter(&"body_color", Color(0.24, 0.84, 1.0, 1.0))
		_lance_cone_mat.set_shader_parameter(&"core_color", Color(0.96, 1.0, 1.0, 1.0))
		_lance_cone_mat.set_shader_parameter(&"intensity", 1.95)
	return _lance_cone_mat


static func get_sparkle_texture() -> ImageTexture:
	if _sparkle_tex == null:
		# Vẽ họa tiết sao lấp lánh 4 cánh sắc nét + nhân tròn sáng rực (32x32).
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for py: int in range(32):
			for px: int in range(32):
				var u := (float(px) + 0.5) / 16.0 - 1.0
				var v := (float(py) + 0.5) / 16.0 - 1.0
				var ax := absf(u)
				var av := absf(v)
				var r := sqrt(u * u + v * v)
				var core := clampf(1.0 - r * 1.45, 0.0, 1.0)
				var cross_h := clampf(1.0 - av * 7.5, 0.0, 1.0) * clampf(1.0 - ax * 1.02, 0.0, 1.0)
				var cross_v := clampf(1.0 - ax * 7.5, 0.0, 1.0) * clampf(1.0 - av * 1.02, 0.0, 1.0)
				var a := clampf(pow(core, 1.6) * 0.95 + maxf(cross_h, cross_v) * 0.92, 0.0, 1.0)
				img.set_pixel(px, py, Color(1.0, 1.0, 1.0, a))
		_sparkle_tex = ImageTexture.create_from_image(img)
	return _sparkle_tex


static func get_sparkle_material() -> StandardMaterial3D:
	if _sparkle_mat == null:
		_sparkle_mat = StandardMaterial3D.new()
		_sparkle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_sparkle_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_sparkle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_sparkle_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_sparkle_mat.no_depth_test = false
		_sparkle_mat.albedo_texture = get_sparkle_texture()
		_sparkle_mat.albedo_color = Color(0.74, 0.96, 1.0, 0.95)
	return _sparkle_mat


static func get_shield_halo_material() -> StandardMaterial3D:
	if _shield_halo_mat == null:
		_shield_halo_mat = StandardMaterial3D.new()
		_shield_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_sparkle_mat = get_sparkle_material()
		_shield_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_shield_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shield_halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_shield_halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_shield_halo_mat.vertex_color_use_as_albedo = true
		_shield_halo_mat.albedo_color = Color(0.45, 0.90, 1.0, 0.34)
	return _shield_halo_mat


## Dựng mũi lao băng pha lê đa diện hướng dọc trục +Z (mũi nhọn +Z = 1.05, đuôi -Z = -0.92 + 4 cánh vây băng).
static func _build_lance_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()

	var c_deep := Color(0.02, 0.16, 0.56, 1.0)
	var c_mid := Color(0.16, 0.72, 1.0, 1.0)
	var c_tip := Color(0.95, 0.99, 1.0, 1.0)

	var tip := Vector3(0.0, 0.0, 1.08)
	var tail := Vector3(0.0, 0.0, -0.92)
	var z_fore := 0.28
	var z_aft := -0.34
	var fore_ring: Array[Vector3] = []
	var aft_ring: Array[Vector3] = []
	for s: int in range(6):
		var a := float(s) * TAU / 6.0
		# Nén nhẹ chiều Y để mũi lao có dáng lưỡi giáo dẹp sắc bén như pha lê cắt gió.
		var rx_f := 0.20 if (s % 3 == 0) else 0.145
		var ry_f := 0.135
		var rx_a := 0.12 if (s % 3 == 0) else 0.085
		var ry_a := 0.082
		fore_ring.append(Vector3(cos(a) * rx_f, sin(a) * ry_f, z_fore))
		aft_ring.append(Vector3(cos(a) * rx_a, sin(a) * ry_a, z_aft))

	for s: int in range(6):
		var s2 := (s + 1) % 6
		var col_f := c_tip if (s % 2 == 0) else c_mid
		var col_m := c_mid if (s % 2 == 0) else c_deep
		_append_tri(verts, normals, colors, uvs, fore_ring[s], tip, fore_ring[s2], col_f, c_tip, col_f)
		_append_tri(verts, normals, colors, uvs, aft_ring[s], fore_ring[s], fore_ring[s2], c_deep, col_m, col_m)
		_append_tri(verts, normals, colors, uvs, aft_ring[s], fore_ring[s2], aft_ring[s2], c_deep, col_m, c_deep)
		_append_tri(verts, normals, colors, uvs, tail, aft_ring[s], aft_ring[s2], c_deep, c_deep, c_deep)

	# Hai cánh vây băng vát xuôi về sau hai bên hông (+X/-X) tăng silhouette rõ rệt khi nhìn chéo từ trên cao.
	for side: float in [-1.0, 1.0]:
		var f_root_f := Vector3(side * 0.12, 0.0, 0.18)
		var f_root_b := Vector3(side * 0.07, 0.0, -0.44)
		var f_tip := Vector3(side * 0.36, 0.0, -0.48)
		var f_top := Vector3(side * 0.16, 0.055, -0.18)
		var f_bot := Vector3(side * 0.16, -0.055, -0.18)
		if side > 0.0:
			_append_tri(verts, normals, colors, uvs, f_root_f, f_top, f_tip, c_mid, c_tip, c_tip)
			_append_tri(verts, normals, colors, uvs, f_top, f_root_b, f_tip, c_tip, c_deep, c_tip)
			_append_tri(verts, normals, colors, uvs, f_root_f, f_tip, f_bot, c_mid, c_tip, c_deep)
			_append_tri(verts, normals, colors, uvs, f_bot, f_tip, f_root_b, c_deep, c_tip, c_deep)
		else:
			_append_tri(verts, normals, colors, uvs, f_root_f, f_tip, f_top, c_mid, c_tip, c_tip)
			_append_tri(verts, normals, colors, uvs, f_top, f_tip, f_root_b, c_tip, c_tip, c_deep)
			_append_tri(verts, normals, colors, uvs, f_root_f, f_bot, f_tip, c_mid, c_deep, c_tip)
			_append_tri(verts, normals, colors, uvs, f_bot, f_root_b, f_tip, c_deep, c_deep, c_tip)

	var arrs: Array = []
	arrs.resize(Mesh.ARRAY_MAX)
	arrs[Mesh.ARRAY_VERTEX] = verts
	arrs[Mesh.ARRAY_NORMAL] = normals
	arrs[Mesh.ARRAY_COLOR] = colors
	arrs[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
	return mesh


static func _append_tri(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	colors: PackedColorArray,
	uvs: PackedVector2Array,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	c0: Color,
	c1: Color,
	c2: Color
) -> void:
	var n := (p2 - p0).cross(p1 - p0).normalized()
	if n.is_zero_approx():
		n = Vector3.UP
	verts.append(p0)
	verts.append(p1)
	verts.append(p2)
	normals.append(n)
	normals.append(n)
	normals.append(n)
	colors.append(c0)
	colors.append(c1)
	colors.append(c2)
	uvs.append(Vector2(0.0, clampf((p0.z + 1.0) * 0.5, 0.0, 1.0)))
	uvs.append(Vector2(0.5, clampf((p1.z + 1.0) * 0.5, 0.0, 1.0)))
	uvs.append(Vector2(1.0, clampf((p2.z + 1.0) * 0.5, 0.0, 1.0)))


## Vỏ nón xé gió rỗng ôm quanh tia lao băng (UV.y = 1 ở mũi +Z, UV.y = 0 ở đuôi -Z).
static func _build_slipstream_cone(back_r: float, tip_r: float, length: float, segs: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var rings := 4
	for r_idx: int in range(rings + 1):
		var v := float(r_idx) / float(rings)
		var z := lerpf(-length * 0.55, length * 0.45, v)
		var rad := lerpf(back_r, tip_r, pow(v, 0.85))
		for s: int in range(segs + 1):
			var u := float(s) / float(segs)
			var ang := u * TAU
			verts.append(Vector3(cos(ang) * rad, sin(ang) * rad * 0.72, z))
			uvs.append(Vector2(u, v))
	var stride := segs + 1
	for r_idx: int in range(rings):
		for s: int in range(segs):
			var a := r_idx * stride + s
			var b := a + 1
			var c := a + stride
			var d := c + 1
			indices.append_array([a, b, c, b, d, c])
	var arrs: Array = []
	arrs.resize(Mesh.ARRAY_MAX)
	arrs[Mesh.ARRAY_VERTEX] = verts
	arrs[Mesh.ARRAY_TEX_UV] = uvs
	arrs[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
	return mesh


## Mũi cày gió băng hình nêm chữ V ôm trước mặt khiên khi gấu lao Húc Khiên (UV.y = 1 mũi +Z, UV.y = 0 cánh sau -Z).
static func _build_charge_plow_mesh(width: float, height: float, depth: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var segs_x := 10
	var segs_z := 4
	var half_w := width * 0.5
	var half_h := height * 0.5
	for iz: int in range(segs_z + 1):
		var v := float(iz) / float(segs_z)
		for ix: int in range(segs_x + 1):
			var u := float(ix) / float(segs_x)
			var ang := lerpf(-PI * 0.48, PI * 0.48, u)
			var spread := lerpf(1.0, 0.16, pow(v, 0.92))
			var x := sin(ang) * half_w * spread
			var y := lerpf(-half_h * 0.45, half_h * 0.62, cos(ang) * 0.5 + 0.5) * lerpf(1.0, 0.25, v)
			var z := lerpf(-depth * 0.45, depth * 0.55, v) - (1.0 - cos(ang)) * depth * 0.36 * (1.0 - v * 0.5)
			verts.append(Vector3(x, y, z))
			uvs.append(Vector2(u, v))
	var stride := segs_x + 1
	for iz: int in range(segs_z):
		for ix: int in range(segs_x):
			var a := iz * stride + ix
			var b := a + 1
			var c := a + stride
			var d := c + 1
			indices.append_array([a, b, c, b, d, c])
	var arrs: Array = []
	arrs.resize(Mesh.ARRAY_MAX)
	arrs[Mesh.ARRAY_VERTEX] = verts
	arrs[Mesh.ARRAY_TEX_UV] = uvs
	arrs[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
	return mesh


## Đĩa hào quang băng mềm đặt sau tâm khiên (tâm sáng, rìa tan dần alpha = 0).
static func _build_halo_disc_mesh(radius: float, segs: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	verts.append(Vector3.ZERO)
	colors.append(Color(0.85, 0.98, 1.0, 0.85))
	for i: int in range(segs + 1):
		var a := float(i) * TAU / float(segs)
		verts.append(Vector3(cos(a) * radius * 0.78, sin(a) * radius * 1.06, 0.0))
		colors.append(Color(0.18, 0.72, 1.0, 0.0))
	for i: int in range(segs):
		indices.append_array([0, i + 1, i + 2])
	var arrs: Array = []
	arrs.resize(Mesh.ARRAY_MAX)
	arrs[Mesh.ARRAY_VERTEX] = verts
	arrs[Mesh.ARRAY_COLOR] = colors
	arrs[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
	return mesh
