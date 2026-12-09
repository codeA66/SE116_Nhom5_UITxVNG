class_name JarlP2SwapDagger
extends Node3D
## Thực thể dao găm băng Phase 2 dùng cho đòn Vũ Điệu Đổi Chỗ Song Ảnh 5 Nhịp:
## 1) Giữ nguyên thiết kế dao băng Phase 1 (ice_dagger_makeshift.glb);
## 2) Bay tốc độ cao xuyên Player (tối đa 1 hit/lượt) -> cắm tường & mọc cụm mũi băng 3D gây sát thương quanh điểm cắm;
## 3) Tự tính vị trí đứng an toàn trên sàn cách vách tường để gấu hoán đổi không bao giờ kẹt tường;
## 4) Khi hoán đổi về chỗ cũ của gấu: lơ lửng mở Ấn cổ tự phóng sau chuôi + tia khóa hướng -> phóng lệch pha tạo điểm neo mới!

signal impaled(impale_pos: Vector3, safe_stand_pos: Vector3)

const DAGGER_SCENE := preload("res://assets/models/bosses/ice/weapons/ice_dagger_makeshift.glb")
const WEAPON_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/ice_crystal_weapon.gdshader")
const TETHER_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/jarl_ice_tether.gdshader")
const SWAP_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/blink_dagger/jarl_p2_swap_fx.gdshader")
const WALL_STAND_CLEARANCE: float = 2.15

enum Stage { FLYING, IMPALED, HOVER_AIM, DONE }

var _boss: Enemy
var _fx: JarlIceFx
var _data: FrostguardJarlPhase2Data
var _stage: Stage = Stage.DONE
var _dir: Vector3 = Vector3.BACK
var _wall_normal: Vector3 = Vector3.FORWARD
var _boss_floor_y: float = 0.0
var _traveled: float = 0.0
var _safe_stand_pos: Vector3 = Vector3.ZERO
var _aim_target: Node3D
var _hover_locked: bool = false
var _hover_elapsed: float = 0.0
var _hover_lock_elapsed: float = 0.0
var _hover_base_pos: Vector3 = Vector3.ZERO
var _wall_impale_count: int = 0

var _visual: Node3D
var _weapon_mat: ShaderMaterial
var _slipstream: MeshInstance3D
var _slip_mat: ShaderMaterial
var _launch_seal: MeshInstance3D
var _seal_mat: ShaderMaterial
var _aim_line: MeshInstance3D
var _aim_mat: ShaderMaterial
var _light: OmniLight3D
var _wall_spike_root: Node3D

var _flight_hits: Array[HurtboxComponent] = []
var _ray := PhysicsRayQueryParameters3D.new()
var _box := BoxShape3D.new()
var _sphere := SphereShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()


func launch_initial(
	boss: Enemy,
	fx: JarlIceFx,
	data: FrostguardJarlPhase2Data,
	origin: Vector3,
	dir: Vector3
) -> void:
	_boss = boss
	_fx = fx
	_data = data
	_rng.randomize()
	_boss_floor_y = boss.global_position.y if is_instance_valid(boss) else 0.0
	_dir = Vector3(dir.x, 0.0, dir.z).normalized()
	if _dir.is_zero_approx():
		_dir = Vector3.BACK

	global_position = Vector3(origin.x, _boss_floor_y + 1.25, origin.z)
	look_at(global_position + _dir, Vector3.UP, true)

	_ray.collision_mask = JarlIceFx.LAYER_WORLD
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true
	_shape_query.collision_mask = JarlIceFx.LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false

	_build_visuals()
	_begin_flight()


func get_stage_name() -> StringName:
	match _stage:
		Stage.FLYING:
			return &"FLYING"
		Stage.IMPALED:
			return &"IMPALED"
		Stage.HOVER_AIM:
			return &"HOVER_AIM"
		_:
			return &"DONE"


func is_impaled() -> bool:
	return _stage == Stage.IMPALED


func get_safe_swap_stand_pos() -> Vector3:
	return _safe_stand_pos


func get_wall_impale_count() -> int:
	return _wall_impale_count


func set_telegraph_glow(boost: float) -> void:
	if _weapon_mat != null:
		_weapon_mat.set_shader_parameter(&"glow_boost", clampf(boost, 0.0, 6.0))
	if is_instance_valid(_light):
		_light.light_energy = 2.6 + clampf(boost, 0.0, 6.0) * 0.65


## Đưa dao về lơ lửng ngay tại vị trí cũ của gấu sau khi hoán đổi, mở Ấn cổ tự phóng sau chuôi & xoay nhắm Player.
func place_hovering_at(world_ground_pos: Vector3, aim_target: Node3D, fallback_dir: Vector3) -> void:
	_clear_wall_spikes(true)
	_aim_target = aim_target
	_hover_locked = false
	_hover_elapsed = 0.0
	_hover_lock_elapsed = 0.0
	_hover_base_pos = Vector3(world_ground_pos.x, _boss_floor_y + 1.42, world_ground_pos.z)
	global_position = _hover_base_pos

	var want_dir := Vector3(fallback_dir.x, 0.0, fallback_dir.z).normalized()
	if is_instance_valid(_aim_target):
		var to_t := (_aim_target.global_position - global_position).slide(Vector3.UP)
		if to_t.length_squared() > 0.04:
			want_dir = to_t.normalized()
	if want_dir.is_zero_approx():
		want_dir = Vector3.BACK
	_dir = want_dir
	look_at(global_position + _dir, Vector3.UP, true)

	if is_instance_valid(_slipstream):
		_slipstream.visible = false
	if is_instance_valid(_launch_seal):
		_launch_seal.visible = true
		_launch_seal.scale = Vector3.ONE * 0.65
	if is_instance_valid(_aim_line):
		_aim_line.visible = true
	if _seal_mat != null:
		_seal_mat.set_shader_parameter(&"lock_progress", 0.0)
		_seal_mat.set_shader_parameter(&"fade", 0.92)
	if _aim_mat != null:
		_aim_mat.set_shader_parameter(&"lock_progress", 0.0)
		_aim_mat.set_shader_parameter(&"fade", 0.55)
	set_telegraph_glow(1.8)

	_stage = Stage.HOVER_AIM
	set_physics_process(true)


## Khóa hướng phóng & bừng sáng trước khi lao thẳng (gọi khoảng ~0.16s trước khi phóng để Player kịp đọc tia dẫn đường).
func lock_hover_aim() -> void:
	if _stage != Stage.HOVER_AIM or _hover_locked:
		return
	_hover_locked = true
	_hover_lock_elapsed = 0.0
	set_telegraph_glow(5.2)
	var host: Node = get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_anticipation_flare(host, global_position + _dir * 0.45, 2.35, 0.16)
	JarlSlashAftermath.spawn_flash_light(host, global_position, 5.2, 8.5, 0.16, Color(0.28, 0.90, 1.0))


## Phóng dao lơ lửng lao vút thẳng theo hướng đã khóa tới tường đối diện!
func fire_hovering() -> void:
	if _stage != Stage.HOVER_AIM:
		return
	if is_instance_valid(_launch_seal):
		_launch_seal.visible = false
	if is_instance_valid(_aim_line):
		_aim_line.visible = false
	var host: Node = get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_anticipation_flare(host, global_position, 2.1, 0.16)
	if is_instance_valid(_fx):
		_fx.spawn_directional_shatter(global_position - _dir * 0.5, -_dir, 10, 7.0, 0.85)
	_begin_flight()


## Vỡ tan dao & cụm mũi băng tường cuối chuỗi 5 nhịp.
func shatter_and_finish() -> void:
	if _stage == Stage.DONE:
		return
	_stage = Stage.DONE
	set_physics_process(false)
	_clear_wall_spikes(true)
	if is_instance_valid(_fx):
		_fx.spawn_shatter_burst(global_position, 20, 7.6, 1.05)
	var host: Node = get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_flash_light(host, global_position, 4.8, 8.5, 0.22, Color(0.24, 0.86, 1.0))
	queue_free()


func force_cancel() -> void:
	if _stage == Stage.DONE:
		return
	_stage = Stage.DONE
	set_physics_process(false)
	_clear_wall_spikes(false)
	queue_free()


func on_boss_died() -> void:
	force_cancel()


func _exit_tree() -> void:
	_clear_wall_spikes(false)


func _begin_flight() -> void:
	_traveled = 0.0
	_flight_hits.clear()
	if is_instance_valid(_slipstream):
		_slipstream.visible = true
	set_telegraph_glow(1.5)
	_stage = Stage.FLYING
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	match _stage:
		Stage.FLYING:
			_tick_flying(delta)
		Stage.HOVER_AIM:
			_tick_hover_aim(delta)
		Stage.IMPALED:
			# Khi đang cắm tường không cần chạy xử lý mỗi frame.
			set_physics_process(false)


func _tick_flying(delta: float) -> void:
	var spd := maxf(_data.swap_dagger_speed, 10.0)
	var step := spd * delta
	var next_p := global_position + _dir * step
	var space := get_world_3d().direct_space_state
	_ray.from = global_position
	_ray.to = next_p + _dir * 0.55
	var wall := space.intersect_ray(_ray)
	var hit_wall := not wall.is_empty()
	if hit_wall:
		next_p = wall["position"]
		_wall_normal = wall["normal"]
		step = global_position.distance_to(next_p)

	_sweep_flight_damage(space, global_position, next_p)
	global_position = next_p
	_traveled += step

	if hit_wall or _traveled >= maxf(_data.swap_dagger_max_distance, 6.0):
		if not hit_wall:
			_wall_normal = -_dir
		_enter_impaled(space)


func _tick_hover_aim(delta: float) -> void:
	_hover_elapsed += delta
	if not _hover_locked and is_instance_valid(_aim_target):
		var to_t := (_aim_target.global_position - global_position).slide(Vector3.UP)
		if to_t.length_squared() > 0.04:
			var want := to_t.normalized()
			_dir = _dir.slerp(want, clampf(delta * 10.5, 0.0, 1.0)).normalized()
			if _dir.is_zero_approx():
				_dir = want
	var bob_y := sin(_hover_elapsed * 9.5) * 0.08
	var pullback := 0.0
	if _hover_locked:
		_hover_lock_elapsed += delta
		var lu := clampf(_hover_lock_elapsed / 0.16, 0.0, 1.0)
		pullback = sin(lu * PI * 0.5) * 0.65
		if _seal_mat != null:
			_seal_mat.set_shader_parameter(&"lock_progress", lu)
		if _aim_mat != null:
			_aim_mat.set_shader_parameter(&"lock_progress", lu)
			_aim_mat.set_shader_parameter(&"fade", lerpf(0.60, 0.92, lu))
	global_position = _hover_base_pos - _dir * pullback + Vector3.UP * bob_y
	look_at(global_position + _dir, Vector3.UP, true)
	if is_instance_valid(_launch_seal):
		var target_sc := 1.08 if _hover_locked else lerpf(0.65, 1.0, clampf(_hover_elapsed / 0.18, 0.0, 1.0))
		_launch_seal.scale = Vector3.ONE * target_sc


func _enter_impaled(space: PhysicsDirectSpaceState3D) -> void:
	_stage = Stage.IMPALED
	_wall_impale_count += 1
	set_physics_process(false)
	if is_instance_valid(_slipstream):
		_slipstream.visible = false
	set_telegraph_glow(1.1)

	_safe_stand_pos = _compute_safe_stand_pos(space, global_position, _wall_normal)
	_spawn_wall_ice_spikes()
	_deal_wall_spike_aoe(space)

	var host: Node = get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_wall_ice_splash(host, global_position - Vector3.UP * 0.30, _wall_normal, 2.35, _fx)
	if _data.swap_screen_shake > 0.01:
		ScreenShake.add_trauma(_data.swap_screen_shake * 0.42)
	impaled.emit(global_position, _safe_stand_pos)


func _sweep_flight_damage(space: PhysicsDirectSpaceState3D, from_p: Vector3, to_p: Vector3) -> void:
	var r := maxf(_data.swap_dagger_hit_radius, 0.30)
	var seg_len := from_p.distance_to(to_p)
	_box.size = Vector3(r * 2.0, 2.0, maxf(seg_len + r * 1.6, r * 2.0))
	var mid := (from_p + to_p) * 0.5
	var yaw := atan2(_dir.x, _dir.z)
	_shape_query.shape = _box
	_shape_query.transform = Transform3D(Basis(Vector3.UP, yaw), mid)
	for hit: Dictionary in space.intersect_shape(_shape_query, 6):
		var hb := hit["collider"] as HurtboxComponent
		if hb != null and hb.owner is Player and not hb in _flight_hits:
			_flight_hits.append(hb)
			var src: Node = _boss if is_instance_valid(_boss) else null
			var info := DamageInfo.new(_data.swap_dagger_damage, DamageInfo.Type.ICE, _dir * _data.swap_dagger_knockback, src)
			info.direction = _dir
			hb.receive_hit(info)
			if is_instance_valid(_fx):
				_fx.spawn_directional_shatter(mid, _dir, 10, 8.0, 0.90)


func _deal_wall_spike_aoe(space: PhysicsDirectSpaceState3D) -> void:
	var r := maxf(_data.swap_wall_spike_radius, 0.6)
	_sphere.radius = r
	_shape_query.shape = _sphere
	_shape_query.transform = Transform3D(Basis.IDENTITY, global_position)
	for hit: Dictionary in space.intersect_shape(_shape_query, 6):
		var hb := hit["collider"] as HurtboxComponent
		if hb != null and hb.owner is Player and not hb in _flight_hits:
			_flight_hits.append(hb)
			var push := Vector3(_wall_normal.x, 0.0, _wall_normal.z).normalized()
			if push.is_zero_approx():
				push = -_dir
			var src: Node = _boss if is_instance_valid(_boss) else null
			var info := DamageInfo.new(_data.swap_wall_spike_damage, DamageInfo.Type.ICE, push * (_data.swap_dagger_knockback * 0.9), src)
			info.direction = push
			hb.receive_hit(info)
			break


## Tính điểm đứng an toàn trên sàn cách tường tối thiểu WALL_STAND_CLEARANCE để gấu hoán đổi không kẹt tường hay rơi vực.
func _compute_safe_stand_pos(space: PhysicsDirectSpaceState3D, hit_pos: Vector3, wall_n: Vector3) -> Vector3:
	var inward := Vector3(wall_n.x, 0.0, wall_n.z)
	if inward.length_squared() < 0.04:
		inward = -_dir
	inward = inward.normalized()
	var fallback := Vector3(hit_pos.x, _boss_floor_y, hit_pos.z) + inward * WALL_STAND_CLEARANCE
	var offsets: Array[float] = [WALL_STAND_CLEARANCE, 2.85, 3.60, 1.55]
	for dist: float in offsets:
		var cand := Vector3(hit_pos.x, _boss_floor_y, hit_pos.z) + inward * dist
		# Kiểm tra có mặt sàn bằng phẳng ngay dưới điểm đứng ứng viên.
		var fl_q := PhysicsRayQueryParameters3D.create(
			Vector3(cand.x, _boss_floor_y + 2.5, cand.z),
			Vector3(cand.x, _boss_floor_y - 2.5, cand.z),
			JarlIceFx.LAYER_WORLD
		)
		fl_q.collide_with_areas = false
		fl_q.collide_with_bodies = true
		var fl_hit := space.intersect_ray(fl_q)
		if fl_hit.is_empty():
			continue
		var fn: Vector3 = fl_hit["normal"]
		var fp: Vector3 = fl_hit["position"]
		if fn.y < 0.72 or absf(fp.y - _boss_floor_y) > 1.8:
			continue
		return Vector3(cand.x, fp.y, cand.z)
	return fallback


func _spawn_wall_ice_spikes() -> void:
	_clear_wall_spikes(false)
	var host: Node = get_parent() if get_parent() != null else self
	_wall_spike_root = Node3D.new()
	_wall_spike_root.name = &"JarlP2SwapWallSpikes"
	host.add_child(_wall_spike_root)
	_wall_spike_root.global_position = global_position

	var n_dir := _wall_normal.normalized()
	if n_dir.is_zero_approx():
		n_dir = -_dir
	var up_ref := Vector3.UP if absf(n_dir.y) < 0.92 else Vector3.FORWARD
	var right_v := up_ref.cross(n_dir).normalized()
	var ortho_up := n_dir.cross(right_v).normalized()
	var base_basis := Basis(right_v, n_dir, ortho_up)

	var crystal_mesh: Mesh = JarlIceFx.get_crystal_mesh()
	var crystal_mat: Material = JarlIceFx.get_crystal_material()
	# 5 mũi băng tỏa dạng vương miện đâm ra từ điểm dao găm tường, dễ thấy từ camera 38m.
	for i: int in range(5):
		var ang := TAU * float(i) / 5.0 + _rng.randf_range(-0.22, 0.22)
		var tilt := deg_to_rad(_rng.randf_range(24.0, 44.0))
		var h_len := _rng.randf_range(1.45, 2.35)
		var r_w := _rng.randf_range(0.28, 0.44)
		var mi := MeshInstance3D.new()
		mi.mesh = crystal_mesh
		mi.material_override = crystal_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var local_dir := Vector3(cos(ang) * sin(tilt), cos(tilt), sin(ang) * sin(tilt)).normalized()
		var world_dir := (base_basis * local_dir).normalized()
		var sp_up := Vector3.UP if absf(world_dir.y) < 0.92 else Vector3.FORWARD
		var sp_r := sp_up.cross(world_dir).normalized()
		var sp_f := world_dir.cross(sp_r).normalized()
		mi.basis = Basis(sp_r, world_dir, sp_f)
		mi.position = (base_basis * Vector3(cos(ang) * 0.28, 0.0, sin(ang) * 0.28))
		mi.scale = Vector3(r_w, h_len, r_w)
		_wall_spike_root.add_child(mi)


func _clear_wall_spikes(with_burst: bool) -> void:
	if is_instance_valid(_wall_spike_root):
		if with_burst and is_instance_valid(_fx):
			_fx.spawn_shatter_burst(_wall_spike_root.global_position, 10, 6.2, 0.85)
		_wall_spike_root.queue_free()
	_wall_spike_root = null


func _build_visuals() -> void:
	_visual = DAGGER_SCENE.instantiate() as Node3D
	_visual.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_visual.scale = Vector3.ONE * 1.24
	_weapon_mat = ShaderMaterial.new()
	_weapon_mat.shader = WEAPON_SHADER
	_weapon_mat.set_shader_parameter(&"vertex_color_weight", 0.72)
	_weapon_mat.set_shader_parameter(&"emission_strength", 0.75)
	_weapon_mat.set_shader_parameter(&"conjure_min_y", -0.62)
	_weapon_mat.set_shader_parameter(&"conjure_max_y", 1.60)
	_weapon_mat.set_shader_parameter(&"conjure_progress", 1.0)
	for child: Node in _visual.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi != null:
			mi.material_override = _weapon_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_visual)

	_slipstream = MeshInstance3D.new()
	_slipstream.mesh = JarlStabMeshes.get_dagger_slipstream_mesh()
	_slip_mat = ShaderMaterial.new()
	_slip_mat.shader = TETHER_SHADER
	_slip_mat.set_shader_parameter(&"mode", 1)
	_slip_mat.set_shader_parameter(&"intensity", 2.05)
	_slip_mat.set_shader_parameter(&"seed", _rng.randf_range(0.0, 20.0))
	_slipstream.material_override = _slip_mat
	_slipstream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_slipstream)

	# Ấn cổ tự 8 cánh xoay sau chuôi dao khi lơ lửng tại vị trí cũ của gấu.
	_seal_mat = ShaderMaterial.new()
	_seal_mat.shader = SWAP_SHADER
	_seal_mat.set_shader_parameter(&"mode", 1)
	_seal_mat.set_shader_parameter(&"lock_progress", 0.0)
	_seal_mat.set_shader_parameter(&"fade", 0.92)
	_seal_mat.set_shader_parameter(&"intensity", 1.40)
	_seal_mat.set_shader_parameter(&"seed", _rng.randf_range(0.0, 16.0))

	_launch_seal = MeshInstance3D.new()
	var sqm := QuadMesh.new()
	sqm.size = Vector2(2.75, 2.75)
	_launch_seal.mesh = sqm
	_launch_seal.material_override = _seal_mat
	_launch_seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_launch_seal.position = Vector3(0.0, 0.0, -0.78)
	_launch_seal.visible = false
	add_child(_launch_seal)

	# Tia dẫn hướng mảnh trải phía trước mũi dao báo rõ góc sắp phóng lệch pha!
	_aim_mat = ShaderMaterial.new()
	_aim_mat.shader = SWAP_SHADER
	_aim_mat.set_shader_parameter(&"mode", 2)
	_aim_mat.set_shader_parameter(&"lock_progress", 0.0)
	_aim_mat.set_shader_parameter(&"fade", 0.65)
	_aim_mat.set_shader_parameter(&"intensity", 1.32)
	_aim_mat.set_shader_parameter(&"seed", _rng.randf_range(0.0, 16.0))

	_aim_line = MeshInstance3D.new()
	_aim_line.mesh = _build_aim_ribbon_mesh(15.0, 0.65)
	_aim_line.material_override = _aim_mat
	_aim_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_aim_line.position = Vector3(0.0, 0.0, 0.85)
	_aim_line.visible = false
	add_child(_aim_line)

	_light = OmniLight3D.new()
	_light.light_color = Color(0.20, 0.84, 1.0)
	_light.omni_range = 7.2
	_light.light_energy = 2.8
	_light.shadow_enabled = false
	add_child(_light)


static func _build_aim_ribbon_mesh(length: float, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var p0 := Vector3(-hw, 0.0, 0.0)
	var p1 := Vector3(-hw, 0.0, length)
	var p2 := Vector3(hw, 0.0, length)
	var p3 := Vector3(hw, 0.0, 0.0)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p1)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p2)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p2)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p3)
	st.generate_normals()
	return st.commit()
