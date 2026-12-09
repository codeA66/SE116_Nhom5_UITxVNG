class_name JarlPhase2AfterimagePool
extends Node3D
## Object Pool dư ảnh pha lê băng (Frozen Crystal Afterimage) dùng chung cho Phase 2 của Frostguard Jarl.
## Khởi tạo sẵn 3 bộ khung xương tĩnh nhẹ (gồm cả 12 phụ kiện Phase 2: sừng Viking, sống lưng, vòng hào quang, khố),
## khi cần chỉ sao chép ~22 bone pose (< 0.03ms CPU, KHÔNG đọc lại GPU, KHÔNG cấp phát mỗi lần dùng).
## Dùng ngay cho pha Dodge và tái sử dụng trực tiếp cho các đòn lướt Phase 2 sau này.

const RIG_SCENE := preload("res://assets/models/bosses/ice/frostguard_jarl.glb")
const PHASE2_ADDONS_SCENE := preload("res://assets/models/bosses/ice/frostguard_jarl_phase2_addons.glb")
const AFTERIMAGE_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/blink/jarl_phase2_afterimage.gdshader")
const POOL_SIZE: int = 3

var _slots: Array[Dictionary] = []
var _cursor: int = 0
var _initialized: bool = false


func _ready() -> void:
	set_process(false)
	set_physics_process(false)


## Khởi tạo sẵn toàn bộ slot dư ảnh trong pool (ẩn hoàn toàn & tắt _process cho đến khi có dư ảnh hoạt động).
func setup(rig_scale: Vector3 = Vector3(1.02, 1.02, 1.02)) -> void:
	if _initialized:
		return
	_initialized = true
	for i: int in range(POOL_SIZE):
		var slot := _create_slot(i, rig_scale)
		if not slot.is_empty():
			_slots.append(slot)


## Chụp tức thời tư thế xương hiện tại của Jarl thành một tượng pha lê băng trong mờ tự tan vỡ.
func spawn_snapshot(
	source_rig_root: Node3D,
	source_skeleton: Skeleton3D,
	duration: float = 0.42,
	hdr_boost: float = 1.85,
	halo_rot_z: float = 0.0,
	halo_pos_y: float = 0.0,
	show_phase2_addons: bool = true
) -> void:
	if not _initialized:
		setup(source_rig_root.scale if is_instance_valid(source_rig_root) else Vector3(1.02, 1.02, 1.02))
	if _slots.is_empty() or not is_instance_valid(source_rig_root) or not is_instance_valid(source_skeleton):
		return

	var slot: Dictionary = _slots[_cursor]
	_cursor = (_cursor + 1) % _slots.size()

	var root := slot["root"] as Node3D
	var dst_skel := slot["skeleton"] as Skeleton3D
	var mat := slot["mat"] as ShaderMaterial
	if not is_instance_valid(root) or not is_instance_valid(dst_skel) or mat == null:
		return

	# Đặt trùng tuyệt đối tọa độ & góc quay của Rig hiện tại trong không gian thế giới.
	root.global_transform = source_rig_root.global_transform
	root.reset_physics_interpolation()

	# Sao chép nhanh toàn bộ pose xương (không cấp phát mảng, không stall GPU).
	var bone_count := mini(source_skeleton.get_bone_count(), dst_skel.get_bone_count())
	for b_idx: int in range(bone_count):
		dst_skel.set_bone_pose_position(b_idx, source_skeleton.get_bone_pose_position(b_idx))
		dst_skel.set_bone_pose_rotation(b_idx, source_skeleton.get_bone_pose_rotation(b_idx))
		dst_skel.set_bone_pose_scale(b_idx, source_skeleton.get_bone_pose_scale(b_idx))

	var addon_meshes: Array = slot["addon_meshes"]
	for mi_v: Variant in addon_meshes:
		var mi := mi_v as MeshInstance3D
		if is_instance_valid(mi):
			mi.visible = show_phase2_addons
	var cloth_meshes: Array = slot["cloth_meshes"]
	for mi_v: Variant in cloth_meshes:
		var mi := mi_v as MeshInstance3D
		if is_instance_valid(mi):
			mi.visible = not show_phase2_addons

	var halo_mi := slot["halo_mesh"] as MeshInstance3D
	if is_instance_valid(halo_mi):
		halo_mi.rotation.z = halo_rot_z
		halo_mi.position.y = halo_pos_y

	mat.set_shader_parameter(&"fade", 1.0)
	mat.set_shader_parameter(&"hdr_boost", maxf(hdr_boost, 0.5))
	mat.set_shader_parameter(&"seed", randf_range(0.0, 24.0))

	slot["duration"] = maxf(duration, 0.08)
	slot["elapsed"] = 0.0
	slot["active"] = true
	root.visible = true
	set_process(true)


func get_active_count() -> int:
	var n := 0
	for slot: Dictionary in _slots:
		if bool(slot["active"]):
			n += 1
	return n


func clear_all() -> void:
	for slot: Dictionary in _slots:
		slot["active"] = false
		slot["elapsed"] = 0.0
		var root := slot["root"] as Node3D
		if is_instance_valid(root):
			root.visible = false
	set_process(false)


func _process(delta: float) -> void:
	var any_active := false
	for slot: Dictionary in _slots:
		if not bool(slot["active"]):
			continue
		var t := float(slot["elapsed"]) + delta
		var dur := float(slot["duration"])
		slot["elapsed"] = t
		var u := clampf(t / dur, 0.0, 1.0)
		var root := slot["root"] as Node3D
		var mat := slot["mat"] as ShaderMaterial
		if u >= 1.0:
			slot["active"] = false
			if is_instance_valid(root):
				root.visible = false
		else:
			any_active = true
			if mat != null:
				mat.set_shader_parameter(&"fade", 1.0 - u)
	if not any_active:
		set_process(false)


func _create_slot(idx: int, rig_scale: Vector3) -> Dictionary:
	var rig_inst := RIG_SCENE.instantiate() as Node3D
	if rig_inst == null:
		return {}
	rig_inst.name = "CrystalAfterimage_%d" % idx
	rig_inst.top_level = true
	rig_inst.scale = rig_scale
	rig_inst.visible = false

	# Gỡ bỏ AnimationPlayer bên trong bản sao để dư ảnh luôn giữ cứng pose chụp được.
	for anim_node: Node in rig_inst.find_children("*", "AnimationPlayer", true, false):
		anim_node.free()

	var skel := rig_inst.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		rig_inst.free()
		return {}

	var mat := ShaderMaterial.new()
	mat.shader = AFTERIMAGE_SHADER
	mat.set_shader_parameter(&"fade", 1.0)
	mat.set_shader_parameter(&"hdr_boost", 1.85)

	var cloth_meshes: Array[MeshInstance3D] = []
	for child: Node in skel.get_children():
		var mi := child as MeshInstance3D
		if mi == null:
			continue
		var m_name := StringName(mi.name)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if m_name == &"Frostguard_Eyes":
			mi.visible = false
			continue
		if FrostguardJarlVfx.PHASE2_REPLACED_CLOTH_MESHES.has(m_name):
			cloth_meshes.append(mi)
			mi.visible = false

	# Gắn đồng bộ 12 phụ kiện Phase 2 (sừng Viking, gai lưng, vòng hào quang, khố) vào đúng xương của dư ảnh.
	var addon_meshes: Array[MeshInstance3D] = []
	var halo_mesh: MeshInstance3D = null
	var addon_scene := PHASE2_ADDONS_SCENE.instantiate() as Node3D
	if addon_scene != null:
		var skel_to_rig := FrostguardJarlVfx._compute_relative_transform(skel, rig_inst)
		var attaches: Dictionary[StringName, BoneAttachment3D] = {}
		for child: Node in addon_scene.find_children("*", "MeshInstance3D", true, false):
			var src_mi := child as MeshInstance3D
			if src_mi == null or src_mi.mesh == null:
				continue
			var m_name := StringName(src_mi.name)
			if not FrostguardJarlVfx.PHASE2_ADDON_SPECS.has(m_name):
				continue
			var spec: Dictionary = FrostguardJarlVfx.PHASE2_ADDON_SPECS[m_name]
			var bone_name: StringName = spec[&"bone"]
			var bone_idx := skel.find_bone(bone_name)
			if bone_idx < 0:
				continue
			var attach: BoneAttachment3D = attaches.get(bone_name, null)
			if attach == null:
				attach = BoneAttachment3D.new()
				attach.name = "GhostAttach_%s" % String(bone_name).replace(".", "_")
				attach.bone_name = bone_name
				skel.add_child(attach)
				attaches[bone_name] = attach
			var bone_rest_in_rig: Transform3D = skel_to_rig * skel.get_bone_global_rest(bone_idx)
			var src_in_root: Transform3D = FrostguardJarlVfx._compute_relative_transform(src_mi, addon_scene)
			var local_xf: Transform3D = bone_rest_in_rig.affine_inverse() * src_in_root

			var dst_mi := MeshInstance3D.new()
			dst_mi.name = String(m_name)
			dst_mi.mesh = src_mi.mesh
			dst_mi.material_override = mat
			dst_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if m_name == &"P2_Chest_Halo":
				var pivot := Node3D.new()
				pivot.name = "GhostHaloPivot"
				pivot.transform = local_xf
				attach.add_child(pivot)
				dst_mi.transform = Transform3D.IDENTITY
				pivot.add_child(dst_mi)
				halo_mesh = dst_mi
			else:
				dst_mi.transform = local_xf
				attach.add_child(dst_mi)
			addon_meshes.append(dst_mi)
		addon_scene.free()

	add_child(rig_inst)
	return {
		"root": rig_inst,
		"skeleton": skel,
		"mat": mat,
		"addon_meshes": addon_meshes,
		"cloth_meshes": cloth_meshes,
		"halo_mesh": halo_mesh,
		"active": false,
		"elapsed": 0.0,
		"duration": 0.42,
	}
