class_name PyralonP3CrimsonGrid
extends EnemyState
## Đòn 2 Phase 3: Lưới Lông Đỏ Bát Giác (Crimson Octagon Feather Siege):
## 1. Bay lên tâm sân (khóa mặt về cổng +Z) & phóng xích lửa không né được kéo player về tâm, khóa đi/dash/rướng đánh thường.
## 2. Triệu hồi 64 lông đỏ trên đầu với shader cháy mọc từ dưới lên -> phóng vút lên trời -> cắm 4 cặp cạnh đối diện ngược chiều nhau (8 cạnh bát giác).
## 3. Dựng tường lửa bát giác trong (~10.2m, 0 sát thương, chặn player) rồi mới thả xích.
## 4. Pha 1: Toàn bộ lông nhổ lên hướng vào trong; mỗi 1.4s 1 cạnh ngẫu nhiên bật laser 0.5s rồi phóng xuyên phòng (gió E thổi bật được).
## 5. Pha 2: 4 đợt lưới vợt cầu lông (mỗi đợt 2 cạnh vuông góc 90°, không dùng lại cạnh đợt liền trước) -> dọn sạch -> PyralonP3Kneel.

enum Stage {
	IDLE,
	ASCEND_SLOW,
	SUMMON_OVERHEAD,
	COIL_X,
	BURST_SPREAD,
	SKY_LAUNCH,
	PAIR_DROP,
	ERECT_WALL,
	UPROOT_HOVER,
	SINGLE_EDGE_BARRAGE,
	BADMINTON_GRID_WAVES,
	CLEANUP,
}

const OPPOSITE_PAIRS := [[0, 4], [1, 5], [2, 6], [3, 7]]
const PERP_PAIRS := [[0, 2], [1, 3], [4, 6], [5, 7]]

var _bird: Pyralon
var _animator: AnimationPlayer
var _stage: Stage = Stage.IDLE
var _timer: float = 0.0
var _start_origin: Vector3 = Vector3.ZERO
var _arena_center: Vector3 = Vector3.ZERO

var _pull_chain: PyralonP3PullChain
var _fire_wall: PyralonP3FireWall
var _feathers: Array[PyralonP3CrimsonFeather] = []

var _pair_idx: int = 0
var _drop_step: int = 0
var _drop_stagger_t: float = 0.0
var _pair_wait_t: float = 0.0

var _single_order: Array[int] = []
var _single_idx: int = 0
var _single_timer: float = 0.0
var _single_warned: bool = false
var _single_launched: bool = false
var _single_edge_history: Array[int] = []

var _grid_order: Array[Array] = []
var _grid_idx: int = 0
var _grid_timer: float = 0.0
var _grid_warned: bool = false
var _grid_launched: bool = false
var _grid_wave_history: Array[Array] = []


func _ready() -> void:
	super()
	_bird = enemy as Pyralon
	_animator = _bird.animation_player() if _bird != null else null
	_ensure_rig_nodes()


func _ensure_rig_nodes() -> void:
	if _pull_chain == null:
		_pull_chain = PyralonP3PullChain.new()
		_pull_chain.name = &"P3PullChain"
		add_child(_pull_chain)
	if _fire_wall == null:
		_fire_wall = PyralonP3FireWall.new()
		_fire_wall.name = &"P3InnerFireWall"
		add_child(_fire_wall)


func _ensure_feather_pool(needed: int) -> void:
	while _feathers.size() < needed:
		var f := PyralonP3CrimsonFeather.new()
		f.name = &"CrimsonGridFeather_%d" % _feathers.size()
		add_child(f)
		_feathers.append(f)


func enter(_previous: StringName) -> void:
	_bird = enemy as Pyralon
	_animator = _bird.animation_player()
	_ensure_rig_nodes()
	_bird.hitbox.cancel()
	_bird.velocity = Vector3.ZERO
	if _bird.phase_three != null and not _bird.phase_three.is_in_phase_three:
		_bird.phase_three.set_phase_three_form(true, true)

	_arena_center = _bird.get_p3_arena_center()
	_start_origin = _bird.field.floor_at(_bird.global_position)
	_bird.global_position = _start_origin
	_bird.lock_p3_gate_facing()
	_bird.set_air_pose(false)
	_bird.hurtbox.invulnerable = true

	_single_edge_history.clear()
	_grid_wave_history.clear()
	_begin_ascend_slow()


func exit() -> void:
	cleanup_immediate()
	if _bird != null:
		_bird.set_air_pose(false)
		if not _bird.is_dead():
			_bird.hurtbox.invulnerable = false
	if _animator != null:
		_animator.speed_scale = 1.0


func cleanup_immediate() -> void:
	_stage = Stage.IDLE
	if _bird != null and _bird.phase_three != null:
		_bird.phase_three.hide_coil_rings()
	if is_instance_valid(_pull_chain):
		_pull_chain.cancel()
	if is_instance_valid(_fire_wall):
		_fire_wall.deactivate_immediate()
	for f: PyralonP3CrimsonFeather in _feathers:
		if is_instance_valid(f):
			f.reset_off()


func get_stage_name() -> StringName:
	match _stage:
		Stage.ASCEND_SLOW: return &"ASCEND_SLOW"
		Stage.SUMMON_OVERHEAD: return &"SUMMON_OVERHEAD"
		Stage.COIL_X: return &"COIL_X"
		Stage.BURST_SPREAD: return &"BURST_SPREAD"
		Stage.SKY_LAUNCH: return &"SKY_LAUNCH"
		Stage.PAIR_DROP: return &"PAIR_DROP"
		Stage.ERECT_WALL: return &"ERECT_WALL"
		Stage.UPROOT_HOVER: return &"UPROOT_HOVER"
		Stage.SINGLE_EDGE_BARRAGE: return &"SINGLE_EDGE_BARRAGE"
		Stage.BADMINTON_GRID_WAVES: return &"BADMINTON_GRID_WAVES"
		Stage.CLEANUP: return &"CLEANUP"
	return &"IDLE"


func get_feathers() -> Array[PyralonP3CrimsonFeather]:
	return _feathers


func get_fire_wall() -> PyralonP3FireWall:
	return _fire_wall


func get_pull_chain() -> PyralonP3PullChain:
	return _pull_chain


func get_single_edge_history() -> Array[int]:
	return _single_edge_history


func get_grid_wave_history() -> Array[Array]:
	return _grid_wave_history


func get_edge_slot_position(edge_idx: int, slot_idx: int) -> Vector3:
	var cfg := _bird.profile
	var count := maxi(4, cfg.p3_grid_feathers_per_edge)
	var apothem := maxf(cfg.p3_grid_outer_apothem, 8.0)
	var spacing := maxf(cfg.p3_grid_feather_spacing, 0.8)
	var ang := float(posmod(edge_idx, 8)) * (PI * 0.25)
	var normal := Vector3(cos(ang), 0.0, sin(ang))
	var tangent := Vector3(-normal.z, 0.0, normal.x)
	var offset := (float(slot_idx) - float(count - 1) * 0.5) * spacing
	return _arena_center + normal * apothem + tangent * offset


func get_edge_inward_dir(edge_idx: int) -> Vector3:
	var ang := float(posmod(edge_idx, 8)) * (PI * 0.25)
	return Vector3(-cos(ang), 0.0, -sin(ang)).normalized()


func physics_update(delta: float) -> void:
	_timer += delta
	_bird.velocity = Vector3.ZERO
	_bird.lock_p3_gate_facing()
	_bird.hurtbox.invulnerable = true
	if _stage != Stage.ASCEND_SLOW:
		_bird.set_air_pose(true)
	_bird.pose.update_bones()
	if _bird.phase_three != null:
		_bird.phase_three.sync_aura()

	var cfg := _bird.profile
	match _stage:
		Stage.ASCEND_SLOW:
			_step_ascend_slow(cfg)
		Stage.SUMMON_OVERHEAD:
			_step_summon_overhead(cfg)
		Stage.COIL_X:
			_step_coil_x(cfg)
		Stage.BURST_SPREAD:
			_step_burst_spread(cfg)
		Stage.SKY_LAUNCH:
			if _timer >= maxf(cfg.p3_grid_sky_rise_time, 0.20):
				_begin_pair_drop()
		Stage.PAIR_DROP:
			_step_pair_drop(delta, cfg)
		Stage.ERECT_WALL:
			_step_erect_wall(cfg)
		Stage.UPROOT_HOVER:
			if _timer >= maxf(cfg.p3_grid_uproot_time, 0.18) + 0.08:
				_begin_single_edge_barrage()
		Stage.SINGLE_EDGE_BARRAGE:
			_step_single_edge_barrage(delta, cfg)
		Stage.BADMINTON_GRID_WAVES:
			_step_badminton_grid_waves(delta, cfg)
		Stage.CLEANUP:
			if _timer >= 0.45:
				_finish_move()


func _begin_ascend_slow() -> void:
	_stage = Stage.ASCEND_SLOW
	_timer = 0.0
	var cfg := _bird.profile
	var count_per_edge := maxi(4, cfg.p3_grid_feathers_per_edge)
	_ensure_feather_pool(8 * count_per_edge)

	# Mở cổng không gian & bắn xích kéo giữ player tại tâm trong lúc Pyralon từ từ vỗ cánh bay lên.
	var portal_at := _arena_center + Vector3(1.85, 2.35, 0.65)
	_pull_chain.launch(_bird, portal_at, _bird.target, _arena_center, cfg.p3_grid_chain_speed, cfg.p3_grid_pull_speed)

	if _animator != null:
		var dur := maxf(cfg.p3_grid_ascend_time, 0.45)
		_animator.speed_scale = PyralonPhaseThreeRig.SLOW_ASCEND_LEN / dur
		_animator.play(PyralonPhaseThreeRig.SLOW_ASCEND, 0.14)
	_bird.play_sfx(&"wing_beat_heavy", 0.0, 1.02)


func _step_ascend_slow(cfg: PyralonData) -> void:
	var dur := maxf(cfg.p3_grid_ascend_time, 0.45)
	var u := clampf(_timer / dur, 0.0, 1.0)
	_bird.global_position = _start_origin.lerp(_arena_center, smoothstep(0.0, 1.0, u))
	_bird.set_air_pose(_bird.pose.displacement().y > 0.14 or u >= 0.28)
	if u >= 1.0:
		_bird.global_position = _arena_center
		_begin_summon_overhead(cfg)


func _begin_summon_overhead(cfg: PyralonData) -> void:
	_stage = Stage.SUMMON_OVERHEAD
	_timer = 0.0
	if _animator != null:
		_animator.speed_scale = 1.0
		_animator.play(PyralonPhaseThreeRig.SLOW_ASCEND, 0.0)
		_animator.seek(PyralonPhaseThreeRig.SLOW_ASCEND_LEN, true)
		_animator.pause()

	var count_per_edge := maxi(4, cfg.p3_grid_feathers_per_edge)
	var total := 8 * count_per_edge
	var mat_dur := maxf(cfg.p3_grid_materialize_time, 0.25)
	for e: int in 8:
		var in_dir := get_edge_inward_dir(e)
		for s: int in count_per_edge:
			var idx := e * count_per_edge + s
			var f := _feathers[idx]
			var slot_pos := get_edge_slot_position(e, s)
			var ring_ang := (float(idx) / float(total)) * TAU
			var ring_rad := 1.45 + float(idx % 3) * 0.58
			@warning_ignore("integer_division")
			var halo_pos := _arena_center + Vector3(cos(ring_ang) * ring_rad, 4.9 + float((idx / 3) % 2) * 0.65, sin(ring_ang) * ring_rad)
			f.start_summon(_bird, _arena_center, e, s, slot_pos, in_dir, halo_pos, mat_dur, cfg)
	_bird.play_sfx_at(&"p3_crimson_summon", _arena_center + Vector3.UP * 4.5, 0.0, 1.0, 0.0, false)


func _step_summon_overhead(cfg: PyralonData) -> void:
	var mat_dur := maxf(cfg.p3_grid_materialize_time, 0.25)
	var mat_ready := _timer >= mat_dur
	var chain_ready := _pull_chain.is_holding_at_center() or not is_instance_valid(_bird.target) or _timer >= mat_dur + 2.0
	if mat_ready and chain_ready:
		_begin_coil_x(cfg)


func _begin_coil_x(cfg: PyralonData) -> void:
	_stage = Stage.COIL_X
	_timer = 0.0
	_bird.play_sfx(&"p3_coil_charge", 0.0, 1.0, 0.0, false)
	if _animator != null:
		var dur := maxf(cfg.p3_grid_coil_time, 0.30)
		_animator.speed_scale = PyralonPhaseThreeRig.COIL_X_LEN / dur
		_animator.play(PyralonPhaseThreeRig.COIL_X, 0.12)


func _step_coil_x(cfg: PyralonData) -> void:
	var dur := maxf(cfg.p3_grid_coil_time, 0.30)
	var u := clampf(_timer / dur, 0.0, 1.0)
	if _bird.phase_three != null:
		_bird.phase_three.show_coil_rings(u)
	if u >= 1.0:
		_begin_burst_spread(cfg)


func _begin_burst_spread(cfg: PyralonData) -> void:
	_stage = Stage.BURST_SPREAD
	_timer = 0.0
	_bird.stop_sfx(&"p3_coil_charge")
	if _bird.phase_three != null:
		_bird.phase_three.hide_coil_rings()
		_bird.phase_three.play_golden_burst_vfx()
	if _animator != null:
		var dur := maxf(cfg.p3_grid_burst_time, 0.25)
		_animator.speed_scale = PyralonPhaseThreeRig.BURST_SPREAD_LEN / dur
		_animator.play(PyralonPhaseThreeRig.BURST_SPREAD, 0.06)
	_bird.play_sfx_at(&"p3_solar_burst", _arena_center, 0.0, 1.0, 0.0, false)
	ScreenShake.add_trauma_at(0.42, _arena_center, 10.0, 24.0)


func _step_burst_spread(cfg: PyralonData) -> void:
	var dur := maxf(cfg.p3_grid_burst_time, 0.25)
	if _timer >= dur:
		if _animator != null:
			_animator.speed_scale = 1.0
			_animator.play(PyralonPhaseThreeRig.BURST_HOLD, 0.12)
		_begin_sky_launch(cfg)


func _begin_sky_launch(cfg: PyralonData) -> void:
	_stage = Stage.SKY_LAUNCH
	_timer = 0.0
	var dur := maxf(cfg.p3_grid_sky_rise_time, 0.20)
	for f: PyralonP3CrimsonFeather in _feathers:
		f.begin_sky_rise(dur)
	_bird.play_sfx_at(&"wing_beat_heavy", _arena_center + Vector3.UP * 3.0, -1.0, 1.15)


func _begin_pair_drop() -> void:
	_stage = Stage.PAIR_DROP
	_timer = 0.0
	_pair_idx = 0
	_drop_step = 0
	_drop_stagger_t = 0.0
	_pair_wait_t = 0.0


func _step_pair_drop(delta: float, cfg: PyralonData) -> void:
	var count := maxi(4, cfg.p3_grid_feathers_per_edge)
	if _pair_idx >= OPPOSITE_PAIRS.size():
		_begin_erect_wall(cfg)
		return

	if _drop_step < count:
		_drop_stagger_t -= delta
		while _drop_step < count and _drop_stagger_t <= 0.0:
			var pair: Array = OPPOSITE_PAIRS[_pair_idx]
			var edge_a := int(pair[0])
			var edge_b := int(pair[1])
			# Vì T_b = -T_a trên bát giác đối xứng, tăng slot s ở cả edge_a và edge_b đồng thời quét theo 2 chiều ngược nhau!
			var fa := _feathers[edge_a * count + _drop_step]
			var fb := _feathers[edge_b * count + _drop_step]
			var slot_a := get_edge_slot_position(edge_a, _drop_step)
			fa.begin_perimeter_drop(slot_a, 0.20)
			fb.begin_perimeter_drop(get_edge_slot_position(edge_b, _drop_step), 0.20)
			_bird.play_sfx_at(&"p3_crimson_sky_slam", slot_a, -2.5, 1.0, 0.06, true)
			_drop_step += 1
			_drop_stagger_t += maxf(cfg.p3_grid_pair_drop_stagger, 0.02)
		if _drop_step >= count:
			_pair_wait_t = 0.22 + maxf(cfg.p3_grid_pair_pause, 0.04)
	else:
		_pair_wait_t -= delta
		if _pair_wait_t <= 0.0:
			_pair_idx += 1
			_drop_step = 0
			_drop_stagger_t = 0.0


func _begin_erect_wall(cfg: PyralonData) -> void:
	_stage = Stage.ERECT_WALL
	_timer = 0.0
	_fire_wall.erect(_arena_center, cfg.p3_grid_inner_wall_apothem, cfg.p3_grid_inner_wall_height, 0.44)
	_bird.play_sfx_at(&"p3_firewall_ignite", _arena_center, 0.0, 1.0, 0.0, false)
	ScreenShake.add_trauma_at(0.32, _arena_center, 10.0, 26.0)


func _step_erect_wall(cfg: PyralonData) -> void:
	if _timer >= 0.48:
		# Chỉ mở trói & thả xích sau khi đủ 8 cạnh lông và tường lửa bát giác đã dựng xong!
		_pull_chain.release()
		_begin_uproot_hover(cfg)


func _begin_uproot_hover(cfg: PyralonData) -> void:
	_stage = Stage.UPROOT_HOVER
	_timer = 0.0
	var dur := maxf(cfg.p3_grid_uproot_time, 0.18)
	for f: PyralonP3CrimsonFeather in _feathers:
		f.begin_uproot_hover(dur)
	_bird.play_sfx(&"feather_uproot", -1.0, 1.08)


func _begin_single_edge_barrage() -> void:
	_stage = Stage.SINGLE_EDGE_BARRAGE
	_timer = 0.0
	_single_order.clear()
	for e: int in 8:
		_single_order.append(e)
	_single_order.shuffle()
	_single_idx = 0
	_single_timer = 0.0
	_single_warned = false
	_single_launched = false
	_single_edge_history.clear()


func _step_single_edge_barrage(delta: float, cfg: PyralonData) -> void:
	var warn_dur := maxf(cfg.p3_grid_laser_warn_time, 0.15)
	var interval := maxf(cfg.p3_grid_single_edge_interval, warn_dur + 0.72)
	var span := maxf(cfg.p3_grid_outer_apothem, 8.0) * 2.0

	if _single_idx >= _single_order.size():
		if _timer >= 0.78:
			_begin_badminton_grid_waves()
		return

	_single_timer += delta
	var edge_idx := _single_order[_single_idx]
	if not _single_warned:
		_single_warned = true
		for f: PyralonP3CrimsonFeather in _feathers:
			if f.home_edge == edge_idx and f.mode in [PyralonP3CrimsonFeather.Mode.WALL_STUCK, PyralonP3CrimsonFeather.Mode.PERIMETER_STUCK]:
				f.begin_laser_warn(warn_dur, span)
		_bird.play_sfx_at(&"p3_laser_lock_warn", _arena_center, -1.0, 1.0, 0.0, false)

	if _single_warned and not _single_launched and _single_timer >= warn_dur:
		_single_launched = true
		_single_edge_history.append(edge_idx)
		for f: PyralonP3CrimsonFeather in _feathers:
			if f.home_edge == edge_idx and f.mode == PyralonP3CrimsonFeather.Mode.LASER_WARN:
				f.launch_cross(cfg.p3_grid_launch_speed, span)
		_bird.play_sfx_at(&"p3_grid_volley_fire", _arena_center, 0.0, 1.0, 0.05)

	if _single_launched and _single_timer >= interval:
		_single_idx += 1
		_single_timer = 0.0
		_single_warned = false
		_single_launched = false
		if _single_idx >= _single_order.size():
			_timer = 0.0


func _begin_badminton_grid_waves() -> void:
	_stage = Stage.BADMINTON_GRID_WAVES
	_timer = 0.0
	_grid_order.clear()
	var pool: Array[Array] = []
	for pair: Array in PERP_PAIRS:
		pool.append([int(pair[0]), int(pair[1])])
	pool.shuffle()
	var wave_goal := maxi(1, _bird.profile.p3_grid_badminton_waves)
	for i: int in wave_goal:
		_grid_order.append(pool[i % pool.size()])
	_grid_idx = 0
	_grid_timer = 0.0
	_grid_warned = false
	_grid_launched = false
	_grid_wave_history.clear()


func _step_badminton_grid_waves(delta: float, cfg: PyralonData) -> void:
	var warn_dur := maxf(cfg.p3_grid_laser_warn_time, 0.15)
	var interval := maxf(cfg.p3_grid_badminton_interval, warn_dur + 0.72)
	var span := maxf(cfg.p3_grid_outer_apothem, 8.0) * 2.0

	if _grid_idx >= _grid_order.size():
		if _timer >= 0.78:
			_begin_cleanup()
		return

	_grid_timer += delta
	var pair: Array = _grid_order[_grid_idx]
	var edge_a := int(pair[0])
	var edge_b := int(pair[1])

	if not _grid_warned:
		_grid_warned = true
		_prepare_edge_for_wave(edge_a, cfg)
		_prepare_edge_for_wave(edge_b, cfg)
		_warn_edge_one_per_slot(edge_a, warn_dur, span)
		_warn_edge_one_per_slot(edge_b, warn_dur, span)
		_bird.play_sfx_at(&"p3_laser_lock_warn", _arena_center, -0.5, 1.08, 0.0, false)

	if _grid_warned and not _grid_launched and _grid_timer >= warn_dur:
		_grid_launched = true
		_grid_wave_history.append([edge_a, edge_b])
		for f: PyralonP3CrimsonFeather in _feathers:
			if (f.edge_idx == edge_a or f.edge_idx == edge_b) and f.mode == PyralonP3CrimsonFeather.Mode.LASER_WARN:
				f.launch_cross(cfg.p3_grid_launch_speed, span)
		_bird.play_sfx_at(&"p3_grid_volley_fire", _arena_center, 0.5, 1.04, 0.05)
		ScreenShake.add_trauma_at(0.24, _arena_center, 10.0, 24.0)

	if _grid_launched and _grid_timer >= interval:
		_grid_idx += 1
		_grid_timer = 0.0
		_grid_warned = false
		_grid_launched = false
		if _grid_idx >= _grid_order.size():
			_timer = 0.0


func _warn_edge_one_per_slot(edge_idx: int, warn_dur: float, span: float) -> void:
	var picked_slots: Dictionary[int, bool] = {}
	for f: PyralonP3CrimsonFeather in _feathers:
		if f.edge_idx == edge_idx and f.mode in [PyralonP3CrimsonFeather.Mode.WALL_STUCK, PyralonP3CrimsonFeather.Mode.PERIMETER_STUCK]:
			if not picked_slots.has(f.slot_idx):
				picked_slots[f.slot_idx] = true
				f.begin_laser_warn(warn_dur, span)


func _prepare_edge_for_wave(edge_idx: int, cfg: PyralonData) -> void:
	# Đảm bảo mỗi cạnh chuẩn bị bắn lưới vợt đều có đủ 8 khe (tái dùng lông đã tắt, bị gió E thổi, hoặc bị dồn ở cạnh đối diện).
	var count := maxi(4, cfg.p3_grid_feathers_per_edge)
	var occupied: Dictionary[int, bool] = {}
	for f: PyralonP3CrimsonFeather in _feathers:
		if f.edge_idx == edge_idx and f.mode in [PyralonP3CrimsonFeather.Mode.WALL_STUCK, PyralonP3CrimsonFeather.Mode.PERIMETER_STUCK]:
			occupied[f.slot_idx] = true
	if occupied.size() >= count:
		return
	var opp_edge := (edge_idx + 4) % 8
	var opp_slots: Dictionary[int, Array] = {}
	for f: PyralonP3CrimsonFeather in _feathers:
		if f.edge_idx == opp_edge and f.mode in [PyralonP3CrimsonFeather.Mode.WALL_STUCK, PyralonP3CrimsonFeather.Mode.PERIMETER_STUCK]:
			if not opp_slots.has(f.slot_idx):
				opp_slots[f.slot_idx] = []
			(opp_slots[f.slot_idx] as Array).append(f)

	var in_dir := get_edge_inward_dir(edge_idx)
	for s: int in count:
		if occupied.has(s):
			continue
		var candidate: PyralonP3CrimsonFeather = null
		for f: PyralonP3CrimsonFeather in _feathers:
			if f.mode in [PyralonP3CrimsonFeather.Mode.OFF, PyralonP3CrimsonFeather.Mode.DEFLECTED]:
				candidate = f
				break
		if candidate == null:
			for opp_s: Variant in opp_slots.keys():
				var bucket := opp_slots[opp_s] as Array
				if bucket.size() > 1:
					candidate = bucket.pop_back() as PyralonP3CrimsonFeather
					break
		if candidate != null:
			candidate.slot_idx = s
			candidate.snap_ready_for_wave(get_edge_slot_position(edge_idx, s), in_dir, edge_idx)


func _begin_cleanup() -> void:
	_stage = Stage.CLEANUP
	_timer = 0.0
	_fire_wall.dissolve(0.38)
	for f: PyralonP3CrimsonFeather in _feathers:
		f.begin_dissolve(0.38)


func _finish_move() -> void:
	cleanup_immediate()
	if _bird.is_previewing() and _bird.get_active_preview_id() == Pyralon.P3_CRIMSON_GRID:
		_bird.end_move_preview()
		return
	state_machine.transition_to(&"PyralonP3Kneel")
