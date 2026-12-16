class_name JarlP2GlacialSeal
extends EnemyState
## Đòn Phase 2 #5 — Phong Ấn Băng Khóa Cứng & Đại Kiếm Trời Giáng:
## 1) Gấu tan băng ẩn thân hoàn toàn (không hiện thân ngay) rồi gọi 8 khối Cube băng trong suốt lấp lánh chia 3 tầng độ cao
##    xoay bám quanh Player (2.0s) -> dừng lóe sáng & nảy nhẹ (0.5s) -> lùi lấy đà & MỞ KHÓA bám vị trí (0.22s, cửa sổ Dash né!)
##    -> lao vào tâm hợp nhất;
## 2) Nếu Player Dash né kịp (phương án 2.A): 8 khối cube va chạm chỗ trống vỡ tan ngay, KHÔNG gọi Đại Kiếm, Gấu tái kết tinh ngay;
## 3) Nếu trúng phong ấn: đóng băng đúng frame animation hiện tại trong Khối Cube Pha Lê trong suốt + icon chuột trái nhấp nháy
##    (thoát bằng 10 click chuột trái, hoặc khắc hệ Lửa bí mật: Kiếm Lửa 1 click / FlameBreath bấm phím Lửa / FireRain thả trúng Player)
##    đồng thời mở Pháp Trận Bắc Âu 3 tầng trên đỉnh đầu -> Đại Kiếm Băng khổng lồ trồi mũi xuống rồi cắm phập 1 điểm duy nhất
##    -> tan biến -> Gấu tái kết tinh xuất hiện lại trên vòng tròn quanh Player.

const CLIP_IDLE := &"General/Idle_A"
const PRISON_FX_SCRIPT := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/glacial_seal/jarl_p2_seal_prison_fx.gd")
const SKY_SWORD_FX_SCRIPT := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/glacial_seal/jarl_p2_sky_greatsword_fx.gd")

enum Phase { IDLE, PRISON_ACTIVE, MISS_SETTLE, SEALED_SWORD, REFORM_TELEGRAPH, REFORM_CRYSTALLIZE }

var _jarl: FrostguardJarl
var _data: FrostguardJarlPhase2Data
var _anim: AnimationPlayer
var _blink_fx: JarlPhase2BlinkFx
var _prison_fx: PRISON_FX_SCRIPT
var _sky_sword_fx: SKY_SWORD_FX_SCRIPT

var _phase: Phase = Phase.IDLE
var _phase_elapsed: float = 0.0
var _did_seal_player: bool = false
var _did_spawn_sky_sword: bool = false
var _did_sky_sword_impact: bool = false
var _did_sky_sword_hit_player: bool = false
var _reform_pos: Vector3 = Vector3.ZERO

var _saved_invulnerable: bool = false
var _saved_monitorable: bool = true
var _saved_collision_layer: int = 0
var _saved_collision_mask: int = 0
var _hidden_active: bool = false


func enter(previous: StringName) -> void:
	_jarl = enemy as FrostguardJarl
	if _jarl == null:
		return
	_data = _jarl.phase2_data if _jarl.phase2_data != null else FrostguardJarlPhase2Data.new()
	_anim = _jarl.animation_player()
	_blink_fx = _jarl.vfx.get_phase2_blink_fx() if _jarl.vfx != null else null

	# Nếu vào thẳng từ pha nghỉ Phase 2 (chưa tan băng ẩn thân): cho gấu tan băng sạch sẽ qua JarlPhase2Blink trước!
	if previous != &"JarlPhase2Blink":
		var blink_state := _jarl.get_phase2_blink_state()
		if blink_state != null:
			blink_state.configure_blink(
				JarlPhase2Blink.DodgeKind.BACKWARD,
				&"JarlP2GlacialSeal",
				&"",
				true,
				_data.seal_reform_radius_min,
				_data.seal_reform_radius_max
			)
			state_machine.transition_to(&"JarlPhase2Blink")
			return

	_phase = Phase.PRISON_ACTIVE
	_phase_elapsed = 0.0
	_did_seal_player = false
	_did_spawn_sky_sword = false
	_did_sky_sword_impact = false
	_did_sky_sword_hit_player = false
	_prison_fx = null
	_sky_sword_fx = null

	# Kế thừa nguyên trạng thái ẩn thân/vật lý từ JarlPhase2Blink để khôi phục chính xác 100% lúc tái kết tinh hoặc hủy.
	var blink_st := _jarl.get_phase2_blink_state()
	if blink_st != null and blink_st.has_method(&"get_saved_physics_state"):
		var saved: Dictionary = blink_st.call(&"get_saved_physics_state")
		_saved_invulnerable = bool(saved.get("invulnerable", false))
		_saved_monitorable = bool(saved.get("monitorable", true))
		_saved_collision_layer = int(saved.get("collision_layer", _jarl.collision_layer))
		_saved_collision_mask = int(saved.get("collision_mask", _jarl.collision_mask))
	else:
		_saved_invulnerable = _jarl.hurtbox.invulnerable if _jarl.hurtbox != null else false
		_saved_monitorable = _jarl.hurtbox.monitorable if _jarl.hurtbox != null else true
		_saved_collision_layer = _jarl.collision_layer
		_saved_collision_mask = _jarl.collision_mask

	_apply_hidden_state()
	_spawn_orbiting_seal_prison()


func exit() -> void:
	_phase = Phase.IDLE
	if is_instance_valid(_prison_fx):
		_prison_fx.force_cancel()
		_prison_fx = null
	if is_instance_valid(_sky_sword_fx):
		_sky_sword_fx.force_cancel()
		_sky_sword_fx = null
	if is_instance_valid(_jarl):
		_restore_visible_and_physics()
		if _jarl.vfx != null:
			_jarl.vfx.clear_body_dissolve()
			_jarl.vfx.set_phase2_ambient_fx_visible(true)


func get_phase_name() -> StringName:
	match _phase:
		Phase.PRISON_ACTIVE:
			return _prison_fx.get_stage_name() if is_instance_valid(_prison_fx) else &"ORBIT"
		Phase.MISS_SETTLE:
			return &"MISS_SHATTER"
		Phase.SEALED_SWORD:
			return &"SEALED_SWORD"
		Phase.REFORM_TELEGRAPH, Phase.REFORM_CRYSTALLIZE:
			return &"REFORMING"
		_:
			return &"IDLE"


func get_prison_fx() -> PRISON_FX_SCRIPT:
	return _prison_fx if is_instance_valid(_prison_fx) else null


func get_sky_sword_fx() -> SKY_SWORD_FX_SCRIPT:
	return _sky_sword_fx if is_instance_valid(_sky_sword_fx) else null


func did_seal_player() -> bool:
	return _did_seal_player


func did_spawn_sky_sword() -> bool:
	return _did_spawn_sky_sword


func did_sky_sword_impact() -> bool:
	return _did_sky_sword_impact


func did_sky_sword_hit_player() -> bool:
	return _did_sky_sword_hit_player


func physics_update(delta: float) -> void:
	if _jarl == null or _jarl.is_dead():
		return
	_phase_elapsed += delta

	match _phase:
		Phase.PRISON_ACTIVE:
			_jarl.velocity = Vector3.ZERO
			if not is_instance_valid(_prison_fx):
				_begin_hidden_reform()
		Phase.MISS_SETTLE:
			_jarl.velocity = Vector3.ZERO
			if _phase_elapsed >= 0.26:
				_begin_hidden_reform()
		Phase.SEALED_SWORD:
			_jarl.velocity = Vector3.ZERO
			if not is_instance_valid(_sky_sword_fx):
				_begin_hidden_reform()
		Phase.REFORM_TELEGRAPH:
			_jarl.velocity = Vector3.ZERO
			if _phase_elapsed >= maxf(_data.seal_telegraph_duration, 0.05):
				_enter_reform_crystallize()
		Phase.REFORM_CRYSTALLIZE:
			_tick_reform_crystallize(delta)


func _spawn_orbiting_seal_prison() -> void:
	_prison_fx = PRISON_FX_SCRIPT.new()
	_prison_fx.name = &"JarlP2SealPrisonFx"
	if _jarl.ice_fx != null:
		_jarl.ice_fx.mount_arena_hazard(_jarl, _prison_fx)
	else:
		_jarl.get_parent().add_child(_prison_fx)
	_prison_fx.snap_resolved.connect(_on_prison_snap_resolved, CONNECT_ONE_SHOT)
	_prison_fx.launch(_jarl.ice_fx, _data, _jarl.target, _jarl.global_position.y)


func _on_prison_snap_resolved(caught_player: bool, locked_pos: Vector3) -> void:
	if _phase != Phase.PRISON_ACTIVE:
		return
	if not caught_player:
		# Phương án 2.A: Player né thoát trong cửa sổ PULLBACK -> không gọi Đại Kiếm, gấu tái kết tinh ngay!
		_did_seal_player = false
		_did_spawn_sky_sword = false
		_phase = Phase.MISS_SETTLE
		_phase_elapsed = 0.0
		return

	_did_seal_player = true
	_did_spawn_sky_sword = true
	_phase = Phase.SEALED_SWORD
	_phase_elapsed = 0.0

	_sky_sword_fx = SKY_SWORD_FX_SCRIPT.new()
	_sky_sword_fx.name = &"JarlP2SkyGreatswordFx"
	if _jarl.ice_fx != null:
		_jarl.ice_fx.mount_arena_hazard(_jarl, _sky_sword_fx)
	else:
		_jarl.get_parent().add_child(_sky_sword_fx)
	_sky_sword_fx.impacted.connect(_on_sky_sword_impacted, CONNECT_ONE_SHOT)
	_sky_sword_fx.finished.connect(_on_sky_sword_finished, CONNECT_ONE_SHOT)
	_sky_sword_fx.launch(_jarl, _jarl.ice_fx, _data, locked_pos, _prison_fx)


func _on_sky_sword_impacted(hit_player: bool) -> void:
	_did_sky_sword_impact = true
	_did_sky_sword_hit_player = hit_player


func _on_sky_sword_finished() -> void:
	if is_instance_valid(_prison_fx):
		_prison_fx.force_cancel()
		_prison_fx = null
	_sky_sword_fx = null
	if _phase == Phase.SEALED_SWORD:
		_begin_hidden_reform()


func _begin_hidden_reform() -> void:
	if is_instance_valid(_prison_fx):
		_prison_fx.force_cancel()
		_prison_fx = null

	var blink_st := _jarl.get_phase2_blink_state()
	if blink_st != null and blink_st.has_method(&"pick_safe_circle_position"):
		_reform_pos = blink_st.call(&"pick_safe_circle_position", _data.seal_reform_radius_min, _data.seal_reform_radius_max) as Vector3
	else:
		_reform_pos = _jarl.global_position

	_jarl.global_position = _reform_pos
	_jarl.velocity = Vector3.ZERO
	_jarl.face_target_instantly()
	_jarl.reset_physics_interpolation()

	if is_instance_valid(_blink_fx):
		_blink_fx.begin_reform_telegraph(
			_reform_pos,
			_data.blink_seal_radius,
			_data.seal_telegraph_duration,
			_data.reform_duration
		)
	_phase = Phase.REFORM_TELEGRAPH
	_phase_elapsed = 0.0


func _enter_reform_crystallize() -> void:
	_phase = Phase.REFORM_CRYSTALLIZE
	_phase_elapsed = 0.0
	_jarl.face_target_instantly()
	_jarl.play_sfx_at(&"p2_blink_reform", _reform_pos, 0.0, 0.0, 0.0, true)
	if _jarl.vfx != null:
		_jarl.vfx.set_lock_hips_xz(false)
		_jarl.vfx.set_body_dissolve(1.0, _jarl.global_position.y)
	if _anim != null and _anim.has_animation(CLIP_IDLE):
		_anim.play(CLIP_IDLE, 0.0)
		_anim.advance(0.0)
	_jarl.model.visible = true
	if is_instance_valid(_blink_fx):
		_blink_fx.begin_reform_crystallize(_reform_pos, _data.reform_duration, _data.reform_shard_count)


func _tick_reform_crystallize(delta: float) -> void:
	_jarl.apply_gravity(delta)
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0
	_jarl.move_and_slide()
	if _jarl.has_target():
		_jarl.turn_toward_target(delta, 7.5)

	var dur := maxf(_data.reform_duration, 0.12)
	var u := clampf(_phase_elapsed / dur, 0.0, 1.0)
	if _jarl.vfx != null:
		_jarl.vfx.set_body_dissolve(1.0 - pow(u, 0.88), _jarl.global_position.y)

	if u >= 1.0:
		_restore_visible_and_physics()
		if _jarl.vfx != null:
			_jarl.vfx.clear_body_dissolve()
			_jarl.vfx.set_phase2_ambient_fx_visible(true)
			_jarl.vfx.pulse_phase2_halo_attack()
		if is_instance_valid(_blink_fx):
			_blink_fx.play_reform_complete_fx(_jarl.global_position, _data.blink_seal_radius, _data.reform_screen_shake)
		_phase = Phase.IDLE
		_jarl.finish_phase1_move()


func _apply_hidden_state() -> void:
	_hidden_active = true
	_jarl.model.visible = false
	_jarl.velocity = Vector3.ZERO
	if _jarl.vfx != null:
		_jarl.vfx.set_phase2_ambient_fx_visible(false)
		_jarl.vfx.set_weapon_mode(FrostguardJarlVfx.WeaponMode.NONE, false)
	if _jarl.hurtbox != null:
		_jarl.hurtbox.invulnerable = true
		_jarl.hurtbox.set_deferred(&"monitorable", false)
		_jarl.hurtbox.monitorable = false
	_jarl.set_collision_layer_value(3, false)
	_jarl.set_collision_mask_value(2, false)


func _restore_visible_and_physics() -> void:
	if not _hidden_active:
		return
	_hidden_active = false
	_jarl.model.visible = true
	_jarl.collision_layer = _saved_collision_layer
	_jarl.collision_mask = _saved_collision_mask
	if _jarl.hurtbox != null:
		_jarl.hurtbox.invulnerable = _saved_invulnerable
		_jarl.hurtbox.set_deferred(&"monitorable", _saved_monitorable)
		_jarl.hurtbox.monitorable = _saved_monitorable
