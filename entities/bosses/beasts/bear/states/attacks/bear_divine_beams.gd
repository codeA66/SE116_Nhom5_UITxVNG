extends EnemyState
## Chiêu mới Pha 3 của Vân Hùng Linh Thủ: Tứ Luân Bát Quái Quang.
## Đợt 1: Lần lượt 4 vòng tròn bát quái trên lưng gấu tích tụ rồi bắn beam đơn gây sát thương vùng vòng tròn
##        xuống vị trí player (có track nhẹ nửa đầu rồi khóa hướng để dễ né công bằng).
## Đợt 2: Cả 4 vòng tích tụ năng lượng rồi chớp sáng cùng lúc -> bắn đồng loạt hội tụ vào 1 điểm duy nhất tại
##        vị trí player (gấu giựt lùi thể hiện uy lực) -> xoay người track mượt theo player trong 3.0 giây.
##        Hitbox CHỈ nằm ở vùng vòng tròn nhỏ dưới đất tại điểm hội tụ (không có hitbox trên 4 tia chéo phía trên).

enum Step { SINGLE_CHARGE, SINGLE_FIRE, CONVERGE_CHARGE, CONVERGE_SWEEP, RECOVER }

const SINGLE_CHARGE_TIME: float = 0.72
const SINGLE_TRACK_RATIO: float = 0.55
const SINGLE_FIRE_TIME: float = 0.26
const SINGLE_VISUAL_RADIUS: float = 2.6
const SINGLE_HIT_RATIO: float = 0.78

const CONVERGE_CHARGE_TIME: float = 1.05
const CONVERGE_FLASH_WINDOW: float = 0.18
const CONVERGE_TRACK_RATIO: float = 0.62
const CONVERGE_SWEEP_TIME: float = 3.0
const CONVERGE_VISUAL_RADIUS: float = 1.65
const CONVERGE_HIT_RADIUS: float = 1.32
const CONVERGE_SWEEP_SPEED: float = 4.6
const CONVERGE_TURN_RATE: float = 1.6
const CONVERGE_RECOIL_SPEED: float = 7.8

const DRUM_COUNT: int = 4

var _bear: WindBear
var _skill: WindBeastSkill
var _step: Step = Step.SINGLE_CHARGE
var _timer: float = 0.0
var _drum_index: int = 0
var _target_ground: Vector3 = Vector3.ZERO
var _converge_pos: Vector3 = Vector3.ZERO
var _ray_query := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	super()
	_ray_query.collision_mask = WindBeastFx.LAYER_WORLD
	_ray_query.collide_with_areas = false
	_ray_query.collide_with_bodies = true


func enter(_previous: StringName) -> void:
	_bear = enemy as WindBear
	_skill = _bear.pending_skill as WindBeastSkill
	if _skill == null:
		state_machine.transition_to(&"Idle")
		return
	_drum_index = 0
	_bear.velocity.x = 0.0
	_bear.velocity.z = 0.0
	_bear.fx.hide_telegraph()
	_bear.vfx.set_fujin_charge(0.95)
	_begin_single_charge()


func exit() -> void:
	if _bear == null:
		return
	_bear.stop_sfx(&"beam_charge")
	_bear.stop_sfx(&"divine_converge_charge")
	_bear.stop_sfx(&"divine_converge_loop")
	if _bear.beam_fx != null:
		_bear.beam_fx.hide_all()
	_bear.vfx.set_fujin_charge(_bear.get_phase_idle_glow())


func is_actively_attacking() -> bool:
	return _step != Step.RECOVER


func get_step_name() -> StringName:
	match _step:
		Step.SINGLE_CHARGE: return &"single_charge"
		Step.SINGLE_FIRE: return &"single_fire"
		Step.CONVERGE_CHARGE: return &"converge_charge"
		Step.CONVERGE_SWEEP: return &"converge_sweep"
		_: return &"recover"


func get_converge_pos() -> Vector3:
	return _converge_pos


func get_converge_hit_radius() -> float:
	return CONVERGE_HIT_RADIUS


func physics_update(delta: float) -> void:
	_bear.apply_gravity(delta)
	_bear.velocity.x = move_toward(_bear.velocity.x, 0.0, 22.0 * delta)
	_bear.velocity.z = move_toward(_bear.velocity.z, 0.0, 22.0 * delta)
	_bear.move_and_slide()
	_timer += delta

	match _step:
		Step.SINGLE_CHARGE:
			_step_single_charge(delta)
		Step.SINGLE_FIRE:
			_step_single_fire()
		Step.CONVERGE_CHARGE:
			_step_converge_charge(delta)
		Step.CONVERGE_SWEEP:
			_step_converge_sweep(delta)
		Step.RECOVER:
			_step_recover()


func _begin_single_charge() -> void:
	_step = Step.SINGLE_CHARGE
	_timer = 0.0
	_target_ground = _pick_player_ground()
	_face_point(_target_ground, 1.0, true)
	_bear.play_action(&"Bear_IdleCombat", 1.15, 0.12)
	_bear.play_sfx(&"beam_charge", 0.0, float(_drum_index) * 0.05)
	_bear.vfx.set_fujin_charge(1.1)
	if _bear.beam_fx != null:
		_bear.beam_fx.hide_all()
		_bear.beam_fx.show_charge_orb(_drum_index, 0.1)


func _step_single_charge(delta: float) -> void:
	var u := clampf(_timer / SINGLE_CHARGE_TIME, 0.0, 1.0)
	if u <= SINGLE_TRACK_RATIO and _bear.has_target():
		var want := _pick_player_ground()
		_target_ground = _target_ground.lerp(want, clampf(delta * 4.2, 0.0, 1.0))
		_target_ground = _clamp_to_arena(_target_ground)
		_face_point(_target_ground, delta, false, 4.5)
	var flash := clampf((u - 0.80) / 0.20, 0.0, 1.0)
	if _bear.beam_fx != null:
		_bear.beam_fx.show_charge_orb(_drum_index, u, flash)
		_bear.beam_fx.show_guide(_drum_index, _target_ground, lerpf(0.28, 0.82, u), Color(1.0, 0.88, 0.42))
		_bear.beam_fx.show_telegraph_circle(
			_target_ground, SINGLE_VISUAL_RADIUS, u,
			Color(0.18, 0.96, 0.86, 1.0), Color(1.0, 0.90, 0.46, 1.0)
		)
	if _timer >= SINGLE_CHARGE_TIME:
		_begin_single_fire()


func _begin_single_fire() -> void:
	_step = Step.SINGLE_FIRE
	_timer = 0.0
	_bear.stop_sfx(&"beam_charge")
	_bear.play_sfx_at(&"beam_fire", _target_ground, 0.0, float(_drum_index) * 0.04)
	ScreenShake.add_trauma(0.24)
	if _bear.beam_fx != null:
		_bear.beam_fx.hide_guide(_drum_index)
		_bear.beam_fx.hide_telegraph()
		_bear.beam_fx.show_charge_orb(_drum_index, 1.0, 0.8)
		_bear.beam_fx.show_beam(_drum_index, _target_ground, 0.62, false)
	# Hitbox vòng tròn forgiving (78% bán kính visual).
	var dmg := _skill.damage if _skill != null else 100
	var kb := _skill.knockback if _skill != null else 8.0
	_bear.fx.deal_radial_damage(_target_ground, SINGLE_VISUAL_RADIUS * SINGLE_HIT_RATIO, 1.6, dmg, kb)
	_bear.fx.spawn_shockwave_ring(
		_target_ground, 0.45, SINGLE_VISUAL_RADIUS * 1.15, 11.5,
		0.55, 0.65, 0, 0.0, Color(0.18, 0.96, 0.86), Color(1.0, 0.92, 0.48)
	)
	_bear.fx.spawn_wind_shard_burst(_target_ground + Vector3.UP * 0.3, Vector3.UP, 8, 7.5, 0.34, Color(1.0, 0.92, 0.56), 0.9, 1.7)


func _step_single_fire() -> void:
	if _bear.beam_fx != null:
		var t := clampf(_timer / SINGLE_FIRE_TIME, 0.0, 1.0)
		_bear.beam_fx.show_beam(_drum_index, _target_ground, lerpf(0.68, 0.16, t), false)
		_bear.beam_fx.show_charge_orb(_drum_index, 1.0 - t, (1.0 - t) * 0.5)
	if _timer >= SINGLE_FIRE_TIME:
		if _bear.beam_fx != null:
			_bear.beam_fx.hide_beam(_drum_index)
			_bear.beam_fx.hide_charge_orb(_drum_index)
		_drum_index += 1
		if _drum_index < DRUM_COUNT:
			_begin_single_charge()
		else:
			_begin_converge_charge()


func _begin_converge_charge() -> void:
	_step = Step.CONVERGE_CHARGE
	_timer = 0.0
	_converge_pos = _clamp_to_arena(_pick_player_ground())
	_face_point(_converge_pos, 1.0, true)
	_bear.play_action(&"Bear_Buff", 0.95, 0.14)
	_bear.play_sfx(&"divine_converge_charge")
	_bear.vfx.set_fujin_charge(1.35)


func _step_converge_charge(delta: float) -> void:
	var u := clampf(_timer / CONVERGE_CHARGE_TIME, 0.0, 1.0)
	if u <= CONVERGE_TRACK_RATIO and _bear.has_target():
		var want := _pick_player_ground()
		_converge_pos = _converge_pos.lerp(want, clampf(delta * 4.5, 0.0, 1.0))
		_converge_pos = _clamp_to_arena(_converge_pos)
		_face_point(_converge_pos, delta, false, 4.2)
	var flash := clampf((u - (1.0 - CONVERGE_FLASH_WINDOW / CONVERGE_CHARGE_TIME)) / (CONVERGE_FLASH_WINDOW / CONVERGE_CHARGE_TIME), 0.0, 1.0)
	_bear.vfx.set_fujin_charge(lerpf(1.0, 1.5, u))
	if _bear.beam_fx != null:
		for i: int in DRUM_COUNT:
			_bear.beam_fx.show_charge_orb(i, u, flash)
			_bear.beam_fx.show_guide(i, _converge_pos, lerpf(0.25, 0.92, u), Color(1.0, 0.88, 0.36).lerp(Color.WHITE, flash))
		_bear.beam_fx.show_telegraph_circle(
			_converge_pos, CONVERGE_VISUAL_RADIUS, u,
			Color(1.0, 0.84, 0.28, 1.0), Color(1.0, 0.98, 0.86, 1.0)
		)
	if _timer >= CONVERGE_CHARGE_TIME:
		_begin_converge_sweep()


func _begin_converge_sweep() -> void:
	_step = Step.CONVERGE_SWEEP
	_timer = 0.0
	_bear.stop_sfx(&"divine_converge_charge")
	_bear.play_sfx_at(&"divine_converge_fire", _converge_pos, 0.8)
	_bear.play_sfx(&"divine_converge_loop")
	ScreenShake.add_trauma(0.45)

	# Giựt người lùi lại thể hiện uy lực khi cả 4 vòng đồng loạt khai hỏa.
	var back_dir := -_bear.forward_flat()
	_bear.velocity.x = back_dir.x * CONVERGE_RECOIL_SPEED
	_bear.velocity.z = back_dir.z * CONVERGE_RECOIL_SPEED
	_bear.play_action(&"Bear_Buff", 0.35, 0.08)

	if _bear.beam_fx != null:
		_bear.beam_fx.hide_telegraph()
		for i: int in DRUM_COUNT:
			_bear.beam_fx.hide_guide(i)
			_bear.beam_fx.show_charge_orb(i, 1.0, 0.9)
			_bear.beam_fx.show_beam(i, _converge_pos, 0.56, true)
		_bear.beam_fx.show_converge_ground_fx(_converge_pos, CONVERGE_VISUAL_RADIUS)


func _step_converge_sweep(delta: float) -> void:
	# Xoay người và quét mượt điểm hội tụ theo vị trí player trong đúng 3.0 giây.
	if _bear.has_target():
		var want := _pick_player_ground()
		_converge_pos = _converge_pos.move_toward(want, CONVERGE_SWEEP_SPEED * delta)
		_converge_pos = _clamp_to_arena(_converge_pos)
		_face_point(_converge_pos, delta, false, CONVERGE_TURN_RATE)

	var pulse := 0.92 + 0.14 * sin(_timer * 28.0)
	if _bear.beam_fx != null:
		for i: int in DRUM_COUNT:
			_bear.beam_fx.show_charge_orb(i, 1.0, 0.25 * pulse)
			_bear.beam_fx.show_beam(i, _converge_pos, 0.52 * pulse, true)
		_bear.beam_fx.show_converge_ground_fx(_converge_pos, CONVERGE_VISUAL_RADIUS)

	# Hitbox CHỈ ở vùng vòng tròn nhỏ dưới đất tại điểm hội tụ (không có hitbox trên 4 tia chéo phía trên).
	# Sát thương theo cơ chế i-frames mặc định của player (lựa chọn 4.A).
	var dmg := _skill.damage if _skill != null else 100
	var kb := _skill.knockback if _skill != null else 8.0
	_bear.fx.deal_radial_damage(_converge_pos, CONVERGE_HIT_RADIUS, 1.1, dmg, kb * 0.6)

	if _timer >= CONVERGE_SWEEP_TIME:
		_begin_recover()


func _begin_recover() -> void:
	_step = Step.RECOVER
	_timer = 0.0
	_bear.stop_sfx(&"divine_converge_loop")
	if _bear.beam_fx != null:
		_bear.beam_fx.hide_all()
	_bear.play_anim(&"Idle")


func _step_recover() -> void:
	var rec_dur := maxf(_skill.recover_time if _skill != null else 0.65, 0.25)
	_bear.vfx.set_fujin_charge(lerpf(1.2, _bear.get_phase_idle_glow(), clampf(_timer / rec_dur, 0.0, 1.0)))
	if _timer >= rec_dur:
		_bear.complete_skill(_skill, true)
		if not _bear.is_previewing_move():
			if _bear.consume_pending_phase_transition():
				return
			state_machine.transition_to(_bear.chase_state if _bear.has_target() else &"Idle")


func _pick_player_ground() -> Vector3:
	if _bear.has_target():
		var p := _bear.target.global_position
		return Vector3(p.x, _bear.global_position.y, p.z)
	return _bear.global_position + _bear.forward_flat() * 7.0


func _clamp_to_arena(target_pos: Vector3) -> Vector3:
	if not _bear.is_inside_tree():
		return target_pos
	var origin := Vector3(_bear.global_position.x, _bear.global_position.y + 1.0, _bear.global_position.z)
	var dest := Vector3(target_pos.x, _bear.global_position.y + 1.0, target_pos.z)
	if origin.distance_squared_to(dest) < 0.01:
		return target_pos
	_ray_query.from = origin
	_ray_query.to = dest
	var hit := _bear.get_world_3d().direct_space_state.intersect_ray(_ray_query)
	if hit.is_empty():
		return Vector3(target_pos.x, _bear.global_position.y, target_pos.z)
	var hit_p: Vector3 = hit["position"]
	var back := (origin - dest).slide(Vector3.UP).normalized()
	return Vector3(hit_p.x, _bear.global_position.y, hit_p.z) + back * 1.1


func _face_point(p: Vector3, delta: float, instant: bool, turn_rate: float = 4.0) -> void:
	var d := (p - _bear.global_position).slide(Vector3.UP)
	if d.length_squared() < 0.001:
		return
	var dir := d.normalized()
	if instant:
		_bear.face_instantly(dir)
	else:
		var target_yaw := atan2(dir.x, dir.z)
		_bear.model.rotation.y = lerp_angle(_bear.model.rotation.y, target_yaw, 1.0 - exp(-turn_rate * delta))
		_bear._sync_collider_yaw()
