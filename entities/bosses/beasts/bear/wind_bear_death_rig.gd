class_name WindBearDeathRig
extends RefCounted
## Dựng và bake bộ animation chuẩn trực tiếp trên 62 xương gốc của WindBear:
## - `wind_bear/Collapse`: sập bụng nằm úp nặng nề sát mặt sàn Y = 0 (thay pose nghiêng dở dang cũ và clip gốc bị lơ lửng).
## - `wind_bear/Run`: dáng chạy 4 chân đại thú đầm nặng, chân nhấc thấp tự nhiên (thay clip gốc vung chân cao 2m).
## - `wind_bear/Walk`: dáng bước đi trầm hùng, lắc vai nhẹ có trọng lượng.

const LIBRARY_NAME := &"wind_bear"
const COLLAPSE_CLIP := &"wind_bear/Collapse"
const RUN_CLIP := &"wind_bear/Run"
const WALK_CLIP := &"wind_bear/Walk"
const IDLE_SOURCE_CLIP := &"Bear_Idle"
const COLLAPSE_LEN: float = 1.75
const RUN_LEN: float = 0.78
const WALK_LEN: float = 1.32
const SAMPLE_RATE: float = 30.0


static func install(rig_root: Node3D, animator: AnimationPlayer) -> bool:
	if rig_root == null or animator == null:
		return false
	var skeleton := rig_root.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return false
	var anim_root := animator.get_node_or_null(animator.root_node)
	if anim_root == null:
		return false

	var track_prefix := String(anim_root.get_path_to(skeleton))
	var skel_to_rig := _compute_relative_transform(rig_root, skeleton)
	var rig_to_skel := skel_to_rig.affine_inverse()

	var idle_rig := _sample_idle_rig_poses(skeleton, animator, skel_to_rig)
	if idle_rig.is_empty():
		return false

	var bones := _cache_bone_indices(skeleton)
	var builder := WindBearDeathRig.new()

	var lib := animator.get_animation_library(LIBRARY_NAME) if animator.has_animation_library(LIBRARY_NAME) else AnimationLibrary.new()
	if not animator.has_animation_library(LIBRARY_NAME):
		animator.add_animation_library(LIBRARY_NAME, lib)

	var collapse := builder._bake_clip(skeleton, track_prefix, rig_to_skel, idle_rig, bones, COLLAPSE_LEN, 0)
	collapse.loop_mode = Animation.LOOP_NONE
	_put_clip(lib, &"Collapse", collapse)

	var run_clip := builder._bake_clip(skeleton, track_prefix, rig_to_skel, idle_rig, bones, RUN_LEN, 1)
	run_clip.loop_mode = Animation.LOOP_LINEAR
	_put_clip(lib, &"Run", run_clip)

	var walk_clip := builder._bake_clip(skeleton, track_prefix, rig_to_skel, idle_rig, bones, WALK_LEN, 2)
	walk_clip.loop_mode = Animation.LOOP_LINEAR
	_put_clip(lib, &"Walk", walk_clip)

	return animator.has_animation(COLLAPSE_CLIP) and animator.has_animation(RUN_CLIP)


static func _put_clip(lib: AnimationLibrary, clip_name: StringName, clip: Animation) -> void:
	if lib.has_animation(clip_name):
		lib.remove_animation(clip_name)
	lib.add_animation(clip_name, clip)


static func _compute_relative_transform(ancestor: Node3D, descendant: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = descendant
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


static func _sample_idle_rig_poses(skeleton: Skeleton3D, animator: AnimationPlayer, skel_to_rig: Transform3D) -> Array[Transform3D]:
	if animator.has_animation(IDLE_SOURCE_CLIP):
		animator.play(IDLE_SOURCE_CLIP, 0.0)
		animator.advance(0.0)
		animator.seek(0.0, true)
	skeleton.force_update_all_bone_transforms()
	var poses: Array[Transform3D] = []
	for bone: int in skeleton.get_bone_count():
		poses.append(skel_to_rig * skeleton.get_bone_global_pose(bone))
	return poses


static func _cache_bone_indices(skeleton: Skeleton3D) -> Dictionary[StringName, int]:
	var names: Array[StringName] = [
		&"Root_M", &"Spine1_M", &"Spine2_M", &"Chest_M", &"Neck_M", &"Head_M", &"HeadEnd_M", &"Jaw_M", &"JawEnd_M",
		&"Ear_L", &"Ear_R", &"Tail0_M", &"Tail1_M",
		&"Scapula_L", &"Shoulder_L", &"Elbow_L", &"Wrist_L", &"Fingers1_L", &"MiddleFinger2_L",
		&"Scapula_R", &"Shoulder_R", &"Elbow_R", &"Wrist_R", &"Fingers1_R", &"MiddleFinger2_R",
		&"Hip_L", &"Knee_L", &"Ankle_L", &"Toes1_L", &"MiddleToe2_L",
		&"Hip_R", &"Knee_R", &"Ankle_R", &"Toes1_R", &"MiddleToe2_R",
	]
	var map: Dictionary[StringName, int] = {}
	for n: StringName in names:
		map[n] = skeleton.find_bone(n)
	return map


func _bake_clip(
	skeleton: Skeleton3D,
	track_prefix: String,
	rig_to_skel: Transform3D,
	idle_rig: Array[Transform3D],
	bones: Dictionary[StringName, int],
	duration: float,
	mode: int
) -> Animation:
	var animation := Animation.new()
	animation.length = duration
	animation.step = 1.0 / SAMPLE_RATE
	var count := skeleton.get_bone_count()
	var root_idx: int = bones.get(&"Root_M", -1)

	for bone: int in count:
		var path := NodePath(track_prefix + ":" + String(skeleton.get_bone_name(bone)))
		for type: Animation.TrackType in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			var track := animation.add_track(type)
			animation.track_set_path(track, path)

	var steps := maxi(1, ceili(duration * SAMPLE_RATE))
	for frame: int in steps + 1:
		var u := float(frame) / float(steps)
		var poses: Array[Transform3D]
		if mode == 0:
			poses = _collapse_pose_at(skeleton, idle_rig, bones, u)
		elif mode == 1:
			poses = _locomotion_pose_at(skeleton, idle_rig, bones, u, true)
		else:
			poses = _locomotion_pose_at(skeleton, idle_rig, bones, u, false)
		for bone: int in count:
			var parent := skeleton.get_bone_parent(bone)
			var local: Transform3D
			if parent < 0 or bone == root_idx:
				local = rig_to_skel * poses[bone]
			else:
				local = poses[parent].affine_inverse() * poses[bone]
			animation.position_track_insert_key(bone * 3, u * duration, local.origin)
			animation.rotation_track_insert_key(bone * 3 + 1, u * duration, local.basis.get_rotation_quaternion())
			animation.scale_track_insert_key(bone * 3 + 2, u * duration, local.basis.get_scale())
	return animation


## Dáng chết mới: gấu sập bụng nằm úp nặng nề sát mặt sàn Y = 0 (4 trống bát quái vẫn nổi đẹp trên lưng).
func _collapse_pose_at(
	skeleton: Skeleton3D,
	idle_rig: Array[Transform3D],
	bones: Dictionary[StringName, int],
	u: float
) -> Array[Transform3D]:
	# 0.00..0.22: Giật lùi rống nghẹn, mở hàm.
	# 0.22..0.72: Khuỵu 2 chân trước -> sụp toàn bộ thân & bụng phẳng xuống sát sàn.
	# 0.72..1.00: Nảy đập nặng nhẹ rồi nằm úp thả lỏng hoàn toàn trên sàn Y = 0.
	var stagger_u := sin(clampf(u / 0.24, 0.0, 1.0) * PI)
	var kneel_u := smoothstep(0.14, 0.56, u)
	var drop_u := smoothstep(0.24, 0.74, u)
	var settle_u := smoothstep(0.70, 0.96, u)
	var thud := sin(clampf((u - 0.70) / 0.16, 0.0, 1.0) * PI) * 0.035 if (u >= 0.70 and u <= 0.86) else 0.0

	var pose: Array[Transform3D] = idle_rig.duplicate()
	var root_idx: int = bones.get(&"Root_M", -1)

	# 1. Thân & đầu: duỗi phẳng nằm úp, đầu nghỉ ngang giữa 2 tay trước (không chúi cắm cằm chống thân lên trời).
	_rotate_branch(skeleton, pose, bones.get(&"Spine1_M", -1), Basis.from_euler(Vector3(-stagger_u * 0.05 + drop_u * 0.02, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Spine2_M", -1), Basis.from_euler(Vector3(-stagger_u * 0.05 + drop_u * 0.02, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Chest_M", -1), Basis.from_euler(Vector3(-drop_u * 0.03, drop_u * 0.04, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Neck_M", -1), Basis.from_euler(Vector3(-stagger_u * 0.16 + drop_u * 0.03, drop_u * 0.14, -drop_u * 0.06)))
	_rotate_branch(skeleton, pose, bones.get(&"Head_M", -1), Basis.from_euler(Vector3(-stagger_u * 0.14 - drop_u * 0.12, drop_u * 0.18, -drop_u * 0.10)))
	_rotate_branch(skeleton, pose, bones.get(&"Jaw_M", -1), Basis.from_euler(Vector3(stagger_u * 0.22 + settle_u * 0.04, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Ear_L", -1), Basis.from_euler(Vector3(settle_u * 0.12, 0.0, settle_u * 0.22)))
	_rotate_branch(skeleton, pose, bones.get(&"Ear_R", -1), Basis.from_euler(Vector3(settle_u * 0.12, 0.0, -settle_u * 0.22)))
	# Tail0_M nằm phía -Z nên góc X âm mới rũ đuôi xuống sàn.
	_rotate_branch(skeleton, pose, bones.get(&"Tail0_M", -1), Basis.from_euler(Vector3(-drop_u * 0.45, 0.0, 0.0)))

	# 2. Hai chân trước: vươn ngang về trước (+Z) và xoay bù Wrist để bàn tay áp phẳng xuống sàn thay vì dựng ngược lên trời.
	_rotate_branch(skeleton, pose, bones.get(&"Scapula_L", -1), Basis.from_euler(Vector3(0.0, 0.0, -kneel_u * 0.10)))
	_rotate_branch(skeleton, pose, bones.get(&"Shoulder_L", -1), Basis.from_euler(Vector3(-kneel_u * 0.80 - drop_u * 0.62, drop_u * 0.22, -drop_u * 0.34)))
	_rotate_branch(skeleton, pose, bones.get(&"Elbow_L", -1), Basis.from_euler(Vector3(-drop_u * 0.08, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Wrist_L", -1), Basis.from_euler(Vector3(kneel_u * 0.80 + drop_u * 0.62, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Fingers1_L", -1), Basis.from_euler(Vector3(drop_u * 0.08, 0.0, 0.0)))

	_rotate_branch(skeleton, pose, bones.get(&"Scapula_R", -1), Basis.from_euler(Vector3(0.0, 0.0, kneel_u * 0.10)))
	_rotate_branch(skeleton, pose, bones.get(&"Shoulder_R", -1), Basis.from_euler(Vector3(-kneel_u * 0.78 - drop_u * 0.60, -drop_u * 0.26, drop_u * 0.36)))
	_rotate_branch(skeleton, pose, bones.get(&"Elbow_R", -1), Basis.from_euler(Vector3(-drop_u * 0.06, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Wrist_R", -1), Basis.from_euler(Vector3(kneel_u * 0.78 + drop_u * 0.60, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Fingers1_R", -1), Basis.from_euler(Vector3(drop_u * 0.06, 0.0, 0.0)))

	# 3. Hai chân sau: duỗi ngang về sau (-Z) và xoay bù Ankle để bàn chân sau không chĩa thẳng xuống đất chống mông lên.
	_rotate_branch(skeleton, pose, bones.get(&"Hip_L", -1), Basis.from_euler(Vector3(drop_u * 1.44, -drop_u * 0.18, -drop_u * 0.36)))
	_rotate_branch(skeleton, pose, bones.get(&"Knee_L", -1), Basis.from_euler(Vector3(drop_u * 0.06, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Ankle_L", -1), Basis.from_euler(Vector3(-drop_u * 1.42, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Toes1_L", -1), Basis.from_euler(Vector3(-drop_u * 0.08, 0.0, 0.0)))

	_rotate_branch(skeleton, pose, bones.get(&"Hip_R", -1), Basis.from_euler(Vector3(drop_u * 1.46, drop_u * 0.20, drop_u * 0.34)))
	_rotate_branch(skeleton, pose, bones.get(&"Knee_R", -1), Basis.from_euler(Vector3(drop_u * 0.06, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Ankle_R", -1), Basis.from_euler(Vector3(-drop_u * 1.44, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Toes1_R", -1), Basis.from_euler(Vector3(-drop_u * 0.08, 0.0, 0.0)))

	# 4. Nghiêng rất nhẹ cho tự nhiên (KHÔNG lật nghiêng 42° kiểu cũ) và sập sát sàn Y = 0.
	var root_pitch := -stagger_u * 0.06 + drop_u * 0.01
	var root_roll := drop_u * 0.05
	var root_yaw := -drop_u * 0.04
	_rotate_branch(skeleton, pose, root_idx, Basis.from_euler(Vector3(root_pitch, root_yaw, root_roll)))

	if root_idx >= 0:
		var root_drop := drop_u * 1.55 + settle_u * 0.15 - thud
		_shift_all(skeleton, pose, root_idx, Vector3(0.0, -root_drop, -drop_u * 0.12))
	_clamp_floor(skeleton, pose, bones, 0.10)
	return pose


## Dáng chạy/bước đi 4 chân đầm nặng cho gấu lớn: bàn chân nhấc thấp tự nhiên (0.20..0.42m), thân lướt vững vàng.
func _locomotion_pose_at(
	skeleton: Skeleton3D,
	idle_rig: Array[Transform3D],
	bones: Dictionary[StringName, int],
	u: float,
	is_run: bool
) -> Array[Transform3D]:
	var pose: Array[Transform3D] = idle_rig.duplicate()
	var root_idx: int = bones.get(&"Root_M", -1)
	var phase := u * TAU

	var stride_front: float = 0.36 if is_run else 0.22
	var stride_back: float = 0.34 if is_run else 0.20
	var lift_front: float = 0.38 if is_run else 0.22
	var lift_back: float = 0.32 if is_run else 0.20
	var bob_amp: float = 0.075 if is_run else 0.04
	var base_drop: float = 0.12 if is_run else 0.04
	var body_roll_amp: float = 0.038 if is_run else 0.025
	var head_dip: float = 0.12 if is_run else 0.04

	# Run dùng diagonal trot nhanh đầm chắc; Walk dùng 4 nhịp chậm tự nhiên.
	var p_fl: float = phase
	var p_br: float = phase + (0.18 if is_run else TAU * 0.25)
	var p_fr: float = phase + PI
	var p_bl: float = phase + (PI + 0.18 if is_run else TAU * 0.75)

	var bob := -absf(sin(phase)) * bob_amp + bob_amp * 0.45
	var sway_roll := sin(phase) * body_roll_amp
	var spine_pitch := sin(phase * 2.0) * (0.045 if is_run else 0.02)

	_rotate_branch(skeleton, pose, bones.get(&"Spine1_M", -1), Basis.from_euler(Vector3(spine_pitch, sin(phase) * 0.04, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Spine2_M", -1), Basis.from_euler(Vector3(-spine_pitch * 0.6, sin(phase) * 0.035, -sway_roll * 0.5)))
	_rotate_branch(skeleton, pose, bones.get(&"Chest_M", -1), Basis.from_euler(Vector3(0.03 if is_run else 0.0, -sin(phase) * 0.05, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Neck_M", -1), Basis.from_euler(Vector3(head_dip + sin(phase * 2.0) * 0.03, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Head_M", -1), Basis.from_euler(Vector3(-head_dip * 0.55 + cos(phase * 2.0) * 0.025, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Tail0_M", -1), Basis.from_euler(Vector3(0.08 * sin(phase * 2.0), 0.10 * sin(phase), 0.0)))
	if is_run:
		_rotate_branch(skeleton, pose, bones.get(&"Jaw_M", -1), Basis.from_euler(Vector3(0.10 + 0.04 * sin(phase * 2.0), 0.0, 0.0)))

	# Chân trước (Shoulder âm = vươn về trước; Elbow dương = gập nhẹ khi nhấc chân).
	_apply_front_leg(skeleton, pose, bones, &"L", p_fl, stride_front, lift_front)
	_apply_front_leg(skeleton, pose, bones, &"R", p_fr, stride_front, lift_front)

	# Chân sau (Hip âm = vươn về trước; Knee dương = gập nhẹ khi nhấc chân).
	_apply_back_leg(skeleton, pose, bones, &"L", p_bl, stride_back, lift_back)
	_apply_back_leg(skeleton, pose, bones, &"R", p_br, stride_back, lift_back)

	if root_idx >= 0:
		_rotate_branch(skeleton, pose, root_idx, Basis.from_euler(Vector3(0.03 if is_run else 0.0, 0.0, sway_roll)))
		_shift_all(skeleton, pose, root_idx, Vector3(0.0, -base_drop + bob, 0.0))

	_clamp_feet_floor(skeleton, pose, bones, 0.0)
	return pose


func _apply_front_leg(
	skeleton: Skeleton3D,
	pose: Array[Transform3D],
	bones: Dictionary[StringName, int],
	side: StringName,
	ang: float,
	stride: float,
	lift: float
) -> void:
	var swing := sin(ang)
	var lift_u := maxf(cos(ang), 0.0)
	_rotate_branch(skeleton, pose, bones.get(StringName("Shoulder_" + String(side)), -1),
		Basis.from_euler(Vector3(-swing * stride, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(StringName("Elbow_" + String(side)), -1),
		Basis.from_euler(Vector3(lift_u * lift, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(StringName("Wrist_" + String(side)), -1),
		Basis.from_euler(Vector3(-lift_u * lift * 0.45 + swing * 0.14, 0.0, 0.0)))


func _apply_back_leg(
	skeleton: Skeleton3D,
	pose: Array[Transform3D],
	bones: Dictionary[StringName, int],
	side: StringName,
	ang: float,
	stride: float,
	lift: float
) -> void:
	var swing := sin(ang)
	var lift_u := maxf(cos(ang), 0.0)
	_rotate_branch(skeleton, pose, bones.get(StringName("Hip_" + String(side)), -1),
		Basis.from_euler(Vector3(-swing * stride, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(StringName("Knee_" + String(side)), -1),
		Basis.from_euler(Vector3(lift_u * lift, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(StringName("Ankle_" + String(side)), -1),
		Basis.from_euler(Vector3(-lift_u * lift * 0.50 + swing * 0.12, 0.0, 0.0)))


func _rotate_branch(skeleton: Skeleton3D, poses: Array[Transform3D], start: int, rot: Basis) -> void:
	if start < 0:
		return
	var pivot := poses[start].origin
	var count := poses.size()
	for bone: int in count:
		if not _is_bone_in_branch(skeleton, bone, start):
			continue
		var xf := poses[bone]
		xf.origin = pivot + rot * (xf.origin - pivot)
		xf.basis = rot * xf.basis
		poses[bone] = xf


func _shift_all(skeleton: Skeleton3D, poses: Array[Transform3D], root_idx: int, offset: Vector3) -> void:
	for bone: int in poses.size():
		if _is_bone_in_branch(skeleton, bone, root_idx):
			poses[bone].origin += offset


func _clamp_floor(skeleton: Skeleton3D, poses: Array[Transform3D], bones: Dictionary[StringName, int], min_target_y: float) -> void:
	var min_y := INF
	var check_names: Array[StringName] = [
		&"MiddleFinger2_L", &"MiddleFinger2_R", &"Fingers1_L", &"Fingers1_R", &"Wrist_L", &"Wrist_R",
		&"MiddleToe2_L", &"MiddleToe2_R", &"Toes1_L", &"Toes1_R", &"Ankle_L", &"Ankle_R",
		&"Elbow_L", &"Elbow_R", &"Knee_L", &"Knee_R",
		&"Chest_M", &"Head_M", &"HeadEnd_M", &"Jaw_M", &"JawEnd_M", &"Root_M",
	]
	for n: StringName in check_names:
		var idx: int = bones.get(n, -1)
		if idx >= 0:
			min_y = minf(min_y, poses[idx].origin.y)
	var root_idx: int = bones.get(&"Root_M", -1)
	if min_y < INF and root_idx >= 0:
		_shift_all(skeleton, poses, root_idx, Vector3(0.0, min_target_y - min_y, 0.0))


func _clamp_feet_floor(skeleton: Skeleton3D, poses: Array[Transform3D], bones: Dictionary[StringName, int], min_target_y: float) -> void:
	var min_y := INF
	var foot_names: Array[StringName] = [
		&"MiddleFinger2_L", &"MiddleFinger2_R", &"Fingers1_L", &"Fingers1_R", &"Wrist_L", &"Wrist_R",
		&"MiddleToe2_L", &"MiddleToe2_R", &"Toes1_L", &"Toes1_R", &"Ankle_L", &"Ankle_R",
	]
	for n: StringName in foot_names:
		var idx: int = bones.get(n, -1)
		if idx >= 0:
			min_y = minf(min_y, poses[idx].origin.y)
	var root_idx: int = bones.get(&"Root_M", -1)
	if min_y < INF and root_idx >= 0:
		_shift_all(skeleton, poses, root_idx, Vector3(0.0, min_target_y - min_y, 0.0))


func _is_bone_in_branch(skeleton: Skeleton3D, bone: int, root_bone: int) -> bool:
	var cur := bone
	while cur >= 0:
		if cur == root_bone:
			return true
		cur = skeleton.get_bone_parent(cur)
	return false
