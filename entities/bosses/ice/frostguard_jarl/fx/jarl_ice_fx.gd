class_name JarlIceFx
extends Node3D
## Bộ điều phối VFX đa lớp băng xanh + tuyết trắng và đạn quạt cho Frostguard Jarl.
## Dùng chung mesh/material để giảm chi phí cấp phát và tự dọn toàn bộ hazard khi boss chết.

const SLASH_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/jarl_ice_slash.gdshader")
const RIFT_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/jarl_ice_rift.gdshader")
const SHARD_COLOR_CORE := Color(0.24, 0.72, 1.0, 1.0)
const SHARD_COLOR_EDGE := Color(0.76, 0.96, 1.0, 1.0)
const SNOW_COLOR := Color(0.92, 0.97, 1.0, 0.85)
const LAYER_WORLD: int = 1
const LAYER_PLAYER_HURTBOX: int = 2
const LAYER_PLAYER_BLOCKER: int = 256

static var _crystal_mesh: ArrayMesh
static var _chunk_shard_mesh: ArrayMesh
static var _splinter_shard_mesh: ArrayMesh
static var _crystal_mat: ShaderMaterial
static var _shatter_crystal_mat: ShaderMaterial
static var _shard_scale_curve: Curve
static var _snow_mat: StandardMaterial3D
static var _shatter_mist_mat: StandardMaterial3D
static var _steam_mat: StandardMaterial3D
static var _wind_dissipate_mat: StandardMaterial3D
static var _soft_puff_tex: ImageTexture

var _tracked_hazards: Array[Node] = []


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	_ensure_shared_assets()


static func _ensure_shared_assets() -> void:
	if _crystal_mesh == null:
		_crystal_mesh = _build_crystal_mesh()
	if _chunk_shard_mesh == null:
		_chunk_shard_mesh = _build_chunk_shard_mesh()
	if _splinter_shard_mesh == null:
		_splinter_shard_mesh = _build_splinter_shard_mesh()
	if _crystal_mat == null:
		_crystal_mat = ShaderMaterial.new()
		_crystal_mat.shader = preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/ice_crystal_weapon.gdshader")
		_crystal_mat.set_shader_parameter(&"vertex_color_weight", 0.58)
		_crystal_mat.set_shader_parameter(&"deep_color", Color(0.015, 0.11, 0.38, 1.0))
		_crystal_mat.set_shader_parameter(&"core_color", Color(0.09, 0.54, 1.0, 1.0))
		_crystal_mat.set_shader_parameter(&"edge_color", Color(0.84, 0.98, 1.0, 1.0))
		_crystal_mat.set_shader_parameter(&"fresnel_power", 2.8)
		_crystal_mat.set_shader_parameter(&"fresnel_strength", 1.45)
		_crystal_mat.set_shader_parameter(&"emission_strength", 0.38)
		_crystal_mat.set_shader_parameter(&"conjure_min_y", 0.0)
		_crystal_mat.set_shader_parameter(&"conjure_max_y", 1.0)
		_crystal_mat.set_shader_parameter(&"conjure_progress", 1.0)
	if _shatter_crystal_mat == null:
		# Vật liệu riêng cho mảnh băng vỡ có viền sáng sắc để từng mảnh băng nổi bật rõ rệt ở góc camera 38m.
		_shatter_crystal_mat = _crystal_mat.duplicate() as ShaderMaterial
		_shatter_crystal_mat.set_shader_parameter(&"vertex_color_weight", 0.72)
		_shatter_crystal_mat.set_shader_parameter(&"fresnel_power", 2.2)
		_shatter_crystal_mat.set_shader_parameter(&"fresnel_strength", 1.75)
		_shatter_crystal_mat.set_shader_parameter(&"emission_strength", 0.56)
		_shatter_crystal_mat.set_shader_parameter(&"glow_boost", 0.45)
	if _shard_scale_curve == null:
		# Giữ nguyên kích thước mảnh băng trong 60% thời gian bay lộn nhào rồi thu nhỏ tan sắc nét ở cuối.
		_shard_scale_curve = Curve.new()
		_shard_scale_curve.add_point(Vector2(0.0, 0.92))
		_shard_scale_curve.add_point(Vector2(0.10, 1.0))
		_shard_scale_curve.add_point(Vector2(0.62, 0.96))
		_shard_scale_curve.add_point(Vector2(1.0, 0.0))
	if _soft_puff_tex == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for py: int in range(32):
			for px: int in range(32):
				var dx := (float(px) + 0.5) / 16.0 - 1.0
				var dy := (float(py) + 0.5) / 16.0 - 1.0
				var d := sqrt(dx * dx + dy * dy)
				var a := clampf(1.0 - smoothstep(0.25, 1.0, d), 0.0, 1.0)
				img.set_pixel(px, py, Color(1.0, 1.0, 1.0, a * a))
		_soft_puff_tex = ImageTexture.create_from_image(img)
	if _snow_mat == null:
		_snow_mat = StandardMaterial3D.new()
		_snow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_snow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_snow_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_snow_mat.albedo_texture = _soft_puff_tex
		_snow_mat.albedo_color = SNOW_COLOR
	if _shatter_mist_mat == null:
		# Bụi sương mảnh & trong hơn tại tâm vụ nổ để không che khuất các mảnh tảng băng văng ra.
		_shatter_mist_mat = _snow_mat.duplicate() as StandardMaterial3D
		_shatter_mist_mat.albedo_color = Color(0.76, 0.94, 1.0, 0.36)
	if _steam_mat == null:
		_steam_mat = _snow_mat.duplicate() as StandardMaterial3D
		_steam_mat.albedo_color = Color(1.0, 0.96, 0.90, 0.82)
	if _wind_dissipate_mat == null:
		_wind_dissipate_mat = _snow_mat.duplicate() as StandardMaterial3D
		_wind_dissipate_mat.albedo_color = Color(0.62, 0.96, 0.92, 0.85)


static func smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func get_crystal_mesh() -> ArrayMesh:
	_ensure_shared_assets()
	return _crystal_mesh


static func get_crystal_material() -> ShaderMaterial:
	_ensure_shared_assets()
	return _crystal_mat


static func get_snow_material() -> StandardMaterial3D:
	_ensure_shared_assets()
	return _snow_mat


## Tự dựng tinh thể lục giác mặt vát sắc (CW front-facing + normal hướng ngoài chuẩn Godot)
## để tránh bị cull_back lật mặt khiến Fresnel kẹt 1.0 thành trắng bệt.
static func _build_crystal_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var tip := Vector3(0.06, 1.0, -0.04)
	var low_r := 0.76
	var mid_r := 0.58
	var mid_y := 0.44
	var shade_deep := Color(0.06, 0.24, 0.62, 1.0)
	var shade_bright := Color(0.24, 0.72, 1.0, 1.0)

	for side: int in range(6):
		var a := float(side) * TAU / 6.0
		var b := float(side + 1) * TAU / 6.0
		var low_a := Vector3(cos(a) * low_r, 0.0, sin(a) * low_r)
		var low_b := Vector3(cos(b) * low_r, 0.0, sin(b) * low_r)
		var mid_a := Vector3(cos(a) * mid_r, mid_y, sin(a) * mid_r)
		var mid_b := Vector3(cos(b) * mid_r, mid_y, sin(b) * mid_r)
		var facet_col := shade_bright if (side % 2 == 0) else shade_deep

		# Mặt bên dùng winding CW nhìn từ ngoài và đáy hướng -Y để đạn bay vẫn thấy nắp sau.
		var tris: Array = [
			[low_b, mid_b, mid_a],
			[low_b, mid_a, low_a],
			[mid_b, tip, mid_a],
			[Vector3.ZERO, low_b, low_a],
		]
		for tri: Array in tris:
			var p0: Vector3 = tri[0]
			var p1: Vector3 = tri[1]
			var p2: Vector3 = tri[2]
			var n: Vector3 = (p2 - p0).cross(p1 - p0).normalized()
			for v: Vector3 in [p0, p1, p2]:
				verts.append(v)
				normals.append(n)
				colors.append(facet_col)
				uvs.append(Vector2(v.x * 0.5 + 0.5, clampf(v.y, 0.0, 1.0)))

	var arrs: Array = []
	arrs.resize(Mesh.ARRAY_MAX)
	arrs[Mesh.ARRAY_VERTEX] = verts
	arrs[Mesh.ARRAY_NORMAL] = normals
	arrs[Mesh.ARRAY_COLOR] = colors
	arrs[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
	return mesh


## Mảnh tảng băng vỡ góc cạnh bất đối xứng (CW outward) có độ tương phản mặt sắc rõ khi quay ở góc camera 38m.
static func _build_chunk_shard_mesh() -> ArrayMesh:
	return _build_faceted_shard_mesh(5, 0.62, 0.48, 0.46, -0.44, 0.16, 41)


## Mảnh dăm băng mỏng sắc văng rộng tạo độ tơi và cảm giác thủy tinh băng vỡ vụn.
static func _build_splinter_shard_mesh() -> ArrayMesh:
	return _build_faceted_shard_mesh(4, 0.30, 0.22, 0.68, -0.58, 0.10, 73)


static func _build_faceted_shard_mesh(
	sides: int,
	r_low: float,
	r_high: float,
	y_top: float,
	y_bot: float,
	tip_offset: float,
	seed_val: int
) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var tip_top := Vector3(tip_offset, y_top, -tip_offset * 0.6)
	var tip_bot := Vector3(-tip_offset * 0.7, y_bot, tip_offset * 0.5)
	var ring_a: Array[Vector3] = []
	var ring_b: Array[Vector3] = []
	for s: int in range(sides):
		var ang := float(s) * TAU / float(sides) + rng.randf_range(-0.18, 0.18)
		var ra := r_low * rng.randf_range(0.76, 1.24)
		var rb := r_high * rng.randf_range(0.72, 1.22)
		var squash_z := 0.68 if (s % 2 == 1) else 1.08
		ring_a.append(Vector3(cos(ang) * ra, lerpf(y_bot, y_top, 0.32) + rng.randf_range(-0.08, 0.08), sin(ang) * ra * squash_z))
		ring_b.append(Vector3(cos(ang + 0.16) * rb, lerpf(y_bot, y_top, 0.68) + rng.randf_range(-0.08, 0.08), sin(ang + 0.16) * rb * squash_z))

	var c_deep := Color(0.03, 0.22, 0.66, 1.0)
	var c_mid := Color(0.16, 0.70, 1.0, 1.0)
	var c_bright := Color(0.84, 0.98, 1.0, 1.0)

	for s: int in range(sides):
		var s2 := (s + 1) % sides
		var facet_col := c_bright if (s % 3 == 0) else (c_mid if (s % 3 == 1) else c_deep)
		var cap_col := c_bright.lerp(c_mid, 0.35 if (s % 2 == 0) else 0.7)
		var tris: Array = [
			[ring_a[s2], ring_b[s2], ring_b[s], facet_col],
			[ring_a[s2], ring_b[s], ring_a[s], facet_col],
			[ring_b[s2], tip_top, ring_b[s], cap_col],
			[tip_bot, ring_a[s2], ring_a[s], c_deep.lerp(c_mid, 0.35)],
		]
		for t_item: Array in tris:
			var p0: Vector3 = t_item[0]
			var p1: Vector3 = t_item[1]
			var p2: Vector3 = t_item[2]
			var col: Color = t_item[3]
			var n: Vector3 = (p2 - p0).cross(p1 - p0).normalized()
			if n.is_zero_approx():
				n = Vector3.UP
			for v: Vector3 in [p0, p1, p2]:
				verts.append(v)
				normals.append(n)
				colors.append(col)
				uvs.append(Vector2(clampf(v.x * 0.5 + 0.5, 0.0, 1.0), clampf((v.y - y_bot) / maxf(y_top - y_bot, 0.01), 0.0, 1.0)))

	var arrs: Array = []
	arrs.resize(Mesh.ARRAY_MAX)
	arrs[Mesh.ARRAY_VERTEX] = verts
	arrs[Mesh.ARRAY_NORMAL] = normals
	arrs[Mesh.ARRAY_COLOR] = colors
	arrs[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
	return mesh


## Dựng mesh lưỡi liềm cong 3D (UV.x dọc cung, UV.y từ đuôi tới mép chém).
static func build_arc_mesh(width: float, depth: float, height: float, segments: int = 16) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var half_w := width * 0.5
	for i: int in range(segments + 1):
		var u := float(i) / float(segments)
		var x := lerpf(-half_w, half_w, u)
		var arch := sin(u * PI)
		var front_z := arch * depth
		var back_z := front_z - depth * (0.28 + 0.58 * arch)
		var y_curve := arch * height * 0.14
		verts.append(Vector3(x, y_curve, back_z))
		uvs.append(Vector2(u, 0.0))
		verts.append(Vector3(x, y_curve, front_z))
		uvs.append(Vector2(u, 1.0))
	for i: int in range(segments):
		var a := i * 2
		indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrs: Array = []
	arrs.resize(Mesh.ARRAY_MAX)
	arrs[Mesh.ARRAY_VERTEX] = verts
	arrs[Mesh.ARRAY_TEX_UV] = uvs
	arrs[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
	return mesh


## Tạo shader material lưỡi sóng băng xanh.
static func make_slash_material(intensity: float = 2.2) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SLASH_SHADER
	mat.set_shader_parameter(&"intensity", intensity)
	return mat


## Tạo shader material vệt khe sàn / dải cảnh báo dưới chân.
static func make_rift_material(is_warning: bool = false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = RIFT_SHADER
	mat.set_shader_parameter(&"is_warning_strip", 1.0 if is_warning else 0.0)
	return mat


## Gắn thực thể đòn đánh ra không gian arena độc lập với boss, đồng thời theo dõi để dọn nếu boss chết.
func mount_arena_hazard(boss: Node, node: Node3D) -> void:
	var host: Node = boss.get_parent() if is_instance_valid(boss) and boss.get_parent() != null else self
	host.add_child(node)
	# Khóa top_level tại gốc world (0,0,0) để tọa độ con không bao giờ bị lệch nếu container phòng/Lab có offset.
	node.top_level = true
	node.global_transform = Transform3D.IDENTITY
	_tracked_hazards.append(node)
	node.tree_exiting.connect(func() -> void: _tracked_hazards.erase(node), CONNECT_ONE_SHOT)


func cancel_all(only_unsafe_on_death: bool = false) -> void:
	for node: Node in _tracked_hazards.duplicate():
		if not is_instance_valid(node):
			continue
		if only_unsafe_on_death and node.has_method(&"on_boss_died"):
			node.call(&"on_boss_died")
			continue
		if node.has_method(&"force_cancel"):
			node.call(&"force_cancel")
		else:
			node.queue_free()
	if not only_unsafe_on_death:
		_tracked_hazards.clear()


## Mảnh băng xoáy tụ theo đường xoắn ốc vào socket tay + vòng ấn tuyết lục giác & sao lóe đỉnh kết tinh.
func spawn_conjure_swirl(socket: Node3D, duration: float, shard_count: int) -> void:
	if not is_instance_valid(socket) or not is_inside_tree():
		return
	var host := _ConjureSwirl.new()
	socket.add_child(host)
	host.start(maxi(shard_count, 6), maxf(duration, 0.12))
	JarlSlashAftermath.spawn_conjure_halo(socket, maxf(duration, 0.14))


## Nổ tung các mảnh băng xoay tứ phía + bụi tuyết trắng tại vị trí world.
func spawn_shatter_burst(world_pos: Vector3, shard_count: int, speed: float, burst_scale: float = 1.0) -> void:
	if not is_inside_tree():
		return
	var container := _TransientBurst.new()
	container.name = "JarlShatterBurst"
	var parent_node: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if parent_node == null:
		parent_node = self
	parent_node.add_child(container)
	container.global_position = world_pos
	container.play_shatter(maxi(shard_count, 2), speed, burst_scale)


## Nổ mảnh băng có hướng bật dội (ví dụ văng ngược khỏi mặt tường bị chém trúng).
func spawn_directional_shatter(world_pos: Vector3, out_dir: Vector3, shard_count: int, speed: float, burst_scale: float = 1.0) -> void:
	if not is_inside_tree():
		return
	var container := _TransientBurst.new()
	container.name = "JarlWallShatterBurst"
	var parent_node: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if parent_node == null:
		parent_node = self
	parent_node.add_child(container)
	container.global_position = world_pos
	container.play_directional_shatter(out_dir, maxi(shard_count, 4), speed, burst_scale)


## Dải khí lạnh chữ S + sao lấp lánh 4 cánh + chớp sáng nhẹ khi vỡ dao hoặc nổ cụm gai.
func spawn_shatter_flourish(world_pos: Vector3, scale_val: float = 1.0, dur: float = 0.6) -> void:
	if not is_inside_tree():
		return
	var parent_node: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if parent_node == null:
		parent_node = self
	JarlSlashAftermath.spawn_shatter_flourish(parent_node, world_pos, scale_val, dur)
	JarlSlashAftermath.spawn_flash_light(parent_node, world_pos, 3.2 * scale_val, 6.0, 0.22)


## Vệt chém swing smear cong ôm theo vòng vung tay của boss.
func spawn_swing_smear(boss: Enemy, duration: float = 0.24, radius: float = 3.2, arc_rad: float = 2.45) -> void:
	if not is_inside_tree() or not is_instance_valid(boss):
		return
	JarlSlashAftermath.spawn_swing_smear(boss, duration, radius, arc_rad)


## Vòng chấn động tia băng 2 tầng mở rộng trên sàn (thay thế hoàn toàn CylinderMesh trơn).
func spawn_shockwave_ring(world_pos: Vector3, start_radius: float, end_radius: float, duration: float, _color: Color = Color(0.45, 0.88, 1.0, 0.9)) -> void:
	if not is_inside_tree():
		return
	var parent_node: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if parent_node == null:
		parent_node = self
	JarlSlashAftermath.spawn_shockwave_v2(parent_node, world_pos + Vector3.UP * 0.08, start_radius, end_radius, duration, Vector3.UP)


func spawn_wind_ice_dissipate(world_pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var burst := _TransientBurst.new()
	var parent_node: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if parent_node == null:
		parent_node = self
	parent_node.add_child(burst)
	burst.global_position = world_pos
	burst.play_mist(_wind_dissipate_mat, 14, 4.2, 0.45)


func spawn_fire_break_steam(world_pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var burst := _TransientBurst.new()
	var parent_node: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if parent_node == null:
		parent_node = self
	parent_node.add_child(burst)
	burst.global_position = world_pos
	burst.play_mist(_steam_mat, 18, 5.2, 0.55)
	spawn_shatter_burst(world_pos, 10, 4.5, 0.85)


## Khởi tạo bộ hiệu ứng vòng cảnh báo + hố đáp đất băng tuyết gắn độc lập trên arena.
func spawn_intro_landing_fx(boss: Node) -> JarlIntroLandingFx:
	if not is_inside_tree():
		return null
	var fx := JarlIntroLandingFx.new()
	fx.name = "JarlIntroLandingFx"
	mount_arena_hazard(boss, fx)
	return fx


## Khởi tạo cụm tụ lực + chớp nổ đổi giáp băng tức thì & sóng âm Phase 2 gắn độc lập trên arena.
func spawn_phase2_burst_fx(boss: Node) -> JarlPhase2BurstFx:
	if not is_inside_tree():
		return null
	var fx := JarlPhase2BurstFx.new()
	fx.name = "JarlPhase2BurstFx"
	mount_arena_hazard(boss, fx)
	return fx


## Mở vết nứt không gian băng hình chữ X hoạt động độc lập trên arena và tự dọn khi boss chết.
func spawn_x_rift(
	boss: Enemy,
	data: FrostguardJarlPhase1Data,
	world_pos: Vector3,
	initial_dir: Vector3
) -> JarlXRift:
	if not is_inside_tree():
		return null
	var rift := JarlXRift.new()
	rift.name = "JarlXRift"
	mount_arena_hazard(boss, rift)
	rift.launch(boss, self, data, world_pos, initial_dir)
	return rift


## Bắn loạt 10 tia lao băng pha lê hình quạt trước mặt kèm chớp mặt khiên & vệt sao lấp lánh.
func spawn_shard_fan(boss: Enemy, origin: Vector3, forward_dir: Vector3, count: int, fan_deg: float, speed: float, max_range: float, radius: float, damage: int, knockback: float) -> void:
	if not is_inside_tree():
		return
	var flat_dir := Vector3(forward_dir.x, 0.0, forward_dir.z).normalized()
	if flat_dir.is_zero_approx():
		flat_dir = Vector3.BACK
	var host: Node = boss.get_parent() if is_instance_valid(boss) and boss.get_parent() != null else self
	JarlShieldShard.spawn_muzzle_fan_burst(host, self, origin, flat_dir)
	var total := maxi(count, 1)
	var half_rad := deg_to_rad(fan_deg) * 0.5
	var base_yaw := atan2(flat_dir.x, flat_dir.z)
	for i: int in range(total):
		var t := 0.5 if total == 1 else float(i) / float(total - 1)
		var yaw := base_yaw + lerpf(-half_rad, half_rad, t)
		var dir := Vector3(sin(yaw), 0.0, cos(yaw))
		var shard := JarlShieldShard.new()
		shard.name = "JarlIceFanShard_%d" % i
		mount_arena_hazard(boss, shard)
		shard.launch(boss, self, origin + dir * 0.45, dir, speed, max_range, radius, damage, knockback)


# ---------- Helper nội bộ dùng lại trên GPU ----------

class _ConjureSwirl extends Node3D:
	var _shards: Array[MeshInstance3D] = []
	var _elapsed: float = 0.0
	var _duration: float = 0.4
	var _angles: PackedFloat32Array = PackedFloat32Array()
	var _heights: PackedFloat32Array = PackedFloat32Array()

	func start(count: int, duration: float) -> void:
		_duration = maxf(duration, 0.08)
		_elapsed = 0.0
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		for i: int in range(count):
			var mi := MeshInstance3D.new()
			mi.mesh = JarlIceFx.get_crystal_mesh()
			mi.material_override = JarlIceFx.get_crystal_material()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sc := rng.randf_range(0.14, 0.24)
			mi.scale = Vector3(sc, sc * 2.8, sc)
			add_child(mi)
			_shards.append(mi)
			_angles.append(TAU * float(i) / float(count) + rng.randf_range(-0.25, 0.25))
			_heights.append(rng.randf_range(-0.55, 0.85))

	func _process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / _duration, 0.0, 1.0)
		var radius := lerpf(2.05, 0.12, u * u)
		for i: int in range(_shards.size()):
			var ang := _angles[i] + u * 6.2
			var mi := _shards[i]
			mi.position = Vector3(cos(ang) * radius, 0.35 + _heights[i] * (1.0 - u), sin(ang) * radius)
			if mi.position.length_squared() > 0.0004:
				mi.look_at(global_position + Vector3.UP * 0.35, Vector3.UP)
			var s_now := lerpf(0.20, 0.05, u * u)
			mi.scale = Vector3(s_now, s_now * 2.6, s_now)
		if u >= 1.0:
			queue_free()


class _TransientBurst extends Node3D:
	var _life: float = 0.95

	func play_shatter(shard_count: int, speed: float, burst_scale: float) -> void:
		JarlIceFx._ensure_shared_assets()
		# Tầng 1: Tảng băng vỡ góc cạnh cỡ rõ rệt quay lộn nhào rơi nảy (nhìn sắc nét ở góc camera 38m).
		var chunks := CPUParticles3D.new()
		chunks.one_shot = true
		chunks.explosiveness = 0.96
		chunks.amount = maxi(int(shard_count * 0.65), 4)
		chunks.lifetime = 0.84
		chunks.mesh = JarlIceFx._chunk_shard_mesh
		chunks.material_override = JarlIceFx._shatter_crystal_mat
		chunks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunks.particle_flag_rotate_y = true
		chunks.direction = Vector3.UP
		chunks.spread = 108.0
		chunks.initial_velocity_min = speed * 0.62
		chunks.initial_velocity_max = speed * 1.32
		chunks.gravity = Vector3(0.0, -16.8, 0.0)
		chunks.angle_min = -180.0
		chunks.angle_max = 180.0
		chunks.angular_velocity_min = -420.0
		chunks.angular_velocity_max = 420.0
		chunks.scale_amount_min = 0.28 * burst_scale
		chunks.scale_amount_max = 0.58 * burst_scale
		chunks.scale_amount_curve = JarlIceFx._shard_scale_curve
		add_child(chunks)
		chunks.emitting = true

		# Tầng 2: Dăm băng nhọn bắn văng xa & tơi hơn tạo độ sắc nét thủy tinh vỡ.
		var splinters := CPUParticles3D.new()
		splinters.one_shot = true
		splinters.explosiveness = 0.96
		splinters.amount = maxi(int(shard_count * 0.55), 3)
		splinters.lifetime = 0.72
		splinters.mesh = JarlIceFx._splinter_shard_mesh
		splinters.material_override = JarlIceFx._shatter_crystal_mat
		splinters.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		splinters.particle_flag_rotate_y = true
		splinters.direction = Vector3.UP
		splinters.spread = 128.0
		splinters.initial_velocity_min = speed * 0.88
		splinters.initial_velocity_max = speed * 1.68
		splinters.gravity = Vector3(0.0, -13.5, 0.0)
		splinters.angle_min = -180.0
		splinters.angle_max = 180.0
		splinters.angular_velocity_min = -520.0
		splinters.angular_velocity_max = 520.0
		splinters.scale_amount_min = 0.22 * burst_scale
		splinters.scale_amount_max = 0.44 * burst_scale
		splinters.scale_amount_curve = JarlIceFx._shard_scale_curve
		add_child(splinters)
		splinters.emitting = true

		# Tầng 3: Sương lạnh trong nhẹ để không làm mờ hay che mất các mảng băng vỡ.
		@warning_ignore("integer_division")
		play_mist(JarlIceFx._shatter_mist_mat, clampi(shard_count / 3, 3, 7), speed * 0.45, 0.46, false)
		_life = 0.92

	func play_directional_shatter(out_dir: Vector3, shard_count: int, speed: float, burst_scale: float) -> void:
		JarlIceFx._ensure_shared_assets()
		var d := out_dir.normalized()
		if d.is_zero_approx():
			d = Vector3.UP
		var chunks := CPUParticles3D.new()
		chunks.one_shot = true
		chunks.explosiveness = 0.97
		chunks.amount = maxi(int(shard_count * 0.65), 4)
		chunks.lifetime = 0.86
		chunks.mesh = JarlIceFx._chunk_shard_mesh
		chunks.material_override = JarlIceFx._shatter_crystal_mat
		chunks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunks.particle_flag_rotate_y = true
		chunks.direction = (d + Vector3.UP * 0.42).normalized()
		chunks.spread = 54.0
		chunks.initial_velocity_min = speed * 0.60
		chunks.initial_velocity_max = speed * 1.38
		chunks.gravity = Vector3(0.0, -16.8, 0.0)
		chunks.angle_min = -180.0
		chunks.angle_max = 180.0
		chunks.angular_velocity_min = -440.0
		chunks.angular_velocity_max = 440.0
		chunks.scale_amount_min = 0.28 * burst_scale
		chunks.scale_amount_max = 0.56 * burst_scale
		chunks.scale_amount_curve = JarlIceFx._shard_scale_curve
		add_child(chunks)
		chunks.emitting = true

		var splinters := CPUParticles3D.new()
		splinters.one_shot = true
		splinters.explosiveness = 0.96
		splinters.amount = maxi(int(shard_count * 0.50), 3)
		splinters.lifetime = 0.74
		splinters.mesh = JarlIceFx._splinter_shard_mesh
		splinters.material_override = JarlIceFx._shatter_crystal_mat
		splinters.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		splinters.particle_flag_rotate_y = true
		splinters.direction = (d + Vector3.UP * 0.32).normalized()
		splinters.spread = 72.0
		splinters.initial_velocity_min = speed * 0.85
		splinters.initial_velocity_max = speed * 1.65
		splinters.gravity = Vector3(0.0, -14.0, 0.0)
		splinters.angle_min = -180.0
		splinters.angle_max = 180.0
		splinters.angular_velocity_min = -540.0
		splinters.angular_velocity_max = 540.0
		splinters.scale_amount_min = 0.22 * burst_scale
		splinters.scale_amount_max = 0.42 * burst_scale
		splinters.scale_amount_curve = JarlIceFx._shard_scale_curve
		add_child(splinters)
		splinters.emitting = true

		@warning_ignore("integer_division")
		play_mist(JarlIceFx._shatter_mist_mat, clampi(shard_count / 3, 4, 8), speed * 0.42, 0.50, false)
		_life = 0.94

	func play_mist(mat: Material, count: int, speed: float, duration: float, auto_life: bool = true) -> void:
		var mist := CPUParticles3D.new()
		mist.one_shot = true
		mist.explosiveness = 0.88
		mist.amount = count
		mist.lifetime = duration
		var qm := QuadMesh.new()
		qm.size = Vector2(0.55, 0.55)
		mist.mesh = qm
		mist.material_override = mat
		mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mist.direction = Vector3.UP
		mist.spread = 140.0
		mist.initial_velocity_min = speed * 0.35
		mist.initial_velocity_max = speed * 0.9
		mist.gravity = Vector3(0.0, 1.4, 0.0)
		mist.scale_amount_min = 0.5
		mist.scale_amount_max = 1.4
		add_child(mist)
		mist.emitting = true
		if auto_life:
			_life = duration + 0.1

	func _process(delta: float) -> void:
		_life -= delta
		if _life <= 0.0:
			queue_free()
