class_name JarlPhase2Blink
extends EnemyState
## Trạng thái Né -> Tan vỡ băng đầu-tới-chân -> Dịch chuyển vòng tròn an toàn -> Tái kết tinh Phase 2 của Frostguard Jarl.
## Thiết kế mở rộng sẵn hook `configure_blink(kind, next_attack_state, parallel_windup_clip)`:
## về sau mọi chiêu thức Phase 2 mới chỉ cần truyền clip windup vào là có thể gồng đòn song song ngay lúc tái kết tinh.

enum DodgeKind {
	LEFT,
	RIGHT,
	BACKWARD,
}

enum SubPhase {
	IDLE,
	DODGE_STEP,
	SHATTER_DISSOLVE,
	VANISHED_PAUSE,
	SEAL_TELEGRAPH,
	REFORM_CRYSTALLIZE,
	PREVIEW_SETTLE,
}

const CLIP_DODGE_LEFT := &"MovementAdvanced/Dodge_Left"
const CLIP_DODGE_RIGHT := &"MovementAdvanced/Dodge_Right"
const CLIP_DODGE_BACK := &"MovementAdvanced/Dodge_Backwards"
const CLIP_IDLE := &"General/Idle_A"
const DISSOLVE_BAND_THRESHOLDS: Array[float] = [0.06, 0.24, 0.44, 0.64, 0.84]
const LAYER_WORLD: int = 1

var _jarl: FrostguardJarl
var _data: FrostguardJarlPhase2Data
var _anim: AnimationPlayer
var _blink_fx: JarlPhase2BlinkFx

var _dodge_kind: DodgeKind = DodgeKind.BACKWARD
var _next_attack_state: StringName = &""
var _parallel_windup_clip: StringName = &""
var _skip_dodge_step: bool = false
var _custom_radius_min: float = -1.0
var _custom_radius_max: float = -1.0
var _handoff_parallel_reform: bool = false
var _handoff_hidden: bool = false
var _sub_phase: SubPhase = SubPhase.IDLE
var _phase_elapsed: float = 0.0
var _dodge_dir: Vector3 = Vector3.BACK
var _dodge_distance: float = 3.5
var _dodge_moved: float = 0.0
var _afterimage_start_spawned: bool = false
var _bands_emitted: int = 0
var _ambient_hidden_during_vanish: bool = false
var _blink_target_pos: Vector3 = Vector3.ZERO
var _vanish_origin_pos: Vector3 = Vector3.ZERO

var _saved_invulnerable: bool = false
var _saved_monitorable: bool = true
var _saved_collision_layer: int = 0
var _saved_collision_mask: int = 0
var _collision_ghosted: bool = false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	super()
	_rng.randomize()


## Cấu hình hướng né & state tấn công sau khi tái kết tinh (truyền rỗng nếu chỉ test Menu O).
## skip_dodge_step = true: bỏ bước nhảy né và vào thẳng hiệu ứng tan băng -> dịch chuyển -> tái kết tinh song song windup (dùng cho Menu O mọi chiêu Phase 2 trừ Phong Ấn Băng).
func configure_blink(
	kind: DodgeKind,
	next_attack_state: StringName = &"",
	parallel_windup_clip: StringName = &"",
	skip_dodge_step: bool = false,
	custom_radius_min: float = -1.0,
	custom_radius_max: float = -1.0
) -> void:
	_dodge_kind = kind
	_next_attack_state = next_attack_state
	_parallel_windup_clip = parallel_windup_clip
	_skip_dodge_step = skip_dodge_step
	_custom_radius_min = custom_radius_min
	_custom_radius_max = custom_radius_max


func get_sub_phase_name() -> StringName:
	match _sub_phase:
		SubPhase.DODGE_STEP:
			return &"DODGE_STEP"
		SubPhase.SHATTER_DISSOLVE:
			return &"SHATTER_DISSOLVE"
		SubPhase.VANISHED_PAUSE:
			return &"VANISHED_PAUSE"
		SubPhase.SEAL_TELEGRAPH:
			return &"SEAL_TELEGRAPH"
		SubPhase.REFORM_CRYSTALLIZE:
			return &"REFORM_CRYSTALLIZE"
		SubPhase.PREVIEW_SETTLE:
			return &"PREVIEW_SETTLE"
		_:
			return &"IDLE"


func get_dodge_kind() -> DodgeKind:
	return _dodge_kind


func get_blink_target_pos() -> Vector3:
	return _blink_target_pos


## Cho state ẩn thân (JarlP2GlacialSeal) kế thừa nguyên thông số vật lý/hurtbox gốc để khôi phục chuẩn 100%.
func get_saved_physics_state() -> Dictionary:
	return {
		"invulnerable": _saved_invulnerable,
		"monitorable": _saved_monitorable,
		"collision_layer": _saved_collision_layer,
		"collision_mask": _saved_collision_mask,
	}


## Cho phép chiêu ẩn thân tái sử dụng bộ chọn tọa độ an toàn trên đường tròn quanh Player.
func pick_safe_circle_position(r_min: float, r_max: float) -> Vector3:
	_custom_radius_min = r_min
	_custom_radius_max = r_max
	if is_instance_valid(_jarl):
		_vanish_origin_pos = _jarl.global_position
	return _pick_safe_circle_position()


func enter(_previous: StringName) -> void:
	_jarl = enemy as FrostguardJarl
	if _jarl == null:
		return
	_data = _jarl.phase2_data if _jarl.phase2_data != null else FrostguardJarlPhase2Data.new()
	_anim = _jarl.animation_player()
	_blink_fx = _jarl.vfx.get_phase2_blink_fx() if _jarl.vfx != null else null

	_sub_phase = SubPhase.DODGE_STEP
	_phase_elapsed = 0.0
	_dodge_moved = 0.0
	_afterimage_start_spawned = false
	_bands_emitted = 0
	_ambient_hidden_during_vanish = false
	_handoff_parallel_reform = false
	_handoff_hidden = false
	_vanish_origin_pos = _jarl.global_position
	_blink_target_pos = _jarl.global_position

	# Quay mặt về Player ngay khi bắt đầu né để hướng trái/phải/lùi khớp tư thế & tên bay tới.
	if _jarl.has_target():
		_jarl.face_target_instantly()

	var forward := _jarl.model.global_basis.z.slide(Vector3.UP).normalized()
	if forward.is_zero_approx():
		forward = Vector3.BACK
	var left_dir := Vector3.UP.cross(forward).normalized()

	var clip := CLIP_DODGE_BACK
	match _dodge_kind:
		DodgeKind.LEFT:
			clip = CLIP_DODGE_LEFT
			_dodge_dir = left_dir
			_dodge_distance = maxf(_data.dodge_side_distance, 0.5)
		DodgeKind.RIGHT:
			clip = CLIP_DODGE_RIGHT
			_dodge_dir = -left_dir
			_dodge_distance = maxf(_data.dodge_side_distance, 0.5)
		_:
			clip = CLIP_DODGE_BACK
			_dodge_dir = -forward
			_dodge_distance = maxf(_data.dodge_back_distance, 0.5)

	# Bất tử & tắt nhận va chạm hurtbox ngay lập tức để mũi tên vừa né bay vút qua sạch sẽ 0 sát thương.
	if _jarl.hurtbox != null:
		_saved_invulnerable = _jarl.hurtbox.invulnerable
		_saved_monitorable = _jarl.hurtbox.monitorable
		_jarl.hurtbox.invulnerable = true
		_jarl.hurtbox.set_deferred(&"monitorable", false)

	_saved_collision_layer = _jarl.collision_layer
	_saved_collision_mask = _jarl.collision_mask
	_collision_ghosted = false

	# Khóa dịch chuyển XZ của hips để điều khiển quãng trượt thật bằng move_and_slide(), tránh xuyên tường / lệch hitbox.
	if _jarl.vfx != null:
		_jarl.vfx.set_lock_hips_xz(true)
		_jarl.vfx.clear_body_dissolve()

	if _skip_dodge_step:
		# Vào thẳng pha tan vỡ băng đầu-tới-chân (dùng cho test Menu O các chiêu thức Phase 2).
		_enter_shatter_dissolve()
		return

	var step_dur := maxf(_data.dodge_step_duration, 0.16)
	if _anim != null and _anim.has_animation(clip):
		var clip_len := maxf(_anim.get_animation(clip).length, 0.1)
		_anim.play(clip, 0.04, clip_len / step_dur)
		_anim.advance(0.0)

	# Chụp dư ảnh pha lê băng ngay tại điểm xuất phát bước né & bung bụi tuyết đạp chân.
	if _jarl.vfx != null:
		_jarl.vfx.spawn_crystal_afterimage(_data.afterimage_fade_duration, 1.95)
		_afterimage_start_spawned = true
	if is_instance_valid(_blink_fx):
		_blink_fx.play_dodge_step_fx(_jarl.global_position, _dodge_dir, 12)


func exit() -> void:
	var keep_reform := _handoff_parallel_reform
	var keep_hidden := _handoff_hidden
	_handoff_parallel_reform = false
	_handoff_hidden = false
	_sub_phase = SubPhase.IDLE
	if not is_instance_valid(_jarl):
		return
	if keep_hidden:
		if _jarl.vfx != null:
			_jarl.vfx.set_lock_hips_xz(false)
		return
	_restore_visibility_and_physics()
	if _jarl.vfx != null:
		_jarl.vfx.set_lock_hips_xz(false)
		if not keep_reform:
			_jarl.vfx.clear_body_dissolve()
			_jarl.vfx.set_phase2_ambient_fx_visible(true)
	if _jarl.hurtbox != null:
		_jarl.hurtbox.invulnerable = _saved_invulnerable
		_jarl.hurtbox.set_deferred(&"monitorable", _saved_monitorable)
		_jarl.hurtbox.monitorable = _saved_monitorable
	if not keep_reform and _anim != null and not _anim.is_playing():
		_jarl.play_anim(&"Idle")


func physics_update(delta: float) -> void:
	if _jarl == null or _jarl.is_dead():
		return
	_phase_elapsed += delta

	match _sub_phase:
		SubPhase.DODGE_STEP:
			_tick_dodge_step(delta)
		SubPhase.SHATTER_DISSOLVE:
			_tick_shatter_dissolve(delta)
		SubPhase.VANISHED_PAUSE:
			_tick_vanished_pause()
		SubPhase.SEAL_TELEGRAPH:
			_tick_seal_telegraph()
		SubPhase.REFORM_CRYSTALLIZE:
			_tick_reform_crystallize(delta)
		SubPhase.PREVIEW_SETTLE:
			_tick_preview_settle(delta)


func _tick_dodge_step(delta: float) -> void:
	var dur := maxf(_data.dodge_step_duration, 0.16)
	var u := clampf(_phase_elapsed / dur, 0.0, 1.0)
	# Đường cong ease-out bật nhanh đầu nhịp rồi hãm gọn ở cuối tư thế né.
	var eased := 1.0 - pow(1.0 - u, 2.35)
	var want_dist := _dodge_distance * eased
	var step_dist := maxf(want_dist - _dodge_moved, 0.0)
	_dodge_moved = want_dist

	_jarl.apply_gravity(delta)
	var horiz_speed := step_dist / maxf(delta, 0.001)
	_jarl.velocity.x = _dodge_dir.x * horiz_speed
	_jarl.velocity.z = _dodge_dir.z * horiz_speed
	_jarl.move_and_slide()

	if u >= 1.0:
		_enter_shatter_dissolve()


func _enter_shatter_dissolve() -> void:
	_sub_phase = SubPhase.SHATTER_DISSOLVE
	_phase_elapsed = 0.0
	_bands_emitted = 0
	_vanish_origin_pos = _jarl.global_position
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0

	# Dừng giữ nguyên dáng né cuối cực đẹp trong suốt 0.34s tan vỡ băng từ đỉnh sừng xuống chân.
	if _anim != null:
		_anim.pause()
	# Gỡ hit-flash overlay nếu vừa dính nhát đánh thứ 3 để shader tan vỡ hiển thị sạch 100%, không chồng dư ảnh lên thân đang vỡ.
	_jarl.clear_hit_flash_overlay()
	_jarl.play_sfx_at(&"p2_blink_shatter", _vanish_origin_pos, 0.0, 0.0, 0.0, true)
	if _jarl.vfx != null:
		_jarl.vfx.set_body_dissolve(0.01, _jarl.global_position.y)


func _tick_shatter_dissolve(delta: float) -> void:
	_jarl.apply_gravity(delta)
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0
	_jarl.move_and_slide()

	var dur := maxf(_data.dissolve_duration, 0.12)
	var u := clampf(_phase_elapsed / dur, 0.0, 1.0)
	# Nhịp quét tăng tốc nhẹ ở giữa để đầu sừng vỡ rõ ràng rồi đổ thác xuống thân & chân.
	var progress := pow(u, 1.12)
	if _jarl.vfx != null:
		_jarl.vfx.set_body_dissolve(progress, _jarl.global_position.y)

	# Bung 5 tầng mảnh băng sapphire + dăm băng + sao kim cương khớp tuyệt đối với ranh giới cắt Voronoi.
	while _bands_emitted < DISSOLVE_BAND_THRESHOLDS.size() and progress >= DISSOLVE_BAND_THRESHOLDS[_bands_emitted]:
		if is_instance_valid(_blink_fx):
			_blink_fx.emit_dissolve_band(_jarl.global_position, _bands_emitted, _data.dissolve_shard_count, 1.0)
		_bands_emitted += 1

	if not _ambient_hidden_during_vanish and progress >= 0.78:
		_ambient_hidden_during_vanish = true
		if _jarl.vfx != null:
			_jarl.vfx.set_phase2_ambient_fx_visible(false)

	if u >= 1.0:
		_enter_vanished_pause()


func _enter_vanished_pause() -> void:
	_sub_phase = SubPhase.VANISHED_PAUSE
	_phase_elapsed = 0.0

	_jarl.model.visible = false
	if _jarl.vfx != null:
		_jarl.vfx.set_phase2_ambient_fx_visible(false)

	# Tắt tạm va chạm với Player khi gấu đang tàng hình để không có "bức tường vô hình" chặn đường chạy.
	_jarl.set_collision_layer_value(3, false)
	_jarl.set_collision_mask_value(2, false)
	_collision_ghosted = true

	# Chọn sẵn tọa độ xuất hiện hợp lệ trên đường tròn quanh Player & dịch chuyển im lặng trong lúc tàng hình.
	_blink_target_pos = _pick_safe_circle_position()
	_jarl.global_position = _blink_target_pos
	_jarl.velocity = Vector3.ZERO
	_jarl.face_target_instantly()
	_jarl.reset_physics_interpolation()


func _tick_vanished_pause() -> void:
	var pause_dur := maxf(_data.vanish_pause_duration, 0.04)
	if _phase_elapsed >= pause_dur:
		var next_st := _next_attack_state
		if next_st.is_empty() and not _jarl.is_previewing_phase2_blink():
			next_st = _jarl.choose_next_phase2_state()
			_next_attack_state = next_st
		# Đòn Phong Ấn Băng giữ gấu ẩn thân hoàn toàn (không mở ấn tái xuất sớm) rồi bàn giao thẳng cho JarlP2GlacialSeal!
		if not _jarl.is_previewing_phase2_blink() and next_st == &"JarlP2GlacialSeal":
			_handoff_hidden = true
			state_machine.transition_to(&"JarlP2GlacialSeal")
			return
		_enter_seal_telegraph()


func _enter_seal_telegraph() -> void:
	_sub_phase = SubPhase.SEAL_TELEGRAPH
	_phase_elapsed = 0.0

	# Cập nhật lại góc xoay hướng về Player phòng trường hợp Player vừa chạy vòng trong lúc gấu tàng hình.
	_jarl.face_target_instantly()
	if is_instance_valid(_blink_fx):
		_blink_fx.begin_reform_telegraph(
			_blink_target_pos,
			_data.blink_seal_radius,
			_data.seal_telegraph_duration,
			_data.reform_duration
		)


func _tick_seal_telegraph() -> void:
	var tele_dur := maxf(_data.seal_telegraph_duration, 0.05)
	if _phase_elapsed >= tele_dur:
		_enter_reform_crystallize()


func _enter_reform_crystallize() -> void:
	_jarl.face_target_instantly()
	_jarl.play_sfx_at(&"p2_blink_reform", _blink_target_pos, 0.0, 0.0, 0.0, true)
	# Nếu đã có đòn tấn công Phase 2 kế tiếp (chiến đấu thật hoặc test Menu O chiêu Phase 2):
	# bàn giao NGAY LẬP TỨC sang state tấn công để animation windup + kết tinh vũ khí chạy SONG SONG mượt tuyệt đối trong lúc thân gấu tái kết tinh từ ấn cổ tự!
	var next_st := _next_attack_state
	if next_st.is_empty() and not _jarl.is_previewing_phase2_blink():
		next_st = _jarl.choose_next_phase2_state()
	if not _jarl.is_previewing_phase2_blink() and not next_st.is_empty():
		_handoff_parallel_reform = true
		_restore_visibility_and_physics()
		if _jarl.vfx != null:
			_jarl.vfx.begin_parallel_reform(
				_jarl,
				_data.reform_duration,
				_data.blink_seal_radius,
				_data.reform_screen_shake,
				_data.reform_shard_count
			)
		state_machine.transition_to(next_st)
		return

	_sub_phase = SubPhase.REFORM_CRYSTALLIZE
	_phase_elapsed = 0.0

	if _jarl.vfx != null:
		_jarl.vfx.set_lock_hips_xz(false)
		_jarl.vfx.set_body_dissolve(1.0, _jarl.global_position.y)

	# Phát sẵn clip windup đòn Phase 2 nếu được gắn song song, ngược lại phát dáng chiến đấu Idle uy nghiêm.
	var reform_clip := _parallel_windup_clip if (not _parallel_windup_clip.is_empty() and _anim != null and _anim.has_animation(_parallel_windup_clip)) else CLIP_IDLE
	if _anim != null and _anim.has_animation(reform_clip):
		_anim.play(reform_clip, 0.0)
		_anim.advance(0.0)

	_jarl.model.visible = true
	if is_instance_valid(_blink_fx):
		_blink_fx.begin_reform_crystallize(_blink_target_pos, _data.reform_duration, _data.reform_shard_count)


func _tick_reform_crystallize(delta: float) -> void:
	_jarl.apply_gravity(delta)
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0
	_jarl.move_and_slide()
	if _jarl.has_target():
		_jarl.turn_toward_target(delta, 7.5)

	var dur := maxf(_data.reform_duration, 0.12)
	var u := clampf(_phase_elapsed / dur, 0.0, 1.0)
	# Kết tinh ngược từ chân (1.0) lên đỉnh sừng (0.0) nhanh gọn ở phần cuối tạo cú khóa khối sắc bén.
	var dissolve_p := 1.0 - pow(u, 0.88)
	if _jarl.vfx != null:
		_jarl.vfx.set_body_dissolve(dissolve_p, _jarl.global_position.y)

	if u >= 1.0:
		_complete_reform()


func _complete_reform() -> void:
	_restore_visibility_and_physics()
	if _jarl.vfx != null:
		_jarl.vfx.clear_body_dissolve()
		_jarl.vfx.set_phase2_ambient_fx_visible(true)
		_jarl.vfx.pulse_phase2_halo_attack()
	if _jarl.hurtbox != null:
		_jarl.hurtbox.invulnerable = _saved_invulnerable
		_jarl.hurtbox.set_deferred(&"monitorable", _saved_monitorable)
		_jarl.hurtbox.monitorable = _saved_monitorable
	if is_instance_valid(_blink_fx):
		_blink_fx.play_reform_complete_fx(_jarl.global_position, _data.blink_seal_radius, _data.reform_screen_shake)

	if _jarl.is_previewing_phase2_blink():
		_sub_phase = SubPhase.PREVIEW_SETTLE
		_phase_elapsed = 0.0
		return

	var next_st := _next_attack_state if not _next_attack_state.is_empty() else _jarl.choose_next_phase2_state()
	if not next_st.is_empty():
		state_machine.transition_to(next_st)
	else:
		state_machine.transition_to(&"JarlPhase2Advance")


func _tick_preview_settle(delta: float) -> void:
	_jarl.apply_gravity(delta)
	_jarl.velocity.x = 0.0
	_jarl.velocity.z = 0.0
	_jarl.move_and_slide()
	if _phase_elapsed >= 0.30:
		_jarl.finish_phase2_blink_preview()


func _restore_visibility_and_physics() -> void:
	_jarl.model.visible = true
	if _collision_ghosted:
		_jarl.collision_layer = _saved_collision_layer
		_jarl.collision_mask = _saved_collision_mask
		_collision_ghosted = false


## Chọn điểm xuất hiện an toàn trên đường tròn quanh Player:
## - Có mặt sàn phẳng đi được (không rơi vực, không đứng lên đầu trụ/bậc ngai);
## - Thoáng bán kính thân gấu (không kẹt tường/trụ) và có đường nhìn tới Player;
## - Ưu tiên lệch ít nhất ~55° so với vị trí vừa tan biến để tạo cảm giác bất ngờ.
func _pick_safe_circle_position() -> Vector3:
	if not _jarl.has_target():
		return _vanish_origin_pos
	var center := _jarl.target.global_position
	var base_y := _vanish_origin_pos.y
	var raw_min := _custom_radius_min if _custom_radius_min > 0.0 else _data.blink_circle_radius_min
	var raw_max := _custom_radius_max if _custom_radius_max > 0.0 else _data.blink_circle_radius_max
	var r_min := maxf(raw_min, 2.5)
	var r_max := maxf(raw_max, r_min)

	var from_player := (_vanish_origin_pos - center).slide(Vector3.UP)
	var vanish_angle := atan2(from_player.z, from_player.x) if from_player.length_squared() > 0.04 else 0.0

	# Thử theo 3 tầng bán kính (ưu tiên đúng khoảng vòng tròn chuẩn trước, dự phòng co dần nếu Player ép sát góc tường).
	var radius_bands: Array[Vector2] = [
		Vector2(r_min, r_max),
		Vector2(maxf(r_min * 0.72, 3.2), maxf(r_max * 0.78, 4.2)),
		Vector2(2.8, 4.5),
	]
	for band: Vector2 in radius_bands:
		var best_fallback := Vector3.ZERO
		var has_fallback := false
		for _attempt: int in range(18):
			var ang := _rng.randf_range(0.0, TAU)
			var ang_diff := absf(wrapf(ang - vanish_angle, -PI, PI))
			var rad := _rng.randf_range(band.x, band.y)
			var raw_pt := Vector3(center.x + cos(ang) * rad, base_y, center.z + sin(ang) * rad)
			var valid_pt := _validate_arena_point(raw_pt, center, base_y)
			if valid_pt.y > -9990.0:
				if ang_diff >= deg_to_rad(55.0):
					return valid_pt
				if not has_fallback:
					best_fallback = valid_pt
					has_fallback = true
		if has_fallback:
			return best_fallback

	return _vanish_origin_pos


func _validate_arena_point(candidate: Vector3, player_pos: Vector3, ref_y: float) -> Vector3:
	var world := _jarl.get_world_3d()
	if world == null:
		return candidate
	var space := world.direct_space_state

	# 1. Dò mặt sàn phẳng phía dưới (tránh vực & tránh nhảy lên đỉnh trụ/ngai cao).
	var floor_q := PhysicsRayQueryParameters3D.create(
		Vector3(candidate.x, ref_y + 2.8, candidate.z),
		Vector3(candidate.x, ref_y - 2.4, candidate.z),
		LAYER_WORLD
	)
	floor_q.collide_with_areas = false
	floor_q.collide_with_bodies = true
	var floor_hit := space.intersect_ray(floor_q)
	if floor_hit.is_empty():
		return Vector3(0.0, -9999.0, 0.0)
	var floor_pos: Vector3 = floor_hit["position"]
	var floor_nrm: Vector3 = floor_hit["normal"]
	if floor_nrm.y < 0.75 or absf(floor_pos.y - ref_y) > 1.65:
		return Vector3(0.0, -9999.0, 0.0)

	# 2. Kiểm tra đường thẳng từ Player tới điểm xuất hiện không bị tường/vách ngăn chặn.
	var los_from := Vector3(player_pos.x, floor_pos.y + 1.25, player_pos.z)
	var los_to := Vector3(floor_pos.x, floor_pos.y + 1.25, floor_pos.z)
	if los_from.distance_squared_to(los_to) > 0.25:
		var los_q := PhysicsRayQueryParameters3D.create(los_from, los_to, LAYER_WORLD)
		los_q.collide_with_areas = false
		los_q.collide_with_bodies = true
		if not space.intersect_ray(los_q).is_empty():
			return Vector3(0.0, -9999.0, 0.0)

	# 3. Kiểm tra 8 hướng quanh thân gấu (bán kính 1.45m) để không kẹt góc tường hay cạ trụ đá.
	var clearance := 1.45
	for i: int in range(8):
		var a := TAU * float(i) / 8.0
		var ray_end := los_to + Vector3(cos(a) * clearance, 0.0, sin(a) * clearance)
		var wall_q := PhysicsRayQueryParameters3D.create(los_to, ray_end, LAYER_WORLD)
		wall_q.collide_with_areas = false
		wall_q.collide_with_bodies = true
		if not space.intersect_ray(wall_q).is_empty():
			return Vector3(0.0, -9999.0, 0.0)

	return floor_pos
