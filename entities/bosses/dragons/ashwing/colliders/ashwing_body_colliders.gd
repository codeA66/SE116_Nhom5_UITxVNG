class_name AshwingBodyColliders
extends Node3D
## Đồng bộ 10 vùng va chạm vật lý (player_blocker) và hurtbox ôm sát thân, cổ, đầu, cánh và gốc đuôi theo Skeleton3D.
## Đuôi giữa/chóp không gắn collider để người chơi không bị vướng khi né chiêu; hỗ trợ kiểm tra điểm nằm trong hitbox thân.

## Đỉnh xương chậu cao hơn chân boss từng này mét thì coi là đang bay cao.
const AIRBORNE_PELVIS_HEIGHT: float = 2.8
## Ngưỡng thay đổi độ dài trước khi cập nhật CapsuleShape3D để tránh Jolt dựng lại shape mỗi frame.
const HEIGHT_EPSILON: float = 0.02
## Layer vật lý layer_9 "player_blocker" trong Project Settings (chặn Player nhưng miễn nhiễm với chính boss).
const PLAYER_BLOCKER_LAYER: int = 256


class ColliderSegment:
	var start_bone: int = -1
	var end_bone: int = -1
	var radius: float = 0.35
	var extend_end: float = 0.0
	var blocker_col: CollisionShape3D
	var blocker_shape: CapsuleShape3D
	var hurt_col: CollisionShape3D
	var hurt_shape: CapsuleShape3D
	var use_shared_torso_hurtbox: bool = false
	var world_a: Vector3 = Vector3.ZERO
	var world_b: Vector3 = Vector3.ZERO


var _boss: AshwingDrake
var _skeleton: Skeleton3D
var _root_shape: CollisionShape3D
var _hurtbox: HurtboxComponent
var _hurt_torso_shape: CollisionShape3D
var _blocker: AnimatableBody3D
var _pelvis_bone: int = -1
var _segments: Array[ColliderSegment] = []
var _active: bool = false
var _statue_locked: bool = false


func setup(owner_boss: AshwingDrake) -> void:
	_boss = owner_boss
	_skeleton = owner_boss.model.find_child("Skeleton3D", true, false) as Skeleton3D
	_root_shape = owner_boss.get_node_or_null("CollisionShape3D") as CollisionShape3D
	_hurtbox = owner_boss.hurtbox
	if _hurtbox != null:
		_hurt_torso_shape = _hurtbox.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if _skeleton == null:
		push_error("AshwingBodyColliders: không tìm thấy Skeleton3D trên %s" % owner_boss.name)
		set_physics_process(false)
		return

	_pelvis_bone = _skeleton.find_bone(&"pelvis")
	_blocker = AnimatableBody3D.new()
	_blocker.name = &"BodyBlocker"
	_blocker.sync_to_physics = false
	_blocker.collision_layer = PLAYER_BLOCKER_LAYER
	_blocker.collision_mask = 0
	add_child(_blocker)
	owner_boss.add_collision_exception_with(_blocker)

	_segments.clear()
	_add_segment(&"pelvis", &"spine_03", 0.72, 0.0, true)
	_add_segment(&"spine_03", &"neck_05", 0.40, 0.0, false)
	_add_segment(&"neck_05", &"head", 0.44, 0.55, false)
	_add_segment(&"thigh_L", &"foot_L", 0.36, 0.0, false)
	_add_segment(&"thigh_R", &"foot_R", 0.36, 0.0, false)
	_add_segment(&"upperarm_L", &"hand_L", 0.38, 0.0, false)
	_add_segment(&"upperarm_R", &"hand_R", 0.38, 0.0, false)
	_add_segment(&"hand_L", &"finger_01_L", 0.32, 0.0, false)
	_add_segment(&"hand_R", &"finger_01_R", 0.32, 0.0, false)
	# Chỉ giữ một đoạn ngắn ở gốc đuôi, bỏ collider toàn bộ thân và chóp đuôi để né chiêu mượt.
	_add_segment(&"tail_01", &"tail_02", 0.34, 0.0, false)

	_active = true
	_statue_locked = false
	set_physics_process(true)
	_sync_colliders()


func enter_statue_mode() -> void:
	if not is_instance_valid(_skeleton):
		return
	_statue_locked = true
	_sync_colliders()
	if _root_shape != null:
		_root_shape.disabled = false
	for seg: ColliderSegment in _segments:
		if is_instance_valid(seg.blocker_col):
			seg.blocker_col.disabled = false
		if is_instance_valid(seg.hurt_col):
			seg.hurt_col.set_deferred(&"disabled", true)
	_active = false
	set_physics_process(false)


func restore_live_mode() -> void:
	_statue_locked = false
	if _root_shape != null:
		_root_shape.disabled = false
	for seg: ColliderSegment in _segments:
		if is_instance_valid(seg.blocker_col):
			seg.blocker_col.disabled = false
		if is_instance_valid(seg.hurt_col):
			seg.hurt_col.disabled = false
	_active = true
	set_physics_process(true)
	if is_instance_valid(_skeleton):
		_sync_colliders()


func _physics_process(_delta: float) -> void:
	if not _active or not is_instance_valid(_boss) or not is_instance_valid(_skeleton):
		set_physics_process(false)
		return
	_sync_colliders()


func _add_segment(start_name: StringName, end_name: StringName, radius: float, extend_end: float, use_torso_hurtbox: bool) -> void:
	var s_idx: int = _skeleton.find_bone(start_name)
	var e_idx: int = _skeleton.find_bone(end_name)
	if s_idx < 0 or e_idx < 0:
		push_warning("AshwingBodyColliders: thiếu xương %s -> %s" % [start_name, end_name])
		return
	var seg := ColliderSegment.new()
	seg.start_bone = s_idx
	seg.end_bone = e_idx
	seg.radius = radius
	seg.extend_end = extend_end
	seg.use_shared_torso_hurtbox = use_torso_hurtbox and _hurt_torso_shape != null

	seg.blocker_shape = CapsuleShape3D.new()
	seg.blocker_shape.radius = radius
	seg.blocker_shape.height = radius * 2.1
	seg.blocker_col = CollisionShape3D.new()
	seg.blocker_col.name = StringName(String(start_name) + "_Blocker")
	seg.blocker_col.shape = seg.blocker_shape
	_blocker.add_child(seg.blocker_col)

	if seg.use_shared_torso_hurtbox:
		seg.hurt_col = _hurt_torso_shape
	elif _hurtbox != null:
		seg.hurt_shape = CapsuleShape3D.new()
		seg.hurt_shape.radius = radius + 0.06
		seg.hurt_shape.height = (radius + 0.06) * 2.1
		seg.hurt_col = CollisionShape3D.new()
		seg.hurt_col.name = StringName(String(start_name) + "_Hurt")
		seg.hurt_col.shape = seg.hurt_shape
		_hurtbox.add_child(seg.hurt_col)

	_segments.append(seg)


func _sync_colliders() -> void:
	var modifiers_active := _skeleton.get_child_count() > 0 and _has_active_modifier()
	if not modifiers_active:
		_skeleton.force_update_all_bone_transforms()
	var skel_xform: Transform3D = _skeleton.global_transform
	var blocker_inv: Transform3D = _blocker.global_transform.affine_inverse()
	var hurt_inv: Transform3D = _hurtbox.global_transform.affine_inverse() if _hurtbox != null else Transform3D.IDENTITY

	if _root_shape != null and _pelvis_bone >= 0:
		var pelvis_world: Vector3 = skel_xform * _skeleton.get_bone_global_pose(_pelvis_bone).origin
		# Clip niệm phép có thể nâng hông dù thân vật lý vẫn đứng trên nền.
		_root_shape.disabled = _boss.is_airborne() and (pelvis_world.y - _boss.global_position.y) > AIRBORNE_PELVIS_HEIGHT

	for seg: ColliderSegment in _segments:
		var p_start: Vector3 = skel_xform * _skeleton.get_bone_global_pose(seg.start_bone).origin
		var p_end: Vector3 = skel_xform * _skeleton.get_bone_global_pose(seg.end_bone).origin
		var diff: Vector3 = p_end - p_start
		var seg_len: float = diff.length()
		if seg_len < 0.001:
			continue
		var up_axis: Vector3 = diff / seg_len
		if seg.extend_end > 0.0:
			p_end += up_axis * seg.extend_end
			seg_len += seg.extend_end
		seg.world_a = p_start
		seg.world_b = p_end
		var mid: Vector3 = (p_start + p_end) * 0.5
		var ref: Vector3 = Vector3.FORWARD if absf(up_axis.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
		var x_axis: Vector3 = up_axis.cross(ref).normalized()
		var z_axis: Vector3 = x_axis.cross(up_axis).normalized()
		var world_basis: Basis = Basis(x_axis, up_axis, z_axis).orthonormalized()
		var world_xform: Transform3D = Transform3D(world_basis, mid)

		var target_h: float = maxf(seg_len + seg.radius * 1.1, seg.radius * 2.05)
		if absf(seg.blocker_shape.height - target_h) > HEIGHT_EPSILON:
			seg.blocker_shape.height = target_h
		seg.blocker_col.transform = blocker_inv * world_xform

		if seg.hurt_col != null:
			if seg.use_shared_torso_hurtbox:
				# Box đốt thân gốc dùng làm mốc kích thước cho BurnableComponent, chỉ đồng bộ tâm và hướng ngang.
				var hurt_mid_xform: Transform3D = Transform3D(Basis.IDENTITY, mid)
				seg.hurt_col.transform = hurt_inv * hurt_mid_xform
			elif seg.hurt_shape != null:
				var hurt_h: float = maxf(seg_len + seg.hurt_shape.radius * 1.1, seg.hurt_shape.radius * 2.05)
				if absf(seg.hurt_shape.height - hurt_h) > HEIGHT_EPSILON:
					seg.hurt_shape.height = hurt_h
				seg.hurt_col.transform = hurt_inv * world_xform


func active_blocker_count() -> int:
	var n := 0
	for seg: ColliderSegment in _segments:
		if is_instance_valid(seg.blocker_col) and not seg.blocker_col.disabled:
			n += 1
	return n


func is_statue_locked() -> bool:
	return _statue_locked


## Kiểm tra điểm nằm trong vùng hitbox mặt đất của thân rồng (XZ) mà không cấp phát bộ nhớ mới.
func is_point_inside_body(world_pos: Vector3, padding: float = 0.4) -> bool:
	if is_instance_valid(_boss):
		var dx := world_pos.x - _boss.global_position.x
		var dz := world_pos.z - _boss.global_position.z
		var root_r := 0.85 + padding
		if dx * dx + dz * dz <= root_r * root_r:
			return true
	var p := Vector2(world_pos.x, world_pos.z)
	var sky_cutoff := _boss.global_position.y + 2.6 if is_instance_valid(_boss) else 2.6
	for seg: ColliderSegment in _segments:
		if minf(seg.world_a.y, seg.world_b.y) > sky_cutoff:
			continue
		var a := Vector2(seg.world_a.x, seg.world_a.z)
		var b := Vector2(seg.world_b.x, seg.world_b.z)
		var ab := b - a
		var ab_len_sq := ab.length_squared()
		var t := 0.0 if ab_len_sq < 0.0001 else clampf((p - a).dot(ab) / ab_len_sq, 0.0, 1.0)
		var closest := a + ab * t
		var r := seg.radius + padding
		if p.distance_squared_to(closest) <= r * r:
			return true
	return false


func _has_active_modifier() -> bool:
	for child: Node in _skeleton.get_children():
		if child is SkeletonModifier3D and (child as SkeletonModifier3D).active:
			return true
	return false
