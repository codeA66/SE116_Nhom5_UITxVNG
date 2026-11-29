class_name AshwingP2TailRig
extends SkeletonModifier3D
## Điều khiển thủ tục 10 đốt xương đuôi tail_01..tail_10 theo từng khớp có giới hạn tốc độ,
## độ trễ pha gốc->chóp và dáng cung cong đều, giữ nguyên giữa các phát bắn rồi trả về chậm.

const P2_DATA := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")

const TAIL_BONE_NAMES: Array[StringName] = [
	&"tail_01", &"tail_02", &"tail_03", &"tail_04", &"tail_05",
	&"tail_06", &"tail_07", &"tail_08", &"tail_09", &"tail_10",
]
const NECK_HEAD_BONE_NAMES: Array[StringName] = [
	&"neck_01", &"neck_02", &"neck_03", &"neck_04", &"neck_05", &"head",
]
const NECK_HEAD_WEIGHTS: Array[float] = [0.08, 0.14, 0.18, 0.20, 0.20, 0.20]
const RING_CAP: int = 192
const CURL_RAMP_SEC: float = 0.28
const MAX_DESIRED_BEND_DEG: float = 28.0
const MAX_LIVE_BEND_DEG: float = 32.0

enum Mode { IDLE, AIMING, RETURNING }

var _tail_ids: PackedInt32Array
var _neck_head_ids: PackedInt32Array
var _neck_orig_poses: Array[Transform3D] = []
var _neck_new_poses: Array[Transform3D] = []
var _jaw_id: int = -1
var _socket_id: int = -1
var _spine_id: int = -1
var _seg_lens: PackedFloat32Array
var _total_len: float = 8.0
var _head_id: int = -1
var _pelvis_id: int = -1

var _mode: Mode = Mode.IDLE
var _mode_age: float = 0.0
var _sim_time: float = 0.0
var _target_world: Vector3 = Vector3.ZERO
var _aim_dir_world: Vector3 = Vector3.FORWARD
var _tip_world: Vector3 = Vector3.ZERO
var _crown_world: Vector3 = Vector3.ZERO
var _needs_capture: bool = false

var _max_turn_deg: float = 70.0
var _joint_lag: float = 0.05
var _arc_height: float = 0.56
var _return_duration: float = 1.6
var _recoil_duration: float = 0.34
var _recoil_angle_deg: float = 24.0
var _recoil_pullback: float = 0.65
var _head_cone_deg: float = 75.0
var _head_max_yaw_deg: float = 28.0
var _recoil_age: float = -1.0
var _cur_head_yaw: float = 0.0
var _bone_override_valid: bool = false
var _neck_override_active: bool = false
var _tail_bone_poses: Array[Transform3D] = []
var _jaw_new_pose: Transform3D = Transform3D.IDENTITY
var _socket_new_pose: Transform3D = Transform3D.IDENTITY

var _joint_dirs: Array[Vector3] = []
var _desired_dirs: Array[Vector3] = []
var _idle_pelvis_dirs: Array[Vector3] = []
var _joint_world_dirs: Array[Vector3] = []
var _joint_world_pos: PackedVector3Array
var _sim_pts: PackedVector3Array
var _joint_weights: PackedFloat32Array

var _hist_pos: PackedVector3Array
var _hist_time: PackedFloat64Array
var _hist_head: int = -1
var _hist_count: int = 0


func _ready() -> void:
	influence = 0.0
	active = false
	_allocate_buffers()
	_cache_bones()


func begin_aim(world_pos: Vector3, phase2_data: P2_DATA = null) -> void:
	_apply_params(phase2_data)
	_cache_bones()
	_target_world = world_pos
	if _mode == Mode.IDLE:
		_needs_capture = true
		_clear_history(world_pos)
	elif _mode == Mode.RETURNING:
		_clear_history(world_pos)
	_mode = Mode.AIMING
	_mode_age = 0.0
	active = true
	if _hist_count <= 0:
		_record_history(world_pos)


func begin_return(return_duration: float = -1.0) -> void:
	if _mode == Mode.IDLE:
		return
	if return_duration > 0.0:
		_return_duration = return_duration
	_mode = Mode.RETURNING
	_mode_age = 0.0
	active = true


func set_aim_active(enabled: bool) -> void:
	if enabled:
		begin_aim(_target_world)
	else:
		begin_return()


func set_target_world(world_pos: Vector3) -> void:
	_target_world = world_pos


func reset_immediately() -> void:
	_mode = Mode.IDLE
	_mode_age = 0.0
	_recoil_age = -1.0
	_cur_head_yaw = 0.0
	_bone_override_valid = false
	_neck_override_active = false
	_needs_capture = false
	_hist_head = -1
	_hist_count = 0
	for i: int in TAIL_BONE_NAMES.size():
		if _joint_weights.size() > i:
			_joint_weights[i] = 0.0
	influence = 0.0
	active = false


func trigger_fire_recoil() -> void:
	_recoil_age = 0.0


func get_head_yaw_deg() -> float:
	return rad_to_deg(_cur_head_yaw)


func get_joint_world_positions() -> PackedVector3Array:
	return _joint_world_pos


func is_idle() -> bool:
	return _mode == Mode.IDLE and not active


func get_mode() -> int:
	return int(_mode)


func get_aim_error_deg() -> float:
	if _tail_ids.is_empty():
		return 180.0
	var ref_origin := _tip_world if _tip_world != Vector3.ZERO else _crown_world
	var to_tgt := _target_world - ref_origin
	if to_tgt.length_squared() < 0.0025:
		return 0.0
	var cur := _aim_dir_world
	if cur.length_squared() < 0.0001:
		return 180.0
	return rad_to_deg(cur.normalized().angle_to(to_tgt.normalized()))


func is_aim_aligned(tolerance_deg: float = 10.0) -> bool:
	if _mode != Mode.AIMING or _needs_capture:
		return false
	if _joint_weights.size() >= 10 and _joint_weights[9] < 0.85:
		return false
	return get_aim_error_deg() <= maxf(tolerance_deg, 1.0)


func get_joint_world_directions() -> Array[Vector3]:
	return _joint_world_dirs.duplicate()


func get_tip_world_position() -> Vector3:
	if active and _tip_world != Vector3.ZERO:
		return _tip_world
	var skel := get_skeleton()
	if skel != null and _tail_ids.size() == TAIL_BONE_NAMES.size() and _tail_ids[9] >= 0:
		return skel.global_transform * skel.get_bone_global_pose(_tail_ids[9]).origin
	return _tip_world


func get_aim_direction_world() -> Vector3:
	return _aim_dir_world


func has_active_bone_overrides() -> bool:
	return active and _bone_override_valid


## Skeleton3D trộn pose modifier theo `influence`; hiệu ứng bám xương phải trộn y hệt để lúc thu đuôi về không lòi ra "đuôi thứ hai".
func get_bone_pose_or_default(bone_idx: int, fallback: Transform3D) -> Transform3D:
	if not has_active_bone_overrides() or bone_idx < 0:
		return fallback
	var w := clampf(influence, 0.0, 1.0)
	for i: int in _tail_ids.size():
		if _tail_ids[i] == bone_idx and i < _tail_bone_poses.size():
			return fallback.interpolate_with(_tail_bone_poses[i], w)
	if _neck_override_active:
		for k: int in _neck_head_ids.size():
			if _neck_head_ids[k] == bone_idx and k < _neck_new_poses.size():
				return fallback.interpolate_with(_neck_new_poses[k], w)
		if bone_idx == _jaw_id:
			return fallback.interpolate_with(_jaw_new_pose, w)
		if bone_idx == _socket_id:
			return fallback.interpolate_with(_socket_new_pose, w)
	return fallback


func apply_overrides_to_pose_array(poses: Array[Transform3D]) -> void:
	if not has_active_bone_overrides():
		return
	var w := clampf(influence, 0.0, 1.0)
	var p_count := poses.size()
	for i: int in _tail_ids.size():
		var idx: int = _tail_ids[i]
		if idx >= 0 and idx < p_count and i < _tail_bone_poses.size():
			poses[idx] = poses[idx].interpolate_with(_tail_bone_poses[i], w)
	if _neck_override_active:
		for k: int in _neck_head_ids.size():
			var nk: int = _neck_head_ids[k]
			if nk >= 0 and nk < p_count and k < _neck_new_poses.size():
				poses[nk] = poses[nk].interpolate_with(_neck_new_poses[k], w)
		if _jaw_id >= 0 and _jaw_id < p_count:
			poses[_jaw_id] = poses[_jaw_id].interpolate_with(_jaw_new_pose, w)
		if _socket_id >= 0 and _socket_id < p_count:
			poses[_socket_id] = poses[_socket_id].interpolate_with(_socket_new_pose, w)


func _apply_params(phase2_data: P2_DATA) -> void:
	if phase2_data == null:
		return
	_max_turn_deg = maxf(phase2_data.p2_tail_joint_max_turn_deg, 10.0)
	_joint_lag = maxf(phase2_data.p2_tail_joint_lag, 0.0)
	_arc_height = clampf(phase2_data.p2_tail_arc_height, 0.25, 0.95)
	_return_duration = maxf(phase2_data.p2_tail_return_duration, 0.2)
	_recoil_duration = maxf(phase2_data.p2_tail_recoil_duration, 0.1)
	_recoil_angle_deg = maxf(phase2_data.p2_tail_recoil_angle_deg, 0.0)
	_recoil_pullback = maxf(phase2_data.p2_tail_recoil_pullback, 0.0)
	_head_cone_deg = clampf(phase2_data.p2_tail_head_track_cone_deg, 10.0, 150.0)
	_head_max_yaw_deg = clampf(phase2_data.p2_tail_head_max_yaw_deg, 0.0, 60.0)


func _allocate_buffers() -> void:
	var n := TAIL_BONE_NAMES.size()
	_joint_dirs.resize(n)
	_desired_dirs.resize(n)
	_idle_pelvis_dirs.resize(n)
	_joint_world_dirs.resize(n)
	_joint_world_pos.resize(n)
	_sim_pts.resize(n)
	_joint_weights.resize(n)
	_neck_orig_poses.resize(NECK_HEAD_BONE_NAMES.size())
	_neck_new_poses.resize(NECK_HEAD_BONE_NAMES.size())
	_tail_bone_poses.resize(n)
	_hist_pos.resize(RING_CAP)
	_hist_time.resize(RING_CAP)
	for i: int in n:
		_joint_dirs[i] = Vector3.BACK
		_desired_dirs[i] = Vector3.BACK
		_idle_pelvis_dirs[i] = Vector3.BACK
		_joint_world_dirs[i] = Vector3.BACK
		_joint_world_pos[i] = Vector3.ZERO
		_sim_pts[i] = Vector3.ZERO
		_joint_weights[i] = 0.0
		_tail_bone_poses[i] = Transform3D.IDENTITY


func _cache_bones() -> void:
	var skel := get_skeleton()
	if skel == null or _tail_ids.size() == TAIL_BONE_NAMES.size():
		return
	skel.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS
	_head_id = skel.find_bone(&"head")
	_pelvis_id = skel.find_bone(&"pelvis")
	_spine_id = skel.find_bone(&"spine_03")
	_jaw_id = skel.find_bone(&"jaw")
	_socket_id = skel.find_bone(&"breath_socket")
	_neck_head_ids.resize(NECK_HEAD_BONE_NAMES.size())
	for k: int in NECK_HEAD_BONE_NAMES.size():
		_neck_head_ids[k] = skel.find_bone(NECK_HEAD_BONE_NAMES[k])
	_tail_ids.resize(TAIL_BONE_NAMES.size())
	_seg_lens.resize(TAIL_BONE_NAMES.size())
	_total_len = 0.0
	for i: int in TAIL_BONE_NAMES.size():
		_tail_ids[i] = skel.find_bone(TAIL_BONE_NAMES[i])
	for i: int in TAIL_BONE_NAMES.size() - 1:
		var len_val := 0.95
		if _tail_ids[i] >= 0 and _tail_ids[i + 1] >= 0:
			var a := skel.get_bone_global_rest(_tail_ids[i]).origin
			var b := skel.get_bone_global_rest(_tail_ids[i + 1]).origin
			len_val = maxf(a.distance_to(b), 0.1)
		_seg_lens[i] = len_val
		_total_len += len_val
	_seg_lens[TAIL_BONE_NAMES.size() - 1] = 1.0


func _process_modification_with_delta(delta: float) -> void:
	var skel := get_skeleton()
	if skel == null or _tail_ids.is_empty():
		return
	var dt := clampf(delta if delta > 0.0001 else 1.0 / 60.0, 0.001, 0.05)
	_sim_time += dt
	_mode_age += dt

	if _mode == Mode.IDLE:
		influence = 0.0
		active = false
		return

	var root_idx: int = _tail_ids[0]
	if root_idx < 0:
		return

	if _needs_capture:
		_capture_anim_pose(skel)
		_needs_capture = false

	_record_history(_target_world)

	var skel_inv := skel.global_transform.affine_inverse()
	var skel_up := (skel_inv.basis * Vector3.UP).normalized()
	if skel_up.is_zero_approx():
		skel_up = Vector3.UP

	var root_pose := skel.get_bone_global_pose(root_idx)
	var p0 := root_pose.origin
	var head_pos := skel.get_bone_global_pose(_head_id).origin if _head_id >= 0 else p0 + skel_up * (_total_len * 0.28)
	var pelvis_pos := skel.get_bone_global_pose(_pelvis_id).origin if _pelvis_id >= 0 else p0
	var spine_pos := skel.get_bone_global_pose(_spine_id).origin if _spine_id >= 0 else head_pos
	var skel_fwd := (spine_pos - pelvis_pos).slide(skel_up)
	if skel_fwd.length_squared() < 0.001:
		skel_fwd = (head_pos - p0).slide(skel_up)
	if skel_fwd.length_squared() < 0.001:
		skel_fwd = Vector3.FORWARD
	else:
		skel_fwd = skel_fwd.normalized()

	var n := _tail_ids.size()
	var max_step := deg_to_rad(_max_turn_deg) * dt
	var pelvis_basis := skel.get_bone_global_pose(_pelvis_id).basis if _pelvis_id >= 0 else Basis.IDENTITY

	if _recoil_age >= 0.0:
		_recoil_age += dt
		if _recoil_age >= _recoil_duration:
			_recoil_age = -1.0

	var desired_head_yaw := 0.0
	if _mode == Mode.AIMING:
		_compute_desired_arch_dirs(skel_inv, skel_up, skel_fwd, p0, head_pos)
		var w_sum := 0.0
		for i: int in n:
			var lag_i := float(i) * _joint_lag
			var ramp := clampf((_mode_age - lag_i) / CURL_RAMP_SEC, 0.0, 1.0)
			var smooth_w := ramp * ramp * (3.0 - 2.0 * ramp)
			_joint_weights[i] = maxf(_joint_weights[i], smooth_w)
			w_sum += _joint_weights[i]
			if _mode_age >= lag_i:
				var turn_cap := max_step * (1.35 if i >= 6 else 1.15)
				_joint_dirs[i] = _rotate_toward_dir(_joint_dirs[i], _desired_dirs[i], turn_cap, skel_up)
		_relax_chain_forward(_joint_dirs, MAX_LIVE_BEND_DEG)
		influence = clampf(w_sum / float(n), 0.02, 1.0)

		var tgt_flat := (skel_inv * _target_world - head_pos).slide(skel_up)
		if tgt_flat.length_squared() > 0.04:
			var rel_yaw := skel_fwd.signed_angle_to(tgt_flat.normalized(), skel_up)
			if absf(rel_yaw) <= deg_to_rad(_head_cone_deg):
				var max_h := deg_to_rad(_head_max_yaw_deg)
				desired_head_yaw = clampf(rel_yaw * 0.55, -max_h, max_h)
	else:
		var total_lag := float(n - 1) * _joint_lag
		var per_joint_ret := maxf(_return_duration - total_lag, 0.25)
		var ret_turn := maxf(max_step, deg_to_rad(110.0) * dt / maxf(_return_duration, 0.3))
		var w_sum := 0.0
		for i: int in n:
			var lag_i := float(i) * _joint_lag
			var rest_dir := (pelvis_basis * _idle_pelvis_dirs[i]).normalized()
			if _mode_age >= lag_i:
				_joint_dirs[i] = _rotate_toward_dir(_joint_dirs[i], rest_dir, minf(max_step, ret_turn), skel_up)
				var u := clampf((_mode_age - lag_i) / per_joint_ret, 0.0, 1.0)
				_joint_weights[i] = 1.0 - (u * u * (3.0 - 2.0 * u))
			w_sum += _joint_weights[i]
		_relax_chain_forward(_joint_dirs, MAX_LIVE_BEND_DEG)
		influence = clampf(w_sum / float(n), 0.0, 1.0)
		if influence <= 0.005:
			reset_immediately()
			return

	_cur_head_yaw = move_toward(_cur_head_yaw, desired_head_yaw, deg_to_rad(65.0) * dt)
	_apply_neck_head_look(skel, skel_up)
	_apply_poses_to_skeleton(skel, root_pose, skel_up)


func _compute_desired_arch_dirs(skel_inv: Transform3D, skel_up: Vector3, skel_fwd: Vector3, p0: Vector3, head_pos: Vector3) -> void:
	var n := _tail_ids.size()
	var crown_pt := head_pos + skel_up * (_total_len * _arc_height)
	var skel := get_skeleton()
	if skel != null:
		_crown_world = skel.global_transform * crown_pt
	var latest_tgt := _sample_history(_sim_time)
	var latest_local := skel_inv * latest_tgt
	var latest_flat := (latest_local - crown_pt).slide(skel_up)
	var root_lean := latest_flat.normalized() if latest_flat.length_squared() > 0.001 else skel_fwd
	var t_root := (skel_up * 0.95 - skel_fwd * 0.20 + root_lean * 0.22).normalized()

	# Lần 1: dựng vòm bọ cạp cao vút qua đỉnh rồi vòng các đốt 4..9 xuống mục tiêu.
	var p_sim := p0
	for i: int in n:
		var lag_i := float(i) * _joint_lag
		var sample_world := _sample_history(_sim_time - lag_i)
		var tgt_local := skel_inv * sample_world
		var crown_to_tgt := tgt_local - crown_pt
		var crown_flat := crown_to_tgt.slide(skel_up)
		var aim_flat := crown_flat.normalized() if crown_flat.length_squared() > 0.001 else skel_fwd
		var t_apex := (skel_up * 0.68 + aim_flat * 0.73).normalized()
		var rough_tip := crown_to_tgt.normalized() if crown_to_tgt.length_squared() > 0.001 else aim_flat

		var s := float(i) / float(n - 1)
		var dir_s: Vector3
		if s <= 0.34:
			dir_s = _slerp_dir(t_root, t_apex, s / 0.34)
		else:
			dir_s = _slerp_dir(t_apex, rough_tip, (s - 0.34) / 0.66)
		_desired_dirs[i] = dir_s
		_sim_pts[i] = p_sim
		if i < n - 1:
			p_sim += dir_s * _seg_lens[i]

	# Tinh chỉnh chóp 2 vòng theo tọa độ thực _sim_pts[n - 1] để triệt tiêu sai lệch thị sai.
	var tip_sample := skel_inv * _sample_history(_sim_time - float(n - 1) * _joint_lag)
	var true_to_tip := tip_sample - _sim_pts[n - 1]
	var true_tip_dir := true_to_tip.normalized() if true_to_tip.length_squared() > 0.001 else _desired_dirs[n - 1]
	for k: int in range(4, n):
		var blend := clampf(float(k - 3) / float(n - 4), 0.0, 1.0)
		_desired_dirs[k] = _slerp_dir(_desired_dirs[k], true_tip_dir, blend * blend)
	_relax_chain_forward(_desired_dirs, MAX_DESIRED_BEND_DEG)

	p_sim = p0
	for i: int in n - 1:
		_sim_pts[i] = p_sim
		p_sim += _desired_dirs[i] * _seg_lens[i]
	_sim_pts[n - 1] = p_sim
	true_to_tip = tip_sample - _sim_pts[n - 1]
	true_tip_dir = true_to_tip.normalized() if true_to_tip.length_squared() > 0.001 else _desired_dirs[n - 1]
	for k: int in range(5, n):
		var blend := clampf(float(k - 4) / float(n - 5), 0.0, 1.0)
		_desired_dirs[k] = _slerp_dir(_desired_dirs[k], true_tip_dir, blend)

	_relax_chain_forward(_desired_dirs, MAX_DESIRED_BEND_DEG)
	_desired_dirs[n - 1] = _clamp_bend_from_parent(_desired_dirs[n - 2], true_tip_dir, MAX_DESIRED_BEND_DEG)


func _relax_chain_forward(dirs: Array[Vector3], max_bend_deg: float) -> void:
	var n := dirs.size()
	var max_rad := deg_to_rad(max_bend_deg)
	for i: int in n - 1:
		var a := dirs[i]
		var b := dirs[i + 1]
		var ang := a.angle_to(b)
		if ang > max_rad:
			var frac := clampf((ang - max_rad) / maxf(ang, 0.0001), 0.0, 1.0)
			dirs[i + 1] = _slerp_dir(b, a, frac)


func _rotate_toward_dir(from_dir: Vector3, to_dir: Vector3, max_rad: float, skel_up: Vector3 = Vector3.UP) -> Vector3:
	var a := from_dir.normalized()
	var b := to_dir.normalized()
	if a.is_zero_approx():
		return b
	if b.is_zero_approx():
		return a
	# Khi đảo hướng gần 180°, dẫn vòng qua đỉnh lệch về phía mục tiêu nhưng không kẹt ở cực +skel_up.
	var goal := b
	if a.dot(b) < -0.55:
		var b_flat := b.slide(skel_up)
		var horiz := b_flat.normalized() if b_flat.length_squared() > 0.002 else a.slide(skel_up).normalized()
		if horiz.is_zero_approx():
			horiz = Vector3.FORWARD
		if a.dot(skel_up) < 0.35:
			goal = (horiz * 0.65 + skel_up * 0.76).normalized()
		elif a.dot(b) < -0.94:
			goal = (horiz * 0.85 - skel_up * 0.52).normalized()
	var ang := a.angle_to(goal)
	if ang <= 0.0001:
		return goal
	var step := minf(max_rad, ang)
	return _slerp_dir(a, goal, clampf(step / ang, 0.0, 1.0))


func _clamp_bend_from_parent(parent_dir: Vector3, child_dir: Vector3, max_bend_deg: float) -> Vector3:
	var ang := parent_dir.angle_to(child_dir)
	var max_rad := deg_to_rad(max_bend_deg)
	if ang <= max_rad or ang <= 0.0001:
		return child_dir
	return _slerp_dir(parent_dir, child_dir, max_rad / ang)


func _apply_neck_head_look(skel: Skeleton3D, skel_up: Vector3) -> void:
	if absf(_cur_head_yaw) <= 0.0005 or _neck_head_ids.size() != NECK_HEAD_BONE_NAMES.size():
		_neck_override_active = false
		return
	var k_count := _neck_head_ids.size()
	for k: int in k_count:
		if _neck_head_ids[k] < 0:
			_neck_override_active = false
			return
		_neck_orig_poses[k] = skel.get_bone_global_pose(_neck_head_ids[k])

	var jaw_orig := skel.get_bone_global_pose(_jaw_id) if _jaw_id >= 0 else Transform3D.IDENTITY
	var socket_orig := skel.get_bone_global_pose(_socket_id) if _socket_id >= 0 else Transform3D.IDENTITY

	for k: int in k_count:
		var step_rot := Basis(skel_up, _cur_head_yaw * NECK_HEAD_WEIGHTS[k])
		var base_pose := _neck_orig_poses[k]
		if k > 0:
			var rel := _neck_orig_poses[k - 1].affine_inverse() * _neck_orig_poses[k]
			base_pose = _neck_new_poses[k - 1] * rel
		_neck_new_poses[k] = Transform3D((step_rot * base_pose.basis).orthonormalized(), base_pose.origin)
		skel.set_bone_global_pose(_neck_head_ids[k], _neck_new_poses[k])

	var head_orig := _neck_orig_poses[k_count - 1]
	var head_new := _neck_new_poses[k_count - 1]
	if _jaw_id >= 0:
		_jaw_new_pose = head_new * (head_orig.affine_inverse() * jaw_orig)
		skel.set_bone_global_pose(_jaw_id, _jaw_new_pose)
	if _socket_id >= 0:
		_socket_new_pose = head_new * (head_orig.affine_inverse() * socket_orig)
		skel.set_bone_global_pose(_socket_id, _socket_new_pose)
	_neck_override_active = true


func _apply_poses_to_skeleton(skel: Skeleton3D, root_pose: Transform3D, skel_up: Vector3) -> void:
	var cur_p := root_pose.origin
	var prev_x := root_pose.basis.x.normalized()
	if prev_x.is_zero_approx():
		prev_x = Vector3.RIGHT
	var skel_xform := skel.global_transform
	var skel_basis := skel_xform.basis
	var n := _tail_ids.size()

	# Hiệu ứng giựt lùi 1 nhịp khi bắn Rasenshuriken: bẻ giật về sau nhanh ở 28% đầu rồi hồi êm về dáng ngắm.
	var recoil_k := 0.0
	var recoil_back := Vector3.UP
	if _recoil_age >= 0.0 and _recoil_duration > 0.001:
		var rt := clampf(_recoil_age / _recoil_duration, 0.0, 1.0)
		recoil_k = sin(PI * 0.5 * (rt / 0.28)) if rt < 0.28 else pow(1.0 - (rt - 0.28) / 0.72, 2.0)
		var tip_flat := _joint_dirs[n - 1].slide(skel_up)
		var opp := -tip_flat.normalized() if tip_flat.length_squared() > 0.001 else Vector3.BACK
		recoil_back = (opp * 0.72 + skel_up * 0.69).normalized()

	for i: int in n:
		var idx: int = _tail_ids[i]
		if idx < 0:
			continue
		var tangent := _joint_dirs[i].normalized()
		if tangent.is_zero_approx():
			tangent = skel_up
		if recoil_k > 0.001:
			var frac := float(i) / float(n - 1)
			var weight := 0.22 + 0.78 * (frac * frac)
			var ang := deg_to_rad(_recoil_angle_deg) * recoil_k * weight
			var rot_max := maxf(tangent.angle_to(recoil_back), 0.0001)
			tangent = _slerp_dir(tangent, recoil_back, clampf(ang / rot_max, 0.0, 0.85))
			if i == 0:
				cur_p += recoil_back * (_recoil_pullback * 0.28 * recoil_k)
		var x_ax := tangent.cross(skel_up)
		if x_ax.length_squared() < 0.001:
			x_ax = prev_x
		else:
			x_ax = x_ax.normalized()
		if prev_x.dot(x_ax) < 0.0:
			x_ax = -x_ax
		prev_x = x_ax
		var z_ax := x_ax.cross(tangent).normalized()
		var pose := Transform3D(Basis(x_ax, tangent, z_ax).orthonormalized(), cur_p)
		skel.set_bone_global_pose(idx, pose)
		if i < _tail_bone_poses.size():
			_tail_bone_poses[i] = pose
		_joint_world_pos[i] = skel_xform * cur_p
		_joint_world_dirs[i] = (skel_basis * tangent).normalized()
		if i < n - 1:
			cur_p += tangent * _seg_lens[i]

	_bone_override_valid = true
	_tip_world = _joint_world_pos[n - 1]
	_aim_dir_world = _joint_world_dirs[n - 1]


func _capture_anim_pose(skel: Skeleton3D) -> void:
	var n := _tail_ids.size()
	var pelvis_inv := skel.get_bone_global_pose(_pelvis_id).basis.inverse() if _pelvis_id >= 0 else Basis.IDENTITY
	for i: int in n:
		var idx: int = _tail_ids[i]
		var dir: Vector3
		if i < n - 1 and idx >= 0 and _tail_ids[i + 1] >= 0:
			var a := skel.get_bone_global_pose(idx).origin
			var b := skel.get_bone_global_pose(_tail_ids[i + 1]).origin
			var diff := b - a
			dir = diff.normalized() if diff.length_squared() > 0.0001 else skel.get_bone_global_pose(idx).basis.y.normalized()
		elif idx >= 0:
			dir = _joint_dirs[n - 2] if n >= 2 else skel.get_bone_global_pose(idx).basis.y.normalized()
		else:
			dir = Vector3.BACK
		_joint_dirs[i] = dir
		_idle_pelvis_dirs[i] = (pelvis_inv * dir).normalized()
		_joint_weights[i] = 0.0
		_joint_world_dirs[i] = (skel.global_transform.basis * dir).normalized()


func _slerp_dir(a: Vector3, b: Vector3, t: float) -> Vector3:
	var na := a.normalized()
	var nb := b.normalized()
	var dot := clampf(na.dot(nb), -1.0, 1.0)
	if dot > 0.9995:
		return na.lerp(nb, t).normalized()
	if dot < -0.9995:
		var ortho := na.cross(Vector3.UP)
		if ortho.length_squared() < 0.001:
			ortho = na.cross(Vector3.RIGHT)
		ortho = ortho.normalized()
		return na.rotated(ortho, PI * t).normalized()
	var axis := na.cross(nb).normalized()
	var ang := acos(dot)
	return na.rotated(axis, ang * t).normalized()


func _clear_history(world_pos: Vector3) -> void:
	_hist_head = -1
	_hist_count = 0
	_record_history(world_pos)


func _record_history(world_pos: Vector3) -> void:
	_hist_head = (_hist_head + 1) % RING_CAP
	_hist_pos[_hist_head] = world_pos
	_hist_time[_hist_head] = _sim_time
	_hist_count = mini(_hist_count + 1, RING_CAP)


func _sample_history(sample_t: float) -> Vector3:
	if _hist_count <= 0:
		return _target_world
	if _hist_count == 1 or sample_t >= _hist_time[_hist_head]:
		return _hist_pos[_hist_head]
	var newest := _hist_head
	for step: int in _hist_count - 1:
		var idx_b := (_hist_head - step + RING_CAP) % RING_CAP
		var idx_a := (_hist_head - step - 1 + RING_CAP) % RING_CAP
		var t_a := _hist_time[idx_a]
		var t_b := _hist_time[idx_b]
		if sample_t >= t_a and sample_t <= t_b:
			var span := maxf(float(t_b - t_a), 0.0001)
			var u := clampf(float(sample_t - t_a) / span, 0.0, 1.0)
			return _hist_pos[idx_a].lerp(_hist_pos[idx_b], u)
		newest = idx_a
	return _hist_pos[newest]
