class_name JarlXRiftMeshes
extends RefCounted
## Kho mesh & vật liệu dùng chung cho đòn song dao rạch vết nứt không gian chữ X (JarlXRift).
## Tái sử dụng tài nguyên tĩnh giúp giảm cấp phát khi vết nứt phóng hàng loạt tia băng liên tục.

const X_RIFT_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/daggers/dual_x_rift/jarl_x_rift.gdshader")
const IMPACT_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/jarl_ice_impact.gdshader")

static var _quad_mesh: QuadMesh
static var _ground_glow_mesh: PlaneMesh
static var _dash_cone_mesh: CylinderMesh
static var _orbit_tooth_mesh: ArrayMesh
static var _bolt_core_mat: ShaderMaterial
static var _bolt_cone_mat: ShaderMaterial
static var _orbit_crystal_mat: ShaderMaterial


static func get_quad_mesh() -> QuadMesh:
	if _quad_mesh == null:
		_quad_mesh = QuadMesh.new()
		_quad_mesh.size = Vector2(2.0, 2.0)
	return _quad_mesh


static func get_ground_glow_mesh() -> PlaneMesh:
	if _ground_glow_mesh == null:
		_ground_glow_mesh = PlaneMesh.new()
		_ground_glow_mesh.size = Vector2(2.0, 2.0)
	return _ground_glow_mesh


static func get_dash_cone_mesh() -> CylinderMesh:
	if _dash_cone_mesh == null:
		# Đáy rộng nằm ở +Y (UV.y=0 sáng ôm quanh thân vết nứt khi xoay +PI/2 quanh X hướng +Z)
		# và vuốt nhọn thành đuôi sao chổi mảnh về -Y (-Z phía sau đường lao).
		_dash_cone_mesh = CylinderMesh.new()
		_dash_cone_mesh.top_radius = 1.55
		_dash_cone_mesh.bottom_radius = 0.14
		_dash_cone_mesh.height = 6.8
		_dash_cone_mesh.radial_segments = 16
		_dash_cone_mesh.rings = 1
		_dash_cone_mesh.cap_top = false
		_dash_cone_mesh.cap_bottom = false
	return _dash_cone_mesh


## Răng tinh thể băng sắc góc cạnh bay lơ lửng bám dọc 4 cánh chữ X để vết nứt có khối 3D rõ ở mọi góc nhìn.
static func get_orbit_tooth_mesh() -> ArrayMesh:
	if _orbit_tooth_mesh != null:
		return _orbit_tooth_mesh
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()

	var tip_top := Vector3(0.0, 0.72, 0.0)
	var tip_bot := Vector3(0.0, -0.34, 0.0)
	var mid_pts: Array[Vector3] = [
		Vector3(0.20, 0.10, 0.0),
		Vector3(0.0, 0.12, 0.14),
		Vector3(-0.20, 0.08, 0.0),
		Vector3(0.0, 0.10, -0.14),
	]
	var c_bright := Color(0.84, 0.98, 1.0, 1.0)
	var c_mid := Color(0.18, 0.76, 1.0, 1.0)
	var c_deep := Color(0.04, 0.26, 0.72, 1.0)

	for i: int in range(4):
		var p_a: Vector3 = mid_pts[i]
		var p_b: Vector3 = mid_pts[(i + 1) % 4]
		var col_top := c_bright if (i % 2 == 0) else c_mid
		var col_bot := c_mid if (i % 2 == 0) else c_deep
		var tris: Array = [
			[p_b, tip_top, p_a, col_top],
			[p_a, tip_bot, p_b, col_bot],
		]
		for tri: Array in tris:
			var v0: Vector3 = tri[0]
			var v1: Vector3 = tri[1]
			var v2: Vector3 = tri[2]
			var col: Color = tri[3]
			var n: Vector3 = (v2 - v0).cross(v1 - v0).normalized()
			if n.is_zero_approx():
				n = Vector3.UP
			for v: Vector3 in [v0, v1, v2]:
				verts.append(v)
				normals.append(n)
				colors.append(col)
				uvs.append(Vector2(clampf(v.x * 2.5 + 0.5, 0.0, 1.0), clampf((v.y + 0.34) / 1.06, 0.0, 1.0)))

	var arrs: Array = []
	arrs.resize(Mesh.ARRAY_MAX)
	arrs[Mesh.ARRAY_VERTEX] = verts
	arrs[Mesh.ARRAY_NORMAL] = normals
	arrs[Mesh.ARRAY_COLOR] = colors
	arrs[Mesh.ARRAY_TEX_UV] = uvs
	_orbit_tooth_mesh = ArrayMesh.new()
	_orbit_tooth_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
	return _orbit_tooth_mesh


static func get_orbit_crystal_material() -> ShaderMaterial:
	if _orbit_crystal_mat == null:
		_orbit_crystal_mat = JarlIceFx.get_crystal_material().duplicate() as ShaderMaterial
		_orbit_crystal_mat.set_shader_parameter(&"vertex_color_weight", 0.76)
		_orbit_crystal_mat.set_shader_parameter(&"fresnel_power", 2.0)
		_orbit_crystal_mat.set_shader_parameter(&"fresnel_strength", 2.0)
		_orbit_crystal_mat.set_shader_parameter(&"emission_strength", 0.68)
		_orbit_crystal_mat.set_shader_parameter(&"glow_boost", 0.85)
	return _orbit_crystal_mat


static func get_bolt_crystal_material() -> ShaderMaterial:
	if _bolt_core_mat == null:
		_bolt_core_mat = JarlShieldMeshes.get_lance_crystal_material().duplicate() as ShaderMaterial
		_bolt_core_mat.set_shader_parameter(&"emission_strength", 0.78)
		_bolt_core_mat.set_shader_parameter(&"glow_boost", 1.15)
	return _bolt_core_mat


static func get_bolt_cone_material() -> ShaderMaterial:
	if _bolt_cone_mat == null:
		_bolt_cone_mat = JarlShieldMeshes.get_lance_cone_material().duplicate() as ShaderMaterial
		_bolt_cone_mat.set_shader_parameter(&"intensity", 2.45)
	return _bolt_cone_mat


static func make_x_rift_material(shader_mode: int, seed_val: float, intensity_val: float = 2.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = X_RIFT_SHADER
	mat.set_shader_parameter(&"mode", shader_mode)
	mat.set_shader_parameter(&"seed", seed_val)
	mat.set_shader_parameter(&"intensity", intensity_val)
	mat.set_shader_parameter(&"open_progress", 0.0)
	mat.set_shader_parameter(&"fire_pulse", 0.0)
	mat.set_shader_parameter(&"charge_level", 0.0)
	mat.set_shader_parameter(&"fade", 1.0)
	return mat


static func make_ground_glow_material(seed_val: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = IMPACT_SHADER
	mat.set_shader_parameter(&"effect", 0)
	mat.set_shader_parameter(&"deep_color", Color(0.02, 0.24, 0.78, 1.0))
	mat.set_shader_parameter(&"body_color", Color(0.16, 0.84, 1.0, 1.0))
	mat.set_shader_parameter(&"core_color", Color(0.95, 0.99, 1.0, 1.0))
	mat.set_shader_parameter(&"progress", 0.42)
	mat.set_shader_parameter(&"opacity", 0.46)
	mat.set_shader_parameter(&"intensity", 1.25)
	mat.set_shader_parameter(&"seed", seed_val)
	return mat


static func make_wall_splash_material(seed_val: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = IMPACT_SHADER
	mat.set_shader_parameter(&"effect", 2)
	mat.set_shader_parameter(&"deep_color", Color(0.03, 0.30, 0.88, 1.0))
	mat.set_shader_parameter(&"body_color", Color(0.18, 0.86, 1.0, 1.0))
	mat.set_shader_parameter(&"core_color", Color(0.96, 0.99, 1.0, 1.0))
	mat.set_shader_parameter(&"progress", 0.0)
	mat.set_shader_parameter(&"opacity", 1.0)
	mat.set_shader_parameter(&"intensity", 2.2)
	mat.set_shader_parameter(&"seed", seed_val)
	return mat
