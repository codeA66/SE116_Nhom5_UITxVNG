class_name Jarl2HSlam
extends EnemyState
## Đòn 2H_slam: kết tinh rìu 2 tay -> giơ cao lóe sáng + bổ thẳng đập rìu xuống đúng đầu lưỡi rìu ->
## tạo hố băng + vệt nứt chạy dí Player suốt 4s (hoặc dừng sớm nếu đâm xuyên Player),
## giữ nguyên thế rìu cắm sàn cho tới khi rạn sáng đồng loạt nổ vỡ hết băng.

const CLIP := &"CombatMelee/Melee_2H_Slam"
## Mốc bắt đầu đoạn đứng dậy mượt có sẵn trong clip Melee_2H_Slam (hips.y từ 0.45 nâng mượt lên 0.96 ở 2.83s).
const RECOVER_START_TIME: float = 1.67

enum Phase { WINDUP, SLAM_HOLD, RECOVER }

var _jarl: FrostguardJarl
var _anim: AnimationPlayer
var _phase: Phase = Phase.WINDUP
var _clip_len: float = 2.83
var _fissure: JarlHomingFissure
var _windup_flared: bool = false
var _smear_spawned: bool = false
var _resonance_halo: MeshInstance3D
var _ray := PhysicsRayQueryParameters3D.new()


func enter(_previous: StringName) -> void:
	_jarl = enemy as FrostguardJarl
	_anim = _jarl.animation_player()
	_phase = Phase.WINDUP
	_fissure = null
	_windup_flared = false
	_smear_spawned = false
	_clear_resonance_halo()
	_jarl.velocity = Vector3.ZERO
	_jarl.face_target_instantly()

	_ray.collision_mask = JarlIceFx.LAYER_WORLD
	_ray.collide_with_areas = false
	_ray.collide_with_bodies = true

	var d := _jarl.phase1_data
	_clip_len = _anim.get_animation(CLIP).length if _anim.has_animation(CLIP) else 2.83
	_jarl.play_action(CLIP, 1.0, 0.08)
	_anim.speed_scale = d.slam_windup_speed
	_jarl.vfx.begin_conjure(FrostguardJarlVfx.WeaponMode.ICE_AXE, d.conjure_duration, _jarl.ice_fx, d.shatter_shard_count)


func exit() -> void:
	if _anim != null:
		_anim.speed_scale = 1.0
	_clear_resonance_halo()
	if is_instance_valid(_jarl) and _jarl.vfx != null:
		_jarl.vfx.set_weapon_glow_boost(0.0)
		_jarl.vfx.set_weapon_crack(0.0, 0.0)
	if is_instance_valid(_fissure):
		_fissure.force_cancel()


func physics_update(delta: float) -> void:
	if _jarl == null or _jarl.is_dead():
		return
	_jarl.apply_gravity(delta)
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0
	_jarl.move_and_slide()

	var d := _jarl.phase1_data
	var pos_t := _anim.current_animation_position if _anim.current_animation == CLIP else _clip_len
	if is_instance_valid(_resonance_halo):
		_resonance_halo.rotation.y += delta * 3.8

	match _phase:
		Phase.WINDUP:
			_jarl.turn_toward_target(delta, d.turn_speed * 0.7)
			_anim.speed_scale = d.slam_windup_speed
			# Tăng sáng tụ năng lượng dọc đầu rìu khi gấu giơ rìu lên đỉnh đầu chuẩn bị bổ.
			var charge_t := clampf((pos_t - d.slam_impact_time * 0.42) / maxf(d.slam_impact_time * 0.58, 0.05), 0.0, 1.0)
			_jarl.vfx.set_weapon_glow_boost(charge_t * 2.6)
			if not _windup_flared and pos_t >= d.slam_impact_time * 0.76:
				_windup_flared = true
				var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
				JarlSlashAftermath.spawn_anticipation_flare(host, _jarl.vfx.get_axe_head_world_pos(), 2.2, 0.24)
			if not _smear_spawned and pos_t >= maxf(d.slam_impact_time - 0.12, 0.05):
				_smear_spawned = true
				JarlSlamAftermath.spawn_vertical_slam_smear(_jarl, 0.24)
			if pos_t >= d.slam_impact_time:
				_begin_fissure()
		Phase.SLAM_HOLD:
			if pos_t >= d.slam_hold_pose_time:
				_anim.seek(d.slam_hold_pose_time, true)
				_anim.speed_scale = 0.0
			else:
				_anim.speed_scale = d.slam_strike_speed
			if not is_instance_valid(_fissure):
				_on_fissure_finished()
		Phase.RECOVER:
			_anim.speed_scale = maxf(d.slam_recover_speed, 0.4)
			if _anim.current_animation != CLIP or pos_t >= _clip_len - 0.04:
				_anim.speed_scale = 1.0
				_jarl.finish_phase1_move()


func _begin_fissure() -> void:
	_phase = Phase.SLAM_HOLD
	var d := _jarl.phase1_data
	_anim.speed_scale = d.slam_strike_speed
	_jarl.vfx.set_weapon_glow_boost(3.0)

	var dir := _jarl.get_facing_direction()
	var impact_pos := _resolve_axe_slam_pos(dir)
	_spawn_resonance_halo(impact_pos)

	_fissure = JarlHomingFissure.new()
	_fissure.name = "JarlHomingFissure"
	_jarl.ice_fx.mount_arena_hazard(_jarl, _fissure)
	_fissure.shatter_imminent.connect(_on_shatter_imminent, CONNECT_ONE_SHOT)
	_fissure.finished.connect(_on_fissure_finished, CONNECT_ONE_SHOT)
	_fissure.launch(_jarl, _jarl.ice_fx, d, impact_pos, dir, _jarl.global_position)


## Tính đúng vị trí đầu lưỡi rìu cắm sàn (chiếu y=0) và chặn raycast tường để không sinh băng xuyên ra ngoài tường arena.
func _resolve_axe_slam_pos(dir: Vector3) -> Vector3:
	var raw := _jarl.vfx.get_axe_head_world_pos()
	var target_flat := Vector3(raw.x, 0.0, raw.z)
	var boss_flat := Vector3(_jarl.global_position.x, 0.0, _jarl.global_position.z)
	# Dự phòng an toàn nếu đầu rìu nằm quá gần/lệch sau thân gấu.
	if (target_flat - boss_flat).dot(dir) < 1.8:
		target_flat = boss_flat + dir * 4.4

	var space := _jarl.get_world_3d().direct_space_state
	_ray.from = boss_flat + Vector3.UP * 1.15
	_ray.to = target_flat + Vector3.UP * 1.15
	var hit := space.intersect_ray(_ray)
	if not hit.is_empty():
		var wp: Vector3 = hit["position"]
		var wn := Vector3(hit["normal"].x, 0.0, hit["normal"].z).normalized()
		return Vector3(wp.x, 0.0, wp.z) + wn * 0.55
	return target_flat


func _on_shatter_imminent() -> void:
	if is_instance_valid(_jarl) and _jarl.vfx != null:
		_jarl.vfx.set_weapon_crack(0.85, 0.0)
		_jarl.vfx.set_weapon_glow_boost(4.2)


func _on_fissure_finished() -> void:
	if _jarl == null or _jarl.is_dead() or state_machine.current_state != self or _phase == Phase.RECOVER:
		return
	_clear_resonance_halo()
	var d := _jarl.phase1_data
	var head_pos := _jarl.vfx.get_axe_head_world_pos()
	_jarl.vfx.set_weapon_glow_boost(0.0)
	_jarl.vfx.set_weapon_crack(0.0, 0.0)
	_jarl.vfx.shatter_weapon(_jarl.ice_fx, d.shatter_shard_count, d.shatter_spread_speed)
	@warning_ignore("integer_division")
	_jarl.ice_fx.spawn_shatter_burst(head_pos, maxi(d.shatter_shard_count / 2, 8), d.shatter_spread_speed * 1.15, 1.15)
	# Chạy nốt đoạn đứng thẳng người (1.67s -> 2.83s) của Melee_2H_Slam để hông nâng mượt, không giựt bắn lên Idle/Run.
	_phase = Phase.RECOVER
	if _anim != null and _anim.has_animation(CLIP):
		if _anim.current_animation != CLIP:
			_anim.play(CLIP, 0.0)
		_anim.seek(minf(RECOVER_START_TIME, _clip_len), true)
		_anim.speed_scale = maxf(d.slam_recover_speed, 0.4)
	else:
		_jarl.finish_phase1_move()


func _spawn_resonance_halo(pos: Vector3) -> void:
	_clear_resonance_halo()
	var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
	_resonance_halo = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3.2, 3.2)
	_resonance_halo.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = JarlSlashAftermath.IMPACT_SHADER
	mat.set_shader_parameter(&"effect", 0)
	mat.set_shader_parameter(&"progress", 0.55)
	mat.set_shader_parameter(&"intensity", 2.2)
	_resonance_halo.material_override = mat
	_resonance_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(_resonance_halo)
	_resonance_halo.global_position = pos + Vector3.UP * 0.09


func _clear_resonance_halo() -> void:
	if is_instance_valid(_resonance_halo):
		_resonance_halo.queue_free()
	_resonance_halo = null
