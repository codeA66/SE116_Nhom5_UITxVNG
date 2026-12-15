extends EnemyState
## Đòn 1 Phase 3: Mưa lông vàng Thái Dương (6 giây).
## - Nếu vừa biến hình xong: giữ ngay pose bung lực BURST_HOLD trên không và xả liên hoàn lông vàng khắp phòng.
## - Nếu đánh lại từ vòng lặp / Menu O: bay lên -> gồng chữ X -> bung sóng năng lượng vàng duy nhất -> xả 6s lông vàng.
## - Mọi lông vàng tự phát nổ sau 1.0 giây kể từ lúc chạm sàn (bất kể player ở gần hay xa).

enum Stage { ASCEND, COIL, BURST_OPEN, STORM }

var _bird: Pyralon
var _animator: AnimationPlayer
var _stage: Stage = Stage.ASCEND
var _timer: float = 0.0
var _volley_timer: float = 0.0
var _volley_index: int = 0


func _ready() -> void:
	super()
	_bird = enemy as Pyralon
	_animator = _bird.animation_player()


func enter(_previous: StringName) -> void:
	_bird = enemy as Pyralon
	_animator = _bird.animation_player()
	_bird.hitbox.cancel()
	_bird.velocity = Vector3.ZERO
	if _bird.phase_three != null and not _bird.phase_three.is_in_phase_three:
		_bird.phase_three.set_phase_three_form(true, true)
	if _bird.has_target():
		var dir := (_bird.target.global_position - _bird.global_position).slide(Vector3.UP)
		if dir.length_squared() > 0.01:
			_bird.face_instantly(dir.normalized())

	_bird.hurtbox.invulnerable = true
	if _bird.consume_p3_skip_opening_coil():
		_enter_storm()
	else:
		_enter_ascend()


func exit() -> void:
	if _bird.phase_three != null:
		_bird.phase_three.hide_coil_rings()
	_bird.set_air_pose(false)
	_bird.hurtbox.invulnerable = false
	if _animator != null:
		_animator.speed_scale = 1.0


func physics_update(delta: float) -> void:
	_timer += delta
	_bird.velocity = Vector3.ZERO
	if _bird.has_target():
		var flat := (_bird.target.global_position - _bird.global_position).slide(Vector3.UP)
		if flat.length_squared() > 0.01:
			_bird.face_direction(flat.normalized(), delta)
	_bird.pose.update_bones()
	if _bird.phase_three != null:
		_bird.phase_three.sync_aura()

	var cfg := _bird.profile
	match _stage:
		Stage.ASCEND:
			var dur := maxf(cfg.phase_three_recast_ascend_time, 0.35)
			_bird.set_air_pose(_bird.pose.displacement().y > 0.14 or _timer >= dur * 0.25)
			_bird.hurtbox.invulnerable = true
			if _timer >= dur:
				_enter_coil()
		Stage.COIL:
			var dur := maxf(cfg.phase_three_recast_coil_time, 0.30)
			var u := clampf(_timer / dur, 0.0, 1.0)
			_bird.set_air_pose(true)
			_bird.hurtbox.invulnerable = true
			if _bird.phase_three != null:
				_bird.phase_three.show_coil_rings(u)
			if _timer >= dur:
				_enter_burst_open()
		Stage.BURST_OPEN:
			_bird.set_air_pose(true)
			_bird.hurtbox.invulnerable = true
			if _timer >= PyralonPhaseThreeRig.BURST_SPREAD_LEN * 0.45:
				_enter_storm()
		Stage.STORM:
			_bird.set_air_pose(true)
			_bird.hurtbox.invulnerable = true
			_step_storm(delta, cfg)


func _enter_ascend() -> void:
	_stage = Stage.ASCEND
	_timer = 0.0
	var dur := maxf(_bird.profile.phase_three_recast_ascend_time, 0.35)
	_animator.speed_scale = PyralonPhaseThreeRig.SLOW_ASCEND_LEN / dur
	_animator.play(PyralonPhaseThreeRig.SLOW_ASCEND, 0.12)
	_bird.play_sfx(&"wing_beat_heavy", 0.0, 1.06)


func _enter_coil() -> void:
	_stage = Stage.COIL
	_timer = 0.0
	var dur := maxf(_bird.profile.phase_three_recast_coil_time, 0.30)
	_animator.speed_scale = PyralonPhaseThreeRig.COIL_X_LEN / dur
	_animator.play(PyralonPhaseThreeRig.COIL_X, 0.10)


func _enter_burst_open() -> void:
	_stage = Stage.BURST_OPEN
	_timer = 0.0
	if _bird.phase_three != null:
		_bird.phase_three.hide_coil_rings()
		_bird.phase_three.play_golden_burst_vfx()
	_animator.speed_scale = 1.0
	_animator.play(PyralonPhaseThreeRig.BURST_SPREAD, 0.06)
	_bird.play_sfx_at(&"resonance_slam_wave", _bird.global_position, -1.5, 1.15, 0.0, false)
	ScreenShake.add_trauma_at(0.45, _bird.global_position, 10.0, 24.0)


func _enter_storm() -> void:
	_stage = Stage.STORM
	_timer = 0.0
	_volley_timer = 0.0
	_volley_index = 0
	_bird.set_air_pose(true)
	_bird.hurtbox.invulnerable = true
	_animator.speed_scale = 1.0
	if _animator.current_animation != PyralonPhaseThreeRig.BURST_HOLD:
		_animator.play(PyralonPhaseThreeRig.BURST_HOLD, 0.12)
	# Phóng ngay đợt lông đầu tiên tại khoảnh khắc mở bão lông.
	_fire_gold_volley()


func _step_storm(delta: float, cfg: PyralonData) -> void:
	_volley_timer += delta
	var interval := maxf(cfg.phase_three_storm_volley_interval, 0.08)
	while _volley_timer >= interval:
		_volley_timer -= interval
		_fire_gold_volley()

	if _timer >= maxf(cfg.phase_three_storm_duration, 0.5):
		_finish_move()


func _fire_gold_volley() -> void:
	var cfg := _bird.profile
	var count := maxi(1, cfg.phase_three_storm_feathers_per_volley)
	var bias := _bird.target.global_position if _bird.has_target() else Vector3.ZERO
	var spots := _bird.field.sample_arena_gold_spots(count, cfg.phase_three_storm_gold_spacing, bias)
	if spots.is_empty():
		return
	var auto_delay := maxf(cfg.phase_three_gold_auto_detonate_delay, 0.20)
	var drop_dur := maxf(cfg.phase_three_gold_drop_time, 0.18)
	for i: int in spots.size():
		var wing_origin := _bird.pose.wing_point((_volley_index + i) % 2, false)
		_bird.field.drop_gold_auto(wing_origin, spots[i], auto_delay, drop_dur)
	_bird.play_sfx_at(&"feather_throw", _bird.global_position, -3.5, 1.08, 0.11)
	_volley_index += 1


func _finish_move() -> void:
	if _bird.is_previewing() and _bird.get_active_preview_id() == Pyralon.P3_FEATHER_STORM:
		_bird.end_move_preview()
		return
	state_machine.transition_to(&"PyralonP3Kneel")
