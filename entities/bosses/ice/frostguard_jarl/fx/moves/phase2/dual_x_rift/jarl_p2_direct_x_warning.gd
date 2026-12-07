class_name JarlP2DirectXWarning
extends Node3D
## Cảnh báo chữ X phát sáng nổi bật trực tiếp tại vị trí Player (bám 0.20s đầu -> khóa cứng 0.30s sau)
## rồi rạch bùng gây sát thương chữ X trực tiếp và kích hoạt Vết Nứt Chữ X Cực Đại (JarlXRift Phase 2 Giant) chạy độc lập.

const WARN_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/dual_x_rift/jarl_p2_x_warning.gdshader")
const RIP_FLASH_DURATION: float = 0.28

enum Stage { TRACKING, LOCKED, RIP_FLASH, DONE }

var _boss: Enemy
var _target: Node3D
var _fx: JarlIceFx
var _p1_data: FrostguardJarlPhase1Data
var _p2_data: FrostguardJarlPhase2Data

var _stage: Stage = Stage.DONE
var _elapsed: float = 0.0
var _floor_y: float = 0.0
var _locked_pos: Vector3 = Vector3.ZERO
var _initial_aim_dir: Vector3 = Vector3.BACK
var _glint_fired: bool = false
var _rip_hit_player: bool = false
var _spawned_rift: JarlXRift

var _ground_mark: MeshInstance3D
var _air_mark: MeshInstance3D
var _mark_mat: ShaderMaterial
var _warn_light: OmniLight3D
var _rip_root: Node3D
var _rip_mats: Array[ShaderMaterial] = []

var _sphere := SphereShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	set_physics_process(false)


## Khởi chạy chuỗi cảnh báo chữ X trực tiếp tại vị trí Player hiện tại (độc lập với FSM của boss).
func launch(
	boss: Enemy,
	fx: JarlIceFx,
	p1_data: FrostguardJarlPhase1Data,
	p2_data: FrostguardJarlPhase2Data,
	target_node: Node3D,
	fallback_pos: Vector3,
	fallback_dir: Vector3
) -> void:
	_boss = boss
	_fx = fx
	_p1_data = p1_data if p1_data != null else FrostguardJarlPhase1Data.new()
	_p2_data = p2_data if p2_data != null else FrostguardJarlPhase2Data.new()
	_target = target_node
	_floor_y = boss.global_position.y if is_instance_valid(boss) else fallback_pos.y
	var start_p := _resolve_target_floor_pos(fallback_pos)
	_locked_pos = start_p
	var flat_dir := Vector3(fallback_dir.x, 0.0, fallback_dir.z)
	_initial_aim_dir = flat_dir.normalized() if flat_dir.length_squared() > 0.001 else Vector3.BACK

	global_position = _locked_pos
	_shape_query.shape = _sphere
	_shape_query.collision_mask = JarlIceFx.LAYER_PLAYER_HURTBOX
	_shape_query.collide_with_areas = true
	_shape_query.collide_with_bodies = false

	_build_warning_visuals()
	_elapsed = 0.0
	_glint_fired = false
	_rip_hit_player = false
	_spawned_rift = null
	_stage = Stage.TRACKING
	set_physics_process(true)


func get_stage_name() -> StringName:
	match _stage:
		Stage.TRACKING:
			return &"TRACKING"
		Stage.LOCKED:
			return &"LOCKED"
		Stage.RIP_FLASH:
			return &"RIP_FLASH"
		_:
			return &"DONE"


func did_rip_hit_player() -> bool:
	return _rip_hit_player


func get_spawned_rift() -> JarlXRift:
	return _spawned_rift


func force_cancel() -> void:
	_stage = Stage.DONE
	set_physics_process(false)
	queue_free()


func on_boss_died() -> void:
	force_cancel()


func _physics_process(delta: float) -> void:
	if _stage == Stage.DONE:
		set_physics_process(false)
		return
	_elapsed += delta

	match _stage:
		Stage.TRACKING:
			_tick_tracking()
		Stage.LOCKED:
			_tick_locked()
		Stage.RIP_FLASH:
			_tick_rip_flash()


func _tick_tracking() -> void:
	var track_dur := maxf(_p2_data.dual_xrift_warn_track, 0.04)
	var u := clampf(_elapsed / track_dur, 0.0, 1.0)
	_locked_pos = _resolve_target_floor_pos(_locked_pos)
	global_position = _locked_pos

	if _mark_mat != null:
		_mark_mat.set_shader_parameter(&"lock_progress", 0.0)
		_mark_mat.set_shader_parameter(&"fade", smoothstep_f(0.0, 0.25, u) * 0.92)
		_mark_mat.set_shader_parameter(&"intensity", lerpf(1.15, 1.32, u))
	if is_instance_valid(_warn_light):
		_warn_light.light_energy = lerpf(1.6, 2.8, u)

	if u >= 1.0:
		_stage = Stage.LOCKED
		_elapsed = 0.0


func _tick_locked() -> void:
	var lock_dur := maxf(_p2_data.dual_xrift_warn_lock, 0.06)
	var u := clampf(_elapsed / lock_dur, 0.0, 1.0)
	# Khóa cứng vị trí để Player có 0.30s phản xạ Dash né ra khỏi vùng rạch chữ X!
	if _mark_mat != null:
		_mark_mat.set_shader_parameter(&"lock_progress", u)
		_mark_mat.set_shader_parameter(&"fade", 0.96)
		_mark_mat.set_shader_parameter(&"intensity", lerpf(1.32, 1.55, u))
	if is_instance_valid(_ground_mark):
		var sc := lerpf(1.06, 0.94, u)
		_ground_mark.scale = Vector3(sc, 1.0, sc)
	if is_instance_valid(_air_mark):
		var asc := lerpf(1.12, 0.92, u)
		_air_mark.scale = Vector3.ONE * asc
	if is_instance_valid(_warn_light):
		_warn_light.light_energy = lerpf(2.8, 5.2, u)

	if not _glint_fired and u >= 0.60:
		_glint_fired = true
		var host: Node = get_parent() if get_parent() != null else self
		JarlSlashAftermath.spawn_anticipation_flare(host, _locked_pos + Vector3.UP * 1.45, 2.45, 0.18)

	if u >= 1.0:
		_erupt_direct_giant_x_rift()


func _erupt_direct_giant_x_rift() -> void:
	# 1. Ẩn dấu cảnh báo ngay khoảnh khắc rạch bùng.
	if is_instance_valid(_ground_mark):
		_ground_mark.visible = false
	if is_instance_valid(_air_mark):
		_air_mark.visible = false

	var rip_r := maxf(_p2_data.dual_xrift_rip_radius, 1.0)
	var rip_center := _locked_pos + Vector3.UP * 1.15

	# 2. Gây sát thương rạch chữ X trực tiếp ngay tại điểm khóa (nếu Player không kịp né khỏi dấu X!).
	if get_world_3d() != null:
		var space := get_world_3d().direct_space_state
		_sphere.radius = rip_r
		_shape_query.transform = Transform3D(Basis.IDENTITY, rip_center)
		for hit: Dictionary in space.intersect_shape(_shape_query, 6):
			var hb := hit["collider"] as HurtboxComponent
			if hb != null and hb.owner is Player:
				_rip_hit_player = true
				var p_node := hb.owner as Node3D
				var push_dir := (p_node.global_position - _locked_pos).slide(Vector3.UP)
				if push_dir.length_squared() < 0.01:
					push_dir = _initial_aim_dir
				push_dir = push_dir.normalized() if push_dir.length_squared() > 0.001 else Vector3.BACK
				var src: Node = _boss if is_instance_valid(_boss) else null
				var info := DamageInfo.new(_p2_data.dual_xrift_rip_damage, DamageInfo.Type.ICE, push_dir * _p2_data.dual_xrift_rip_knockback, src)
				info.direction = push_dir
				hb.receive_hit(info)
				break

	# 3. Chớp 2 đường rạch chữ X 2 tầng stylized + sóng chấn động mặt sàn + rung màn hình.
	_build_rip_slash_flash(rip_r)
	var host: Node = get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_shockwave_v2(host, _locked_pos + Vector3.UP * 0.08, 0.45, rip_r * 1.65, 0.36, Vector3.UP)
	if is_instance_valid(_fx):
		_fx.spawn_shatter_burst(rip_center, 22, 8.8, 1.15)
	if _p2_data.dual_dash_screen_shake > 0.01:
		ScreenShake.add_trauma(_p2_data.dual_dash_screen_shake)

	# 4. Sinh Vết Nứt Chữ X Cực Đại (JarlXRift chế độ Phase 2 Giant: KHÔNG bắn projectile, đứng khóa 3.0s -> xoay 360° -> lao nổ tường).
	if is_instance_valid(_fx) and is_instance_valid(_boss):
		var aim_dir := _initial_aim_dir
		if is_instance_valid(_target):
			var to_t := (_target.global_position - _locked_pos).slide(Vector3.UP)
			if to_t.length_squared() > 0.04:
				aim_dir = to_t.normalized()
		var rift := JarlXRift.new()
		rift.name = &"JarlP2GiantXRift"
		_fx.mount_arena_hazard(_boss, rift)
		var spawn_pos := Vector3(_locked_pos.x, _floor_y + maxf(_p2_data.dual_xrift_hover_height, 1.2), _locked_pos.z)
		rift.launch_phase2_giant(_boss, _fx, _p1_data, _p2_data, spawn_pos, aim_dir)
		_spawned_rift = rift

	_stage = Stage.RIP_FLASH
	_elapsed = 0.0


func _tick_rip_flash() -> void:
	var u := clampf(_elapsed / RIP_FLASH_DURATION, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.2)
	var fade_v := 1.0 - smoothstep_f(0.28, 1.0, u)
	for m: ShaderMaterial in _rip_mats:
		m.set_shader_parameter(&"arc_head", lerpf(0.25, 1.10, ease_u))
		m.set_shader_parameter(&"arc_tail", lerpf(-0.08, 1.08, u * u))
		m.set_shader_parameter(&"fade", fade_v)
	if is_instance_valid(_warn_light):
		_warn_light.light_energy = lerpf(5.8, 0.0, u)
	if u >= 1.0:
		_stage = Stage.DONE
		set_physics_process(false)
		queue_free()


func _build_warning_visuals() -> void:
	var rip_r := maxf(_p2_data.dual_xrift_rip_radius, 1.0)
	var mark_sz := rip_r * 2.05
	_mark_mat = ShaderMaterial.new()
	_mark_mat.shader = WARN_SHADER
	_mark_mat.set_shader_parameter(&"mode", 1)
	_mark_mat.set_shader_parameter(&"lock_progress", 0.0)
	_mark_mat.set_shader_parameter(&"fade", 0.0)
	_mark_mat.set_shader_parameter(&"intensity", 1.25)
	_mark_mat.set_shader_parameter(&"seed", randf_range(0.0, 20.0))

	# Dấu X nằm phẳng sát sàn biểu thị chính xác bán kính hitbox rạch mở.
	_ground_mark = MeshInstance3D.new()
	_ground_mark.name = &"DirectXGroundMark"
	var pm := PlaneMesh.new()
	pm.size = Vector2(mark_sz, mark_sz)
	_ground_mark.mesh = pm
	_ground_mark.material_override = _mark_mat
	_ground_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_mark.position = Vector3(0.0, 0.065, 0.0)
	add_child(_ground_mark)

	# Dấu X dựng nghiêng về hướng camera chéo phía trên để nổi bật tức thì giữa chiến trường 38m!
	_air_mark = MeshInstance3D.new()
	_air_mark.name = &"DirectXAirMark"
	var qm := QuadMesh.new()
	qm.size = Vector2(mark_sz * 0.88, mark_sz * 0.88)
	_air_mark.mesh = qm
	_air_mark.material_override = _mark_mat
	_air_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_air_mark.position = Vector3(0.0, 1.55, 0.0)
	_air_mark.rotation_degrees = Vector3(-36.0, 0.0, 0.0)
	add_child(_air_mark)

	_warn_light = OmniLight3D.new()
	_warn_light.light_color = Color(0.18, 0.82, 1.0)
	_warn_light.omni_range = rip_r * 3.2
	_warn_light.light_energy = 1.8
	_warn_light.shadow_enabled = false
	_warn_light.position = Vector3(0.0, 1.35, 0.0)
	add_child(_warn_light)


func _build_rip_slash_flash(rip_r: float) -> void:
	_rip_root = Node3D.new()
	_rip_root.name = &"DirectXRipFlash"
	_rip_root.position = Vector3(0.0, 1.45, 0.0)
	_rip_root.rotation_degrees = Vector3(-34.0, 0.0, 0.0)
	add_child(_rip_root)
	_rip_mats.clear()

	var bar_len := rip_r * 2.55
	var bar_w := clampf(rip_r * 0.42, 0.72, 1.65)
	for i: int in range(2):
		var mat := ShaderMaterial.new()
		mat.shader = WARN_SHADER
		mat.set_shader_parameter(&"mode", 2)
		mat.set_shader_parameter(&"layer_role", 0.0)
		mat.set_shader_parameter(&"arc_head", 0.35)
		mat.set_shader_parameter(&"arc_tail", -0.05)
		mat.set_shader_parameter(&"fade", 1.0)
		mat.set_shader_parameter(&"intensity", 1.45)
		mat.set_shader_parameter(&"seed", float(i) * 6.3 + 1.7)
		var qm := QuadMesh.new()
		qm.size = Vector2(bar_len, bar_w)
		var mi := MeshInstance3D.new()
		mi.mesh = qm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.rotation_degrees = Vector3(0.0, 0.0, 45.0 if i == 0 else -45.0)
		_rip_root.add_child(mi)
		_rip_mats.append(mat)


func _resolve_target_floor_pos(fallback: Vector3) -> Vector3:
	if is_instance_valid(_target):
		return Vector3(_target.global_position.x, _floor_y, _target.global_position.z)
	return Vector3(fallback.x, _floor_y, fallback.z)


static func smoothstep_f(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / maxf(e1 - e0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)
