class_name Jarl2HAttack
extends EnemyState
## Đòn 2H_attack: kết tinh rìu 2 tay -> vung rìu chém chéo xuống khớp ngay lúc hiện dải cảnh báo slash trời giáng
## (bám nhẹ Player rồi khóa) -> đầu rìu lóe sáng báo hiệu 0.3s -> lưỡi chém khổng lồ trên trời giáng xuống cày rãnh sàn
## -> vỡ rìu & chạy đoạn thu rìu mượt trước khi kết thúc state.

const CLIP := &"JarlCombat/Melee_2H_Attack"
const FALLBACK_CLIP := &"CombatMelee/Melee_2H_Attack"

enum Phase { WINDUP, SWING, HOLD_CLEAVE, RECOVER }

var _jarl: FrostguardJarl
var _anim: AnimationPlayer
var _phase: Phase = Phase.WINDUP
var _active_clip: StringName = CLIP
var _clip_len: float = 1.40
var _cleave: JarlGroundCleave
var _windup_flared: bool = false
var _resonance_halo: MeshInstance3D
var _resonance_mat: ShaderMaterial


func enter(_previous: StringName) -> void:
	_jarl = enemy as FrostguardJarl
	_anim = _jarl.animation_player()
	_phase = Phase.WINDUP
	_cleave = null
	_windup_flared = false
	_clear_resonance_halo()
	_jarl.velocity = Vector3.ZERO
	_jarl.face_target_instantly()

	var d := _jarl.phase1_data
	_active_clip = CLIP if _anim.has_animation(CLIP) else FALLBACK_CLIP
	_clip_len = _anim.get_animation(_active_clip).length if _anim.has_animation(_active_clip) else 1.40
	_jarl.play_action(_active_clip, 1.0, 0.08)
	_anim.speed_scale = d.axe_attack_windup_speed
	_jarl.vfx.begin_conjure(FrostguardJarlVfx.WeaponMode.ICE_AXE, d.conjure_duration, _jarl.ice_fx, d.shatter_shard_count)


func exit() -> void:
	if _anim != null:
		_anim.speed_scale = 1.0
	_clear_resonance_halo()
	if is_instance_valid(_jarl) and _jarl.vfx != null:
		_jarl.vfx.set_weapon_glow_boost(0.0)
		_jarl.vfx.set_weapon_crack(0.0, 0.0)


func physics_update(delta: float) -> void:
	if _jarl == null or _jarl.is_dead():
		return
	_jarl.apply_gravity(delta)
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0
	_jarl.move_and_slide()

	var d := _jarl.phase1_data
	var pos_t := _anim.current_animation_position if _anim.current_animation == _active_clip else _clip_len
	if is_instance_valid(_resonance_halo):
		_resonance_halo.global_position = _jarl.vfx.get_axe_head_world_pos()
		_resonance_halo.rotation.y += delta * 4.6

	match _phase:
		Phase.WINDUP:
			_jarl.turn_toward_target(delta, d.turn_speed * 0.8)
			_anim.speed_scale = d.axe_attack_windup_speed
			var charge_t := clampf((pos_t - d.axe_attack_release_time * 0.48) / maxf(d.axe_attack_release_time * 0.52, 0.05), 0.0, 1.0)
			_jarl.vfx.set_weapon_glow_boost(charge_t * 2.2)
			if not _windup_flared and pos_t >= d.axe_attack_release_time * 0.80:
				_windup_flared = true
				var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
				JarlSlashAftermath.spawn_anticipation_flare(host, _jarl.vfx.get_axe_head_world_pos(), 1.9, 0.22)
			if pos_t >= d.axe_attack_release_time:
				_swing_and_summon_warning()
		Phase.SWING:
			_anim.speed_scale = d.axe_attack_strike_speed
			if pos_t >= d.axe_attack_hold_pose_time:
				_phase = Phase.HOLD_CLEAVE
				_anim.seek(d.axe_attack_hold_pose_time, true)
				_anim.speed_scale = 0.0
		Phase.HOLD_CLEAVE:
			_anim.speed_scale = 0.0
			if not is_instance_valid(_cleave):
				_begin_recover()
		Phase.RECOVER:
			_anim.speed_scale = maxf(d.axe_attack_recover_speed, 0.4)
			if _anim.current_animation != _active_clip or pos_t >= _clip_len - 0.04:
				_anim.speed_scale = 1.0
				_jarl.finish_phase1_move()


## Vung rìu chém chéo xuống (không còn sóng slash bay ngang) và mở ngay dải cảnh báo slash trời giáng dưới chân Player.
func _swing_and_summon_warning() -> void:
	_phase = Phase.SWING
	var d := _jarl.phase1_data
	_anim.speed_scale = d.axe_attack_strike_speed
	_jarl.vfx.set_weapon_glow_boost(1.4)
	_jarl.play_sfx(&"slash_1h_wave", -2.0, -0.18, 0.0, true)
	JarlCleaveAftermath.spawn_2h_swing_smear(_jarl, 0.28)
	var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
	JarlSlashAftermath.spawn_flash_light(host, _jarl.vfx.get_axe_head_world_pos(), 4.2, 9.0, 0.22)
	var shake := get_node_or_null(^"/root/ScreenShake")
	if shake != null and shake.has_method(&"add_trauma"):
		shake.call(&"add_trauma", 0.14)

	var dir := _jarl.get_facing_direction()
	_cleave = JarlGroundCleave.new()
	_cleave.name = "JarlGroundCleave"
	_jarl.ice_fx.mount_arena_hazard(_jarl, _cleave)
	_cleave.warning_started.connect(_on_warning_started, CONNECT_ONE_SHOT)
	_cleave.warning_locked.connect(_on_warning_locked, CONNECT_ONE_SHOT)
	_cleave.cleave_started.connect(_on_cleave_started, CONNECT_ONE_SHOT)
	_cleave.finished.connect(_on_cleave_finished, CONNECT_ONE_SHOT)
	_cleave.launch(_jarl, _jarl.ice_fx, d, _jarl.global_position + dir * 1.8, dir)


func _on_warning_started() -> void:
	if not is_instance_valid(_jarl) or _jarl.vfx == null:
		return
	_jarl.vfx.set_weapon_glow_boost(2.2)


## Đúng lúc khóa dải cảnh báo: rìu lóe sáng rực rỡ kèm ấn tuyết xoay 0.3s báo hiệu slash trên trời sắp giáng xuống!
func _on_warning_locked() -> void:
	if not is_instance_valid(_jarl) or _jarl.vfx == null:
		return
	_jarl.vfx.set_weapon_glow_boost(5.0)
	var axe_pos := _jarl.vfx.get_axe_head_world_pos()
	_spawn_resonance_halo(axe_pos)
	var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
	JarlSlashAftermath.spawn_anticipation_flare(host, axe_pos, 2.6, 0.28)
	JarlSlashAftermath.spawn_flash_light(host, axe_pos, 6.5, 11.0, 0.28)


func _on_cleave_started() -> void:
	_clear_resonance_halo()
	if is_instance_valid(_jarl) and _jarl.vfx != null:
		_jarl.vfx.set_weapon_crack(0.65, 0.0)


func _on_cleave_finished() -> void:
	_begin_recover()


func _begin_recover() -> void:
	if _jarl == null or _jarl.is_dead() or state_machine.current_state != self or _phase == Phase.RECOVER:
		return
	_clear_resonance_halo()
	var d := _jarl.phase1_data
	var head_pos := _jarl.vfx.get_axe_head_world_pos()
	_jarl.vfx.set_weapon_glow_boost(0.0)
	_jarl.vfx.shatter_weapon(_jarl.ice_fx, d.shatter_shard_count, d.shatter_spread_speed)
	@warning_ignore("integer_division")
	_jarl.ice_fx.spawn_shatter_burst(head_pos, maxi(d.shatter_shard_count / 2, 8), d.shatter_spread_speed * 1.15, 1.15)
	_phase = Phase.RECOVER
	# Chạy tiếp đoạn thu tay đứng thẳng cuối clip Melee_2H_Attack thay vì nhảy đột ngột về Idle/Run.
	if _anim != null and _anim.has_animation(_active_clip):
		if _anim.current_animation != _active_clip:
			_anim.play(_active_clip, 0.0)
		_anim.seek(minf(d.axe_attack_hold_pose_time, _clip_len), true)
		_anim.speed_scale = maxf(d.axe_attack_recover_speed, 0.4)
	else:
		_jarl.finish_phase1_move()


func _spawn_resonance_halo(pos: Vector3) -> void:
	_clear_resonance_halo()
	var host: Node = _jarl.get_parent() if _jarl.get_parent() != null else _jarl
	_resonance_halo = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.6, 2.6)
	_resonance_halo.mesh = pm
	_resonance_mat = ShaderMaterial.new()
	_resonance_mat.shader = JarlSlashAftermath.IMPACT_SHADER
	_resonance_mat.set_shader_parameter(&"effect", 0)
	_resonance_mat.set_shader_parameter(&"progress", 0.56)
	_resonance_mat.set_shader_parameter(&"intensity", 2.8)
	_resonance_halo.material_override = _resonance_mat
	_resonance_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(_resonance_halo)
	_resonance_halo.global_position = pos


func _clear_resonance_halo() -> void:
	if is_instance_valid(_resonance_halo):
		_resonance_halo.queue_free()
	_resonance_halo = null
	_resonance_mat = null
