class_name WindBearDeathRig
extends RefCounted
## Dựng và bake animation chết `wind_bear/Collapse` trực tiếp trên 62 xương gốc của WindBear:
## Khắc phục lỗi clip gốc `Bear_Death` bị lơ lửng trên không (+0.4..1.0m) và kéo lệch khớp tay chân.
## Chỉ xoay khớp tự nhiên (giữ nguyên độ dài từng xương) và kẹp sát mặt sàn Y = 0 ở mọi khung hình.

const LIBRARY_NAME := &"wind_bear"
const COLLAPSE_CLIP := &"wind_bear/Collapse"
const IDLE_SOURCE_CLIP := &"Bear_Idle"
const COLLAPSE_LEN: float = 1.85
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
	var clip := builder._bake_collapse(skeleton, track_prefix, rig_to_skel, idle_rig, bones)
	clip.loop_mode = Animation.LOOP_NONE

	var lib := animator.get_animation_library(LIBRARY_NAME) if animator.has_animation_library(LIBRARY_NAME) else AnimationLibrary.new()
	if not animator.has_animation_library(LIBRARY_NAME):
		animator.add_animation_library(LIBRARY_NAME, lib)
	if lib.has_animation(&"Collapse"):
		lib.remove_animation(&"Collapse")
	lib.add_animation(&"Collapse", clip)
	return animator.has_animation(COLLAPSE_CLIP)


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


func _bake_collapse(
	skeleton: Skeleton3D,
	track_prefix: String,
	rig_to_skel: Transform3D,
	idle_rig: Array[Transform3D],
	bones: Dictionary[StringName, int]
) -> Animation:
	var animation := Animation.new()
	animation.length = COLLAPSE_LEN
	animation.step = 1.0 / SAMPLE_RATE
	var count := skeleton.get_bone_count()
	var root_idx: int = bones.get(&"Root_M", -1)

	for bone: int in count:
		var path := NodePath(track_prefix + ":" + String(skeleton.get_bone_name(bone)))
		for type: Animation.TrackType in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
			var track := animation.add_track(type)
			animation.track_set_path(track, path)

	var steps := maxi(1, ceili(COLLAPSE_LEN * SAMPLE_RATE))
	for frame: int in steps + 1:
		var u := float(frame) / float(steps)
		var poses := _collapse_pose_at(skeleton, idle_rig, bones, u)
		for bone: int in count:
			var parent := skeleton.get_bone_parent(bone)
			var local: Transform3D
			if parent < 0 or bone == root_idx:
				local = rig_to_skel * poses[bone]
			else:
				local = poses[parent].affine_inverse() * poses[bone]
			animation.position_track_insert_key(bone * 3, u * COLLAPSE_LEN, local.origin)
			animation.rotation_track_insert_key(bone * 3 + 1, u * COLLAPSE_LEN, local.basis.get_rotation_quaternion())
			animation.scale_track_insert_key(bone * 3 + 2, u * COLLAPSE_LEN, local.basis.get_scale())
	return animation


func _collapse_pose_at(
	skeleton: Skeleton3D,
	idle_rig: Array[Transform3D],
	bones: Dictionary[StringName, int],
	u: float
) -> Array[Transform3D]:
	# 3 nhịp rõ ràng với trọng lượng boss khổng lồ:
	# - 0.00..0.24: Giật lùi loạng choạng, ngẩng đầu rống hắt
	# - 0.24..0.74: Khuỵu 4 chân choãi ngang & đổ sụp toàn thân nặng nề nằm nghiêng sát mặt sàn
	# - 0.74..1.00: Đầu & 4 chi đập nhẹ chạm đất, thả lỏng hoàn toàn nằm yên trên sàn Y = 0
	var stagger_u := sin(clampf(u / 0.26, 0.0, 1.0) * PI)
	var drop_u := smoothstep(0.14, 0.74, u)
	var front_fall_u := smoothstep(0.22, 0.78, u)
	var settle_u := smoothstep(0.70, 0.96, u)
	var thud := sin(clampf((u - 0.70) / 0.16, 0.0, 1.0) * PI) * 0.04 if (u >= 0.70 and u <= 0.86) else 0.0

	var pose: Array[Transform3D] = idle_rig.duplicate()
	var root_idx: int = bones.get(&"Root_M", -1)

	# Đặt tư thế cổ/đầu & 4 chi KHI THÂN CÒN THẲNG ĐỨNG (trục +X trái, +Y lên, +Z trước trực quan 100%),
	# sau cùng mới xoay nghiêng Root_M đổ sụp xuống sàn để tay chân không bao giờ vểnh ngược lên trời!

	# 1. Cột sống, cổ & đầu: lúc đầu ngẩng rống nhẹ -> hạ gục đầu chạm êm xuống sàn:
	_rotate_branch(skeleton, pose, bones.get(&"Spine1_M", -1), Basis.from_euler(Vector3(-stagger_u * 0.06 + front_fall_u * 0.06, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Spine2_M", -1), Basis.from_euler(Vector3(-stagger_u * 0.06 + front_fall_u * 0.08, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Chest_M", -1), Basis.from_euler(Vector3(front_fall_u * 0.06, -drop_u * 0.05, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Neck_M", -1), Basis.from_euler(Vector3(-stagger_u * 0.18 + front_fall_u * 0.14, drop_u * 0.16, -drop_u * 0.16)))
	_rotate_branch(skeleton, pose, bones.get(&"Head_M", -1), Basis.from_euler(Vector3(-stagger_u * 0.14 + front_fall_u * 0.10, drop_u * 0.16, -drop_u * 0.14)))
	_rotate_branch(skeleton, pose, bones.get(&"Jaw_M", -1), Basis.from_euler(Vector3(stagger_u * 0.24 + settle_u * 0.10, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Ear_L", -1), Basis.from_euler(Vector3(settle_u * 0.18, 0.0, settle_u * 0.22)))
	_rotate_branch(skeleton, pose, bones.get(&"Ear_R", -1), Basis.from_euler(Vector3(settle_u * 0.18, 0.0, -settle_u * 0.18)))
	_rotate_branch(skeleton, pose, bones.get(&"Tail0_M", -1), Basis.from_euler(Vector3(-drop_u * 0.25, 0.0, 0.0)))

	# 2. Hai chân sau: khép gọn về trước (-X/-Z), gối gập tự nhiên đặt sát sàn (roll âm -Z ép vào phía bụng/sàn):
	_rotate_branch(skeleton, pose, bones.get(&"Hip_L", -1), Basis.from_euler(Vector3(-drop_u * 0.85, -drop_u * 0.12, -drop_u * 0.36)))
	_rotate_branch(skeleton, pose, bones.get(&"Knee_L", -1), Basis.from_euler(Vector3(drop_u * 1.15, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Ankle_L", -1), Basis.from_euler(Vector3(-drop_u * 0.22, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Toes1_L", -1), Basis.from_euler(Vector3(drop_u * 0.10, 0.0, 0.0)))

	_rotate_branch(skeleton, pose, bones.get(&"Hip_R", -1), Basis.from_euler(Vector3(-drop_u * 1.05, drop_u * 0.18, drop_u * 0.26)))
	_rotate_branch(skeleton, pose, bones.get(&"Knee_R", -1), Basis.from_euler(Vector3(drop_u * 1.10, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Ankle_R", -1), Basis.from_euler(Vector3(-drop_u * 0.18, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Toes1_R", -1), Basis.from_euler(Vector3(drop_u * 0.10, 0.0, 0.0)))

	# 3. Hai chân trước: đưa về trước (+Z) & hạ khuỷu gập tự nhiên đặt 2 bàn tay xuống sàn (roll âm ở tay trái ép sát xuống mặt sàn):
	_rotate_branch(skeleton, pose, bones.get(&"Scapula_L", -1), Basis.from_euler(Vector3(0.0, 0.0, -front_fall_u * 0.10)))
	_rotate_branch(skeleton, pose, bones.get(&"Shoulder_L", -1), Basis.from_euler(Vector3(-front_fall_u * 0.92, -front_fall_u * 0.15, -front_fall_u * 0.34)))
	_rotate_branch(skeleton, pose, bones.get(&"Elbow_L", -1), Basis.from_euler(Vector3(front_fall_u * 0.58, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Wrist_L", -1), Basis.from_euler(Vector3(front_fall_u * 0.18, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Fingers1_L", -1), Basis.from_euler(Vector3(front_fall_u * 0.14, 0.0, 0.0)))

	_rotate_branch(skeleton, pose, bones.get(&"Scapula_R", -1), Basis.from_euler(Vector3(0.0, 0.0, front_fall_u * 0.08)))
	_rotate_branch(skeleton, pose, bones.get(&"Shoulder_R", -1), Basis.from_euler(Vector3(-front_fall_u * 1.18, front_fall_u * 0.22, drop_u * 0.16)))
	_rotate_branch(skeleton, pose, bones.get(&"Elbow_R", -1), Basis.from_euler(Vector3(front_fall_u * 0.48, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Wrist_R", -1), Basis.from_euler(Vector3(front_fall_u * 0.22, 0.0, 0.0)))
	_rotate_branch(skeleton, pose, bones.get(&"Fingers1_R", -1), Basis.from_euler(Vector3(front_fall_u * 0.14, 0.0, 0.0)))

	# 4. Cuối cùng mới nghiêng Root_M đổ sụp ~42° sang sườn phải & hạ trọng tâm chạm đất:
	var root_pitch := -stagger_u * 0.14
	var root_roll := drop_u * 0.64 + settle_u * 0.10
	var root_yaw := stagger_u * 0.05 - drop_u * 0.10
	_rotate_branch(skeleton, pose, root_idx, Basis.from_euler(Vector3(root_pitch, root_yaw, root_roll)))

	if root_idx >= 0:
		var root_drop := drop_u * 1.45 + settle_u * 0.20 - thud
		_shift_all(skeleton, pose, root_idx, Vector3(0.0, -root_drop, -drop_u * 0.15))
	_clamp_floor(skeleton, pose, bones, lerpf(0.02, 0.06, settle_u))
	return pose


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


func _is_bone_in_branch(skeleton: Skeleton3D, bone: int, root_bone: int) -> bool:
	var cur := bone
	while cur >= 0:
		if cur == root_bone:
			return true
		cur = skeleton.get_bone_parent(cur)
	return false
