class_name JarlP2EarthSplitFx
extends Node3D
## Tổ hợp VFX & điều phối cho Đòn #6 Phase 2 — Đại Rìu Cực Đại Chẻ Đôi Mặt Đất & 6 Vệt Nứt Truy Đuổi Luân Phiên:
## 1) Vết chém dọc stylized 2 tầng cực đại giáng thẳng từ trên cao + Ấn hoa băng 8 cánh Bắc Âu + sóng âm;
## 2) Khe vực băng sâu thẳm rạch toạc chẻ đôi đấu trường từ chân gấu đến hết chiều dài slam_split_length (dừng sát tường)
##    + 2 hàng vách tinh thể băng nghiêng bung dọc 2 mép khe + hitbox đường thẳng gây tối đa 1 hit;
## 3) Phóng luân phiên 6 vệt nứt băng đuổi (1-Trái, 2-Phải, ..., 6-Phải, cách nhau 0.50s) chạy ngoằn ngoèo và chỉ bẻ hướng mỗi 1.0s;
## 4) Phương án 2.B: Ngay khi 1 vệt nứt đâm xuyên Player (Impaled) -> lập tức NGỪNG sinh các vệt còn lại và DỪNG + XÓA toàn bộ vệt nứt khác!

signal finished

const SPLIT_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/axe/giant_slam_p2/jarl_p2_earth_split.gdshader")
const WANDERING_FISSURE_SCRIPT := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/axe/giant_slam_p2/jarl_p2_wandering_fissure.gd")

const RIP_DURATION: float = 0.18
const VERT_SLASH_DURATION: float = 0.36
const SEAL_DURATION: float = 0.44
const FIRST_FISSURE_DELAY: float = 0.16
const CLOSE_DURATION: float = 0.72

var _boss: Enemy
var _fx: JarlIceFx
var _data: FrostguardJarlPhase2Data

var _origin: Vector3 = Vector3.ZERO
var _forward: Vector3 = Vector3.BACK
var _right: Vector3 = Vector3.RIGHT
var _floor_y: float = 0.0
var _split_len: float = 24.0
var _split_width: float = 4.2
var _elapsed: float = 0.0
var _closing: bool = false
var _close_elapsed: float = 0.0

var _main_hit_player: bool = false
var _checked_dist: float = 0.0
var _impale_aborted: bool = false

var _target_fissure_count: int = 6
var _fissures_spawned: int = 0
var _next_fissure_time: float = FIRST_FISSURE_DELAY
var _spawned_sides: PackedInt32Array = PackedInt32Array()
var _total_reaim_count: int = 0
var _active_fissures: Array[WANDERING_FISSURE_SCRIPT] = []

var _chasm_mesh: MeshInstance3D
var _chasm_mat: ShaderMaterial
var _vert_core_mesh: MeshInstance3D
var _vert_core_mat: ShaderMaterial
var _vert_veil_mesh: MeshInstance3D
var _vert_veil_mat: ShaderMaterial
var _seal_mesh: MeshInstance3D
var _seal_mat: ShaderMaterial
var _bank_root: Node3D
var _bank_nodes: Array[MeshInstance3D] = []
var _bank_trigger_u: PackedFloat32Array = PackedFloat32Array()
var _bank_target_scales: Array[Vector3] = []
var _bank_mat: ShaderMaterial
var _impact_light: OmniLight3D

var _ray := PhysicsRayQueryParameters3D.new()
var _box := BoxShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_physics_process(false)


## Khởi chạy cú chẻ đôi mặt đất + chuỗi 6 vệt nứt đuổi luân phiên 2 bên Trái / Phải.
func launch(
	boss: Enemy,
	fx: JarlIceFx,
	data: FrostguardJarlPhase2Data,
	boss_floor_pos: Vector3,
	impact_floor_pos: Vector3,
	forward_dir: Vector3
) -> void:
	_boss = boss
	_fx = fx
	_data = data if data != null else FrostguardJarlPhase2Data.new()
	_rng.randomize()

	top_level = true
	global_transform = Transform3D.IDENTITY
	_floor_y = boss_floor_pos.y
	var flat_fwd := Vector3(forward_dir.x, 0.0, forward_dir.z)
	_forward = flat_fwd.normalized() if flat_fwd.length_squared() > 0.001 else Vector3.BACK
	# Hệ trục: +forward là hướng chẻ, +right = forward.cross(UP) bên Phải gấu, -right bên Trái gấu.
	_right = Vector3(-_forward.z, 0.0, _forward.x).normalized()
	_origin = Vector3(boss_floor_pos.x, _floor_y, boss_floor_pos.z) + _forward * 1.15
	_split_width = maxf(_data.slam_split_width, 1.6)
	_target_fissure_count = maxi(_data.slam_fissure_count, 0)

	_ray.collision_mask = JarlIceFx.LAYER_WORLD
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true
	_shape_query.shape = _box
	_shape_query.collision_mask = JarlIceFx.LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false

	_split_len = _measure_split_length(maxf(_data.slam_split_length, 6.0))
	_elapsed = 0.0
	_closing = false
	_close_elapsed = 0.0
	_main_hit_player = false
	_checked_dist = 0.0
	_impale_aborted = false
	_fissures_spawned = 0
	_next_fissure_time = FIRST_FISSURE_DELAY
	_spawned_sides.clear()
	_total_reaim_count = 0
	_active_fissures.clear()

	_build_earth_split_visuals(impact_floor_pos)

	# Quét sát thương đường chẻ chính ngay khoảnh khắc đập Đại Rìu (trước HitStop để cú khựng hình khớp đòn trúng).
	_sweep_main_split_damage(0.0, _split_len)

	# Chấn động tức thì ngay khoảnh khắc Đại Rìu giáng xuống mặt sàn.
	if _data.slam_hitstop_duration > 0.005:
		HitStop.stop(_data.slam_hitstop_duration)
	if _data.slam_screen_shake > 0.01:
		ScreenShake.add_trauma(_data.slam_screen_shake)
	if is_instance_valid(_fx):
		_fx.spawn_shatter_burst(impact_floor_pos + Vector3.UP * 0.9, 36, 12.2, 1.35)
	var host: Node = get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_shockwave_v2(host, impact_floor_pos + Vector3.UP * 0.11, 0.65, maxf(_split_width * 2.15, 7.2), 0.46, Vector3.UP)
	JarlSlashAftermath.spawn_anticipation_flare(host, impact_floor_pos + Vector3.UP * 1.4, 3.8, 0.24)

	set_physics_process(true)


func did_main_split_hit_player() -> bool:
	return _main_hit_player


func get_fissures_spawned_count() -> int:
	return _fissures_spawned


func get_spawned_fissure_sides() -> PackedInt32Array:
	return _spawned_sides.duplicate()


func get_total_reaim_count() -> int:
	return _total_reaim_count


func get_active_fissures() -> Array:
	var out: Array = []
	for f: WANDERING_FISSURE_SCRIPT in _active_fissures:
		if is_instance_valid(f):
			out.append(f)
	return out


func get_non_impaling_active_count() -> int:
	var count := 0
	for f: WANDERING_FISSURE_SCRIPT in _active_fissures:
		if is_instance_valid(f) and f.is_actively_chasing():
			count += 1
	return count


func force_cancel() -> void:
	for f: WANDERING_FISSURE_SCRIPT in _active_fissures.duplicate():
		if is_instance_valid(f):
			f.force_cancel()
	_active_fissures.clear()
	set_physics_process(false)
	finished.emit()
	queue_free()


func on_boss_died() -> void:
	force_cancel()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	_prune_freed_fissures()

	# 1. Mở toạc khe vực băng chính dọc đường bổ rìu & quét hitbox đường thẳng (tối đa 1 hit).
	var rip_u := clampf(_elapsed / RIP_DURATION, 0.0, 1.0)
	var ease_rip := lerpf(0.32, 1.0, 1.0 - pow(1.0 - rip_u, 2.2))
	if _chasm_mat != null:
		_chasm_mat.set_shader_parameter(&"progress", ease_rip * 1.05)

	var reach_now := _split_len * ease_rip
	if not _main_hit_player and reach_now > _checked_dist + 0.15:
		_sweep_main_split_damage(_checked_dist, reach_now)
		_checked_dist = reach_now

	# 2. Bật trồi 2 hàng vách tinh thể băng dọc 2 mép khe theo đúng nhịp rạch toạc mặt sàn!
	for i: int in range(_bank_nodes.size()):
		var mi := _bank_nodes[i]
		if not is_instance_valid(mi):
			continue
		var trig := _bank_trigger_u[i]
		if ease_rip >= trig:
			var local_u := clampf((ease_rip - trig) / 0.16, 0.0, 1.0)
			var pop := 1.0 - pow(1.0 - local_u, 3.0)
			var ts := _bank_target_scales[i]
			var shrink := 1.0 - _smoothstep(0.25, 0.95, _close_elapsed / CLOSE_DURATION) if _closing else 1.0
			mi.visible = true
			mi.scale = Vector3(ts.x * pop * maxf(shrink, 0.02), ts.y * pop * maxf(shrink, 0.02), ts.z * pop * maxf(shrink, 0.02))

	# 3. Vết chém dọc 2 tầng & Ấn hoa băng 8 cánh lóe mạnh rồi tan gọn sau pha đập.
	_tick_vertical_slash_and_seal()

	# 4. Phóng luân phiên 6 vệt nứt băng đuổi (1-Trái, 2-Phải, ...) nếu chưa bị ngắt bởi Impale!
	if not _impale_aborted and _fissures_spawned < _target_fissure_count and _elapsed >= _next_fissure_time:
		_spawn_next_alternating_fissure()
		_next_fissure_time = _elapsed + maxf(_data.slam_fissure_spawn_interval, 0.08)

	# 5. Bắt đầu khép khe vực chính khi toàn bộ vệt nứt đã sinh & kết thúc (hoặc ngay sau pha impale kết thúc).
	var all_fissures_done := (_impale_aborted or _fissures_spawned >= _target_fissure_count) and _active_fissures.is_empty()
	if not _closing and all_fissures_done and _elapsed >= 0.85:
		_closing = true
		_close_elapsed = 0.0

	if _closing:
		_close_elapsed += delta
		var cu := clampf(_close_elapsed / CLOSE_DURATION, 0.0, 1.0)
		if _chasm_mat != null:
			_chasm_mat.set_shader_parameter(&"close_progress", cu)
			_chasm_mat.set_shader_parameter(&"fade", 1.0 - _smoothstep(0.55, 1.0, cu))
		if _bank_mat != null:
			_bank_mat.set_shader_parameter(&"crack_intensity", cu)
		if cu >= 1.0:
			set_physics_process(false)
			finished.emit()
			queue_free()


func _spawn_next_alternating_fissure() -> void:
	# Luân phiên chuẩn: chỉ số chẵn (0, 2, 4) = bên TRÁI (-1); chỉ số lẻ (1, 3, 5) = bên PHẢI (+1)!
	var side: int = -1 if (_fissures_spawned % 2 == 0) else 1
	var frac := clampf(0.14 + float(_fissures_spawned) * 0.11, 0.14, 0.72)
	var bank_dist := minf(_split_len * frac, maxf(_split_len - 2.0, 1.5))
	var lateral := _right * (float(side) * maxf(_split_width * 0.56, 1.45))
	var spawn_pos := _origin + _forward * bank_dist + lateral
	spawn_pos = _clamp_point_inside_arena(spawn_pos)

	# Góc xuất phát xòe ra 2 bên khe chẻ ~42° (trái / phải) để 6 vệt tỏa ra rõ ràng rồi mới uốn lượn về Player!
	var out_ang := deg_to_rad(float(side) * _rng.randf_range(34.0, 50.0))
	var init_dir := _forward.rotated(Vector3.UP, -out_ang).normalized()

	var fissure: WANDERING_FISSURE_SCRIPT = WANDERING_FISSURE_SCRIPT.new()
	fissure.name = StringName("JarlP2WanderingFissure_%d" % _fissures_spawned)
	var host: Node = get_parent() if get_parent() != null else self
	host.add_child(fissure)
	fissure.impaled_player.connect(_on_fissure_impaled, CONNECT_ONE_SHOT)
	fissure.reaimed.connect(_on_fissure_reaimed)
	fissure.finished.connect(_on_fissure_finished, CONNECT_ONE_SHOT)
	fissure.launch(_boss, _fx, _data, spawn_pos, init_dir)

	_active_fissures.append(fissure)
	_spawned_sides.append(side)
	_fissures_spawned += 1

	if is_instance_valid(_fx):
		_fx.spawn_shatter_burst(spawn_pos + Vector3.UP * 0.45, 7, 5.8, 0.78)


## Phương án 2.B: Khi 1 vệt nứt đã đâm xuyên Player -> NGỪNG sinh các vệt còn lại & DỪNG BIẾN MẤT ngay toàn bộ vệt khác!
func _on_fissure_impaled(catcher: Node, _player: Player) -> void:
	_impale_aborted = true
	for f: WANDERING_FISSURE_SCRIPT in _active_fissures.duplicate():
		if is_instance_valid(f) and f != catcher:
			f.halt_and_vanish()


func _on_fissure_reaimed(_fissure: Node) -> void:
	_total_reaim_count += 1


func _on_fissure_finished(fissure: Node) -> void:
	_active_fissures.erase(fissure)


func _prune_freed_fissures() -> void:
	for i: int in range(_active_fissures.size() - 1, -1, -1):
		if not is_instance_valid(_active_fissures[i]):
			_active_fissures.remove_at(i)


func _sweep_main_split_damage(from_d: float, to_d: float) -> void:
	if get_world_3d() == null:
		return
	var seg_len := maxf(to_d - from_d, 0.6)
	var mid_d := (from_d + to_d) * 0.5
	var center := _origin + _forward * mid_d + Vector3.UP * 1.2
	var yaw := atan2(_forward.x, _forward.z)
	_box.size = Vector3(_split_width, 2.4, seg_len + 0.8)
	_shape_query.transform = Transform3D(Basis(Vector3.UP, yaw), center)

	var space := get_world_3d().direct_space_state
	for hit: Dictionary in space.intersect_shape(_shape_query, 6):
		var hb := hit["collider"] as HurtboxComponent
		if hb == null or not (hb.owner is Player):
			continue
		var p_node := hb.owner as Node3D
		var to_p := (p_node.global_position - center).slide(Vector3.UP)
		var side_sign := 1.0 if to_p.dot(_right) >= 0.0 else -1.0
		var push_dir := (_right * side_sign * 0.78 + _forward * 0.62).normalized()
		var src: Node = _boss if is_instance_valid(_boss) else null
		var info := DamageInfo.new(_data.slam_split_damage, DamageInfo.Type.ICE, push_dir * _data.slam_split_knockback, src)
		info.direction = push_dir
		if hb.receive_hit(info):
			_main_hit_player = true
			return


func _tick_vertical_slash_and_seal() -> void:
	var vu := clampf(_elapsed / VERT_SLASH_DURATION, 0.0, 1.0)
	if is_instance_valid(_vert_core_mesh):
		_vert_core_mesh.visible = vu < 1.0
		if _vert_core_mat != null:
			_vert_core_mat.set_shader_parameter(&"progress", clampf(0.68 + vu * 2.8, 0.0, 1.08))
			_vert_core_mat.set_shader_parameter(&"close_progress", _smoothstep(0.36, 1.0, vu))
			_vert_core_mat.set_shader_parameter(&"fade", 1.0 - _smoothstep(0.48, 1.0, vu))
	if is_instance_valid(_vert_veil_mesh):
		_vert_veil_mesh.visible = vu < 1.0
		if _vert_veil_mat != null:
			_vert_veil_mat.set_shader_parameter(&"progress", clampf(0.62 + vu * 2.6, 0.0, 1.08))
			_vert_veil_mat.set_shader_parameter(&"close_progress", _smoothstep(0.32, 1.0, vu))
			_vert_veil_mat.set_shader_parameter(&"fade", (1.0 - _smoothstep(0.44, 1.0, vu)) * 0.92)

	var su := clampf(_elapsed / SEAL_DURATION, 0.0, 1.0)
	if is_instance_valid(_seal_mesh):
		_seal_mesh.visible = su < 1.0
		_seal_mesh.scale = Vector3.ONE * lerpf(0.62, 1.42, 1.0 - pow(1.0 - su, 2.2))
		if _seal_mat != null:
			_seal_mat.set_shader_parameter(&"progress", lerpf(0.34, 1.0, 1.0 - pow(1.0 - su, 2.0)))
			_seal_mat.set_shader_parameter(&"fade", 1.0 - _smoothstep(0.30, 1.0, su))

	if is_instance_valid(_impact_light):
		_impact_light.light_energy = lerpf(9.5, 0.0, clampf(_elapsed / 0.65, 0.0, 1.0))


func _build_earth_split_visuals(impact_pos: Vector3) -> void:
	var seed_v := _rng.randf_range(0.0, 24.0)
	var yaw := atan2(_forward.x, _forward.z)

	# --- 1. Khe vực băng sâu thẳm chẻ đôi mặt đất (nâng trên decal bông tuyết sàn & ưu tiên vẽ cao) ---
	_chasm_mat = ShaderMaterial.new()
	_chasm_mat.shader = SPLIT_SHADER
	_chasm_mat.render_priority = 3
	_chasm_mat.set_shader_parameter(&"mode", 0)
	_chasm_mat.set_shader_parameter(&"progress", 0.34)
	_chasm_mat.set_shader_parameter(&"close_progress", 0.0)
	_chasm_mat.set_shader_parameter(&"split_length", _split_len)
	_chasm_mat.set_shader_parameter(&"fade", 0.99)
	_chasm_mat.set_shader_parameter(&"intensity", 1.48)
	_chasm_mat.set_shader_parameter(&"seed", seed_v)

	_chasm_mesh = MeshInstance3D.new()
	_chasm_mesh.name = &"EarthSplitChasm"
	var pm := PlaneMesh.new()
	# UV.y tăng theo +Z -> đặt mặt phẳng xoay theo hướng chẻ _forward để vết chẻ chạy từ _origin -> _origin + _forward * _split_len!
	pm.size = Vector2(_split_width * 1.75, _split_len)
	pm.material = _chasm_mat
	_chasm_mesh.mesh = pm
	_chasm_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chasm_mesh.position = _origin + _forward * (_split_len * 0.5) + Vector3.UP * 0.145
	_chasm_mesh.rotation = Vector3(0.0, yaw, 0.0)
	add_child(_chasm_mesh)

	# --- 2. Vết chém dọc stylized 2 tầng cực đại giáng từ trời xuống khe chẻ ---
	var v_len := minf(_split_len * 0.85, 18.5)
	var v_h := clampf(_split_width * 1.35, 4.4, 7.2)

	_vert_core_mat = ShaderMaterial.new()
	_vert_core_mat.shader = SPLIT_SHADER
	_vert_core_mat.render_priority = 6
	_vert_core_mat.set_shader_parameter(&"mode", 1)
	_vert_core_mat.set_shader_parameter(&"layer_role", 0.0)
	_vert_core_mat.set_shader_parameter(&"progress", 0.68)
	_vert_core_mat.set_shader_parameter(&"fade", 1.0)
	_vert_core_mat.set_shader_parameter(&"intensity", 1.56)
	_vert_core_mat.set_shader_parameter(&"seed", seed_v + 4.2)

	_vert_core_mesh = MeshInstance3D.new()
	_vert_core_mesh.name = &"VerticalSlamAfterSlashCore"
	var qm_c := QuadMesh.new()
	qm_c.size = Vector2(v_len, v_h)
	qm_c.material = _vert_core_mat
	_vert_core_mesh.mesh = qm_c
	_vert_core_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Căn mặt đáy luôn cao hơn sàn Y >= 0.18m để tuyệt đối không cắt xuyên mặt đất.
	_vert_core_mesh.position = _origin + _forward * (v_len * 0.46) + Vector3.UP * (v_h * 0.5 + 0.18)
	_vert_core_mesh.rotation = Vector3(0.0, yaw + PI * 0.5, 0.0)
	add_child(_vert_core_mesh)

	_vert_veil_mat = ShaderMaterial.new()
	_vert_veil_mat.shader = SPLIT_SHADER
	_vert_veil_mat.render_priority = 5
	_vert_veil_mat.set_shader_parameter(&"mode", 1)
	_vert_veil_mat.set_shader_parameter(&"layer_role", 1.0)
	_vert_veil_mat.set_shader_parameter(&"progress", 0.62)
	_vert_veil_mat.set_shader_parameter(&"fade", 0.92)
	_vert_veil_mat.set_shader_parameter(&"intensity", 1.32)
	_vert_veil_mat.set_shader_parameter(&"seed", seed_v + 8.7)

	_vert_veil_mesh = MeshInstance3D.new()
	_vert_veil_mesh.name = &"VerticalSlamAfterSlashVeil"
	var qm_v := QuadMesh.new()
	qm_v.size = Vector2(v_len * 1.08, v_h * 1.40)
	qm_v.material = _vert_veil_mat
	_vert_veil_mesh.mesh = qm_v
	_vert_veil_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vert_veil_mesh.position = _origin + _forward * (v_len * 0.47) + Vector3.UP * (v_h * 0.70 + 0.18)
	_vert_veil_mesh.rotation = Vector3(0.0, yaw + PI * 0.5, 0.0)
	add_child(_vert_veil_mesh)

	# --- 3. Ấn hoa băng 8 cánh Bắc Âu bung tại điểm đập Đại Rìu ---
	_seal_mat = ShaderMaterial.new()
	_seal_mat.shader = SPLIT_SHADER
	_seal_mat.render_priority = 5
	_seal_mat.set_shader_parameter(&"mode", 2)
	_seal_mat.set_shader_parameter(&"progress", 0.34)
	_seal_mat.set_shader_parameter(&"fade", 1.0)
	_seal_mat.set_shader_parameter(&"intensity", 1.44)
	_seal_mat.set_shader_parameter(&"seed", seed_v + 12.1)

	_seal_mesh = MeshInstance3D.new()
	_seal_mesh.name = &"SlamNordicFrostSeal"
	var spm := PlaneMesh.new()
	spm.size = Vector2(maxf(_split_width * 2.55, 9.6), maxf(_split_width * 2.55, 9.6))
	spm.material = _seal_mat
	_seal_mesh.mesh = spm
	_seal_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_seal_mesh.position = Vector3(impact_pos.x, _floor_y + 0.175, impact_pos.z)
	_seal_mesh.scale = Vector3.ONE * 0.62
	add_child(_seal_mesh)

	# --- 4. Hai hàng vách tinh thể băng nghiêng xé đôi dọc 2 bờ khe chẻ (hệ trục thuận det = +1 để không bị lật mặt cull_back) ---
	_bank_root = Node3D.new()
	_bank_root.name = &"EarthSplitCrystalBanks"
	add_child(_bank_root)
	_bank_mat = JarlIceFx.get_crystal_material().duplicate() as ShaderMaterial
	_bank_mat.set_shader_parameter(&"deep_color", Color(0.012, 0.08, 0.46, 1.0))
	_bank_mat.set_shader_parameter(&"core_color", Color(0.10, 0.62, 1.0, 1.0))
	_bank_mat.set_shader_parameter(&"crack_intensity", 0.0)
	_bank_mat.set_shader_parameter(&"glow_boost", 0.85)

	var cluster_variants := JarlSlashMeshes.get_cluster_meshes()
	var bank_meshes: Array[ArrayMesh] = []
	for cm: ArrayMesh in cluster_variants:
		var dup := cm.duplicate() as ArrayMesh
		if dup.get_surface_count() > 0:
			dup.surface_set_material(0, _bank_mat)
		bank_meshes.append(dup)

	var pairs := clampi(int(roundf(_split_len / 2.15)), 5, 13)
	for i: int in range(pairs):
		var u := (float(i) + 0.40) / float(pairs)
		var d_along := u * (_split_len - 1.0)
		var size_taper := lerpf(1.22, 0.58, u)
		for side: int in [-1, 1]:
			var bank_off := _right * (float(side) * (_split_width * 0.46 + _rng.randf_range(0.08, 0.34)))
			var pos := _origin + _forward * (d_along + _rng.randf_range(-0.30, 0.30)) + bank_off
			var h_val := _rng.randf_range(1.95, 3.10) * size_taper
			var r_val := _rng.randf_range(0.68, 0.96) * size_taper
			var lean_dir := (_right * float(side) * 0.48 + _forward * 0.18 + Vector3.UP).normalized()
			var up_ref := Vector3.UP if absf(lean_dir.y) < 0.92 else Vector3.FORWARD
			var bx := up_ref.cross(lean_dir).normalized()
			# Hệ trục tay phải chuẩn (bx x lean_dir = bz, det = +1) tránh lật mặt trong tinh thể!
			var bz := bx.cross(lean_dir).normalized()

			var mi := MeshInstance3D.new()
			mi.mesh = bank_meshes[_rng.randi_range(0, bank_meshes.size() - 1)]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = pos
			mi.basis = Basis(bx, lean_dir, bz)
			var trig := u * 0.88
			var target_sc := Vector3(r_val, h_val, r_val)
			if trig <= 0.32:
				mi.visible = true
				mi.scale = target_sc * 0.62
			else:
				mi.visible = false
				mi.scale = Vector3(0.05, 0.05, 0.05)
			_bank_root.add_child(mi)
			_bank_nodes.append(mi)
			_bank_trigger_u.append(trig)
			_bank_target_scales.append(target_sc)

	_impact_light = OmniLight3D.new()
	_impact_light.light_color = Color(0.20, 0.84, 1.0)
	_impact_light.omni_range = 14.0
	_impact_light.light_energy = 8.5
	_impact_light.shadow_enabled = false
	_impact_light.position = Vector3(impact_pos.x, _floor_y + 1.8, impact_pos.z)
	add_child(_impact_light)


func _measure_split_length(max_len: float) -> float:
	if get_world_3d() == null:
		return max_len
	var space := get_world_3d().direct_space_state
	_ray.from = _origin + Vector3.UP * 1.15
	_ray.to = _origin + _forward * max_len + Vector3.UP * 1.15
	var hit := space.intersect_ray(_ray)
	if hit.is_empty():
		return max_len
	var dist := Vector2(hit["position"].x - _origin.x, hit["position"].z - _origin.z).length()
	return clampf(dist - 0.65, 3.0, max_len)


func _clamp_point_inside_arena(pt: Vector3) -> Vector3:
	if get_world_3d() == null:
		return pt
	var space := get_world_3d().direct_space_state
	_ray.from = _origin + Vector3.UP * 1.1
	_ray.to = Vector3(pt.x, _floor_y + 1.1, pt.z)
	var hit := space.intersect_ray(_ray)
	if hit.is_empty():
		return pt
	var wp: Vector3 = hit["position"]
	var wn := Vector3(hit["normal"].x, 0.0, hit["normal"].z).normalized()
	return Vector3(wp.x, _floor_y, wp.z) + wn * 0.9


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
