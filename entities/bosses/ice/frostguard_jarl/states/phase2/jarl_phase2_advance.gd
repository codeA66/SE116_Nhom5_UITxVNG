class_name JarlPhase2Advance
extends EnemyState
## Pha nghỉ 3 giây di chuyển giữa các đòn tấn công ở Phase 2 của Frostguard Jarl:
## 1) Trong lúc áp sát Player, theo dõi các mũi tên đang bay tới (qua ArrowProjectile.active_arrows, không quét group mỗi frame):
##    có tỉ lệ arrow_dodge_chance (mặc định 40%, 100% khi test Menu O) né trái/phải TRƯỚC KHI tên chạm người -> tan băng -> tái kết tinh;
## 2) Cộng dồn sát thương đánh thường / chiêu thức (không tính tên đã trượt roll né):
##    vừa đủ damage_dodge_threshold (mặc định 3 máu) lập tức kích Dodge_Backwards -> tan băng -> tái kết tinh;
## 3) Hết 3 giây không kích hoạt né thì ra đòn Phase 2 tiếp theo (hoặc dừng về Idle nếu đang preview Menu O).

const LAYER_WORLD: int = 1

var _jarl: FrostguardJarl
var _data: FrostguardJarlPhase2Data
var _timer: float = 3.0
var _saved_max_speed: float = 0.0
var _damage_accumulated: int = 0
var _rolled_arrows: Dictionary[int, bool] = {}
var _rng := RandomNumberGenerator.new()
var _triggered_blink: bool = false
var _step_timer: float = 0.0


func _ready() -> void:
	super()
	_rng.randomize()


func enter(_previous: StringName) -> void:
	_jarl = enemy as FrostguardJarl
	_data = _jarl.phase2_data if (_jarl != null and _jarl.phase2_data != null) else FrostguardJarlPhase2Data.new()
	_timer = maxf(_data.rest_duration, 0.25)
	_damage_accumulated = 0
	_rolled_arrows.clear()
	_triggered_blink = false
	_step_timer = 0.14
	if _jarl != null and _jarl.movement != null:
		_saved_max_speed = _jarl.movement.max_speed
	if _jarl != null and _jarl.vfx != null:
		_jarl.vfx.clear_bone_pose_offsets()
		_jarl.vfx.clear_bone_pose_overrides()
		_jarl.vfx.set_lock_hips_xz(false)
		_jarl.vfx.clear_body_dissolve()
		if _jarl.vfx.get_weapon_mode() != FrostguardJarlVfx.WeaponMode.NONE:
			_jarl.vfx.set_weapon_mode(FrostguardJarlVfx.WeaponMode.NONE, false)


func exit() -> void:
	if is_instance_valid(_jarl) and _jarl.movement != null and _saved_max_speed > 0.0:
		_jarl.movement.max_speed = _saved_max_speed
	_rolled_arrows.clear()


func get_accumulated_damage() -> int:
	return _damage_accumulated


func get_time_left() -> float:
	return _timer


## FrostguardJarl._on_hurt gọi khi Jarl nhận sát thương thực trong pha nghỉ Phase 2.
func on_damage_received(info: DamageInfo, damage_taken: int) -> void:
	if _triggered_blink or _jarl == null or _jarl.is_dead() or damage_taken <= 0:
		return
	# Bỏ qua mũi tên đã lọt qua vòng quay tỉ lệ né (chỉ đánh thường & chiêu thức mới tính vào ngưỡng lùi né).
	if info != null and bool(info.get_meta(&"from_arrow", false)):
		return
	_damage_accumulated += damage_taken
	var threshold := maxi(_data.damage_dodge_threshold, 1) if _data != null else 3 * DamageInfo.BASE_HIT
	if _damage_accumulated >= threshold:
		_trigger_blink(JarlPhase2Blink.DodgeKind.BACKWARD)


## ArrowProjectile gọi ngay trước lúc tính trúng đòn (xử lý an toàn trường hợp bắn cực gần trong cùng 1 physics frame).
func try_proactive_arrow_dodge(arrow: ArrowProjectile, flight_dir: Vector3) -> bool:
	if _triggered_blink or _jarl == null or _jarl.is_dead() or not is_instance_valid(arrow):
		return false
	var aid := arrow.get_instance_id()
	if _rolled_arrows.has(aid):
		return false
	return _roll_and_trigger_arrow_dodge(arrow, flight_dir)


func physics_update(delta: float) -> void:
	if _jarl == null or _jarl.is_dead() or _triggered_blink:
		return

	# Trong Menu O preview chiêu khác thì đứng yên; riêng preview Phase 2 Né & Tan Băng thì chạy trọn 3s áp sát Player.
	if _jarl.is_previewing_move() and not _jarl.is_previewing_phase2_blink():
		_jarl.apply_gravity(delta)
		_jarl.velocity.x = 0.0
		_jarl.velocity.z = 0.0
		_jarl.move_and_slide()
		return

	if not _jarl.is_previewing_phase2_blink():
		_jarl.reacquire_target()
	if not _jarl.has_target():
		state_machine.transition_to(IDLE)
		return

	# Kiểm tra chủ động mũi tên đang lao tới trước khi di chuyển frame này.
	if _scan_incoming_arrows():
		return

	_jarl.apply_gravity(delta)
	if _jarl.movement != null and _data != null:
		_jarl.movement.max_speed = maxf(_data.rest_run_speed, 0.5)

	var offset := (_jarl.target.global_position - _jarl.global_position).slide(Vector3.UP)
	var dist := offset.length()
	var dir := offset / dist if dist > 0.05 else _jarl.get_facing_direction()
	_jarl.turn_toward_target(delta, _data.rest_turn_speed if _data != null else 5.6)

	var stop_dist := _data.rest_stop_distance if _data != null else 3.4
	if dist > stop_dist:
		_jarl.move_toward_direction(dir, delta)
		_jarl.play_anim(&"Run")
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.34
			_jarl.play_sfx(&"footstep_heavy", 0.0, 0.04, 0.22, true)
	else:
		_jarl.move_toward_direction(Vector3.ZERO, delta)
		_jarl.play_anim(&"Idle")
		_step_timer = 0.12

	_timer -= delta
	if _timer <= 0.0:
		if _jarl.is_previewing_phase2_blink():
			_jarl.finish_phase2_blink_preview()
			return
		var next_state := _jarl.choose_next_phase2_state()
		if not next_state.is_empty():
			state_machine.transition_to(next_state)


func _scan_incoming_arrows() -> bool:
	if ArrowProjectile.active_arrows.is_empty():
		return false
	var detect_r := maxf(_data.arrow_detect_radius, 1.5) if _data != null else 6.5
	var detect_r_sq := detect_r * detect_r
	var half_w := maxf(_data.arrow_threat_half_width, 0.6) if _data != null else 1.65
	var boss_pos := _jarl.global_position

	for arrow: ArrowProjectile in ArrowProjectile.active_arrows:
		if not is_instance_valid(arrow) or not arrow.is_in_flight():
			continue
		var aid := arrow.get_instance_id()
		if _rolled_arrows.has(aid):
			continue
		var to_boss := (boss_pos - arrow.global_position).slide(Vector3.UP)
		var dist_sq := to_boss.length_squared()
		if dist_sq > detect_r_sq or dist_sq < 0.0004:
			continue
		var flight_xz := arrow.get_flight_direction().slide(Vector3.UP)
		if flight_xz.length_squared() < 0.001:
			continue
		var flight_n := flight_xz.normalized()
		var dist := sqrt(dist_sq)
		var to_boss_n := to_boss / dist
		# Chỉ xét mũi tên đang lao trực diện về phía Jarl trong hành lang đe dọa.
		if flight_n.dot(to_boss_n) < 0.72:
			continue
		var lateral_err := absf(to_boss.cross(flight_n).y)
		if lateral_err > half_w:
			continue
		if _roll_and_trigger_arrow_dodge(arrow, flight_n):
			return true
	return false


func _roll_and_trigger_arrow_dodge(arrow: ArrowProjectile, flight_dir: Vector3) -> bool:
	_rolled_arrows[arrow.get_instance_id()] = true
	var chance := 1.0 if _jarl.is_previewing_phase2_blink() else clampf(_data.arrow_dodge_chance if _data != null else 0.40, 0.0, 1.0)
	if chance <= 0.0:
		return false
	if chance < 1.0 and _rng.randf() > chance:
		return false

	# Chọn Dodge_Left hay Dodge_Right tránh lệch xa đường bay tên và tránh đập tường.
	var dodge_kind := _choose_side_dodge_kind(arrow.global_position, flight_dir)
	_trigger_blink(dodge_kind)
	return true


func _choose_side_dodge_kind(arrow_pos: Vector3, flight_dir: Vector3) -> JarlPhase2Blink.DodgeKind:
	var forward := _jarl.model.global_basis.z.slide(Vector3.UP).normalized()
	if forward.is_zero_approx():
		forward = Vector3.BACK
	# Trong hệ trục model của Jarl (+Z là mặt trước): +X (UP x forward) là bên TRÁI, -X là bên PHẢI.
	var left_dir := Vector3.UP.cross(forward).normalized()
	var right_dir := -left_dir

	var check_dist := maxf((_data.dodge_side_distance if _data != null else 3.3) * 0.75, 1.8)
	var left_clear := _is_direction_clear(left_dir, check_dist)
	var right_clear := _is_direction_clear(right_dir, check_dist)
	if left_clear and not right_clear:
		return JarlPhase2Blink.DodgeKind.LEFT
	if right_clear and not left_clear:
		return JarlPhase2Blink.DodgeKind.RIGHT

	# Nếu cả hai bên đều thoáng: né sang phía lệch ngược với vị trí mũi tên; nếu tên lao chính giữa thì chọn ngẫu nhiên trái/phải.
	var from_arrow := (_jarl.global_position - arrow_pos).slide(Vector3.UP)
	var side_bias := from_arrow.dot(left_dir)
	if absf(side_bias) > 0.25:
		return JarlPhase2Blink.DodgeKind.LEFT if side_bias > 0.0 else JarlPhase2Blink.DodgeKind.RIGHT
	if not flight_dir.is_zero_approx() and absf(flight_dir.dot(left_dir)) > 0.35:
		return JarlPhase2Blink.DodgeKind.RIGHT if flight_dir.dot(left_dir) > 0.0 else JarlPhase2Blink.DodgeKind.LEFT
	return JarlPhase2Blink.DodgeKind.LEFT if _rng.randi_range(0, 1) == 0 else JarlPhase2Blink.DodgeKind.RIGHT


func _is_direction_clear(dir: Vector3, dist: float) -> bool:
	var world := _jarl.get_world_3d()
	if world == null:
		return true
	var from_pt := _jarl.global_position + Vector3.UP * 1.25
	var query := PhysicsRayQueryParameters3D.create(from_pt, from_pt + dir * dist, LAYER_WORLD)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	return world.direct_space_state.intersect_ray(query).is_empty()


func _trigger_blink(kind: JarlPhase2Blink.DodgeKind) -> void:
	_triggered_blink = true
	var blink_state := _jarl.get_phase2_blink_state()
	if blink_state == null:
		return
	var next_attack := &"" if _jarl.is_previewing_phase2_blink() else _jarl.choose_next_phase2_state()
	var rad_band := _jarl.get_phase2_blink_radius_for_state(next_attack)
	blink_state.configure_blink(kind, next_attack, &"", false, rad_band.x, rad_band.y)
	state_machine.transition_to(&"JarlPhase2Blink")
