class_name ElephantTrunkChargeVfx
extends Node3D
## Hiệu ứng tụ lực năng lượng vào vòi, hút chảy ngược khi sẵn sàng, dòng lướt, chớp sáng trước quật
## và dải cảnh báo mặt đất cho Voi Chiến Phase 2. Dùng pool cố định, tắt _process khi không hoạt động.

enum ChargeStage { OFF = 0, GATHERING = 1, IMPLODE_READY = 2, DASH_SURGE = 3, PRE_WHIP_FLASH = 4 }

const TELEGRAPH_SHADER: Shader = preload("res://assets/vfx/enemies/fire/war_elephant/trunk_slash_telegraph.gdshader")
const WISP_COUNT: int = 24
const SPAWN_RATE_GATHER: float = 42.0
const SPAWN_RATE_IMPLODE: float = 56.0
const SPAWN_RATE_SURGE: float = 44.0

class WispSlot:
	var active: bool = false
	var mesh: MeshInstance3D
	var origin: Vector3 = Vector3.ZERO
	var target_bone_slot: int = 0
	var vel: Vector3 = Vector3.ZERO
	var age: float = 0.0
	var max_life: float = 0.3
	var scale_vec: Vector3 = Vector3.ONE

var _skeleton: Skeleton3D
var _trunk_bones: PackedInt32Array = PackedInt32Array()
var _rng := RandomNumberGenerator.new()

var _stage: int = ChargeStage.OFF
var _charge: float = 0.0
var _heading: Vector3 = Vector3.BACK
var _clock: float = 0.0
var _spawn_accum: float = 0.0

var _wisps: Array[WispSlot] = []
var _rings: Array[MeshInstance3D] = []
var _ring_mats: Array[StandardMaterial3D] = []
var _ring_u: float = 0.0
var _flash_light: OmniLight3D

var _telegraph_mesh: MeshInstance3D
var _telegraph_mat: ShaderMaterial
var _telegraph_visible: bool = false


func setup(skeleton: Skeleton3D, trunk_bones: PackedInt32Array) -> void:
	_skeleton = skeleton
	_trunk_bones = trunk_bones.duplicate()
	_rng.randomize()

	var wisp_mesh := BoxMesh.new()
	wisp_mesh.size = Vector3(0.065, 0.065, 0.42)

	var gold_mat := StandardMaterial3D.new()
	gold_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gold_mat.albedo_color = Color(1.45, 0.72, 0.10, 0.92)
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(1.0, 0.48, 0.06)
	gold_mat.emission_energy_multiplier = 2.4

	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.albedo_color = Color(1.85, 1.55, 0.75, 0.96)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.88, 0.40)
	core_mat.emission_energy_multiplier = 3.0

	_wisps.resize(WISP_COUNT)
	for i: int in WISP_COUNT:
		var slot := WispSlot.new()
		var inst := MeshInstance3D.new()
		inst.top_level = true
		inst.mesh = wisp_mesh
		inst.material_override = core_mat if (i % 3 == 0) else gold_mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.hide()
		add_child(inst)
		slot.mesh = inst
		_wisps[i] = slot

	# 2 vòng nén năng lượng mảnh co rút vào thân vòi (tắt ở PRE_WHIP_FLASH để nhường tia chói sao 4 cánh).
	var torus := TorusMesh.new()
	torus.inner_radius = 0.955
	torus.outer_radius = 1.0
	torus.rings = 32
	torus.ring_segments = 6

	for r_idx: int in 2:
		var r_mat := StandardMaterial3D.new()
		r_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		r_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		r_mat.albedo_color = Color(1.45, 0.68, 0.10, 0.58) if r_idx == 0 else Color(1.75, 1.18, 0.30, 0.65)
		r_mat.emission_enabled = true
		r_mat.emission = Color(1.0, 0.52, 0.08)
		r_mat.emission_energy_multiplier = 2.6
		var r_mesh := MeshInstance3D.new()
		r_mesh.top_level = true
		r_mesh.mesh = torus
		r_mesh.material_override = r_mat
		r_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r_mesh.hide()
		add_child(r_mesh)
		_rings.append(r_mesh)
		_ring_mats.append(r_mat)

	_flash_light = OmniLight3D.new()
	_flash_light.top_level = true
	_flash_light.light_color = Color(1.0, 0.68, 0.22)
	_flash_light.light_energy = 0.0
	_flash_light.omni_range = 7.5
	_flash_light.omni_attenuation = 1.25
	_flash_light.shadow_enabled = false
	_flash_light.hide()
	add_child(_flash_light)

	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	_telegraph_mat = ShaderMaterial.new()
	_telegraph_mat.shader = TELEGRAPH_SHADER
	_telegraph_mesh = MeshInstance3D.new()
	_telegraph_mesh.top_level = true
	_telegraph_mesh.mesh = plane
	_telegraph_mesh.material_override = _telegraph_mat
	_telegraph_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_telegraph_mesh.extra_cull_margin = 2.0
	_telegraph_mesh.hide()
	add_child(_telegraph_mesh)

	set_process(false)


func set_stage(stage: int, charge: float, heading: Vector3 = Vector3.ZERO) -> void:
	var prev_stage := _stage
	_stage = stage
	_charge = clampf(charge, 0.0, 1.0)
	if heading.length_squared() > 0.001:
		_heading = heading.normalized()

	if prev_stage != stage:
		if stage == ChargeStage.IMPLODE_READY:
			_ring_u = 0.0
			_snap_wisps_inward()
		elif stage == ChargeStage.PRE_WHIP_FLASH:
			_trigger_pre_whip_burst()

	_sync_light_and_rings()
	_refresh_processing()
	if is_processing():
		_process(0.0)


func show_ground_telegraph(
	origin: Vector3,
	heading: Vector3,
	reach: float,
	arc_degrees: float,
	progress: float,
	locked: bool,
	opacity: float
) -> void:
	if _telegraph_mesh == null:
		return
	var flat := Vector3(heading.x, 0.0, heading.z)
	if flat.length_squared() < 0.0001:
		flat = Vector3.BACK
	else:
		flat = flat.normalized()
	var r := maxf(reach, 1.0)
	@warning_ignore("shadowed_variable_base_class")
	var basis := Basis.looking_at(-flat, Vector3.UP).scaled_local(Vector3(r, 1.0, r))
	_telegraph_mesh.global_transform = Transform3D(basis, Vector3(origin.x, origin.y + 0.06, origin.z))
	_telegraph_mat.set_shader_parameter(&"arc_radians", deg_to_rad(arc_degrees))
	_telegraph_mat.set_shader_parameter(&"progress", clampf(progress, 0.0, 1.0))
	_telegraph_mat.set_shader_parameter(&"locked", 1.0 if locked else 0.0)
	_telegraph_mat.set_shader_parameter(&"opacity", clampf(opacity, 0.0, 1.0))
	_telegraph_visible = true
	_telegraph_mesh.show()
	_refresh_processing()


func hide_ground_telegraph() -> void:
	_telegraph_visible = false
	if is_instance_valid(_telegraph_mesh):
		_telegraph_mesh.hide()
	_refresh_processing()


func reset_all() -> void:
	_stage = ChargeStage.OFF
	_charge = 0.0
	_spawn_accum = 0.0
	_ring_u = 0.0
	for slot: WispSlot in _wisps:
		slot.active = false
		if is_instance_valid(slot.mesh):
			slot.mesh.hide()
	for r_mesh: MeshInstance3D in _rings:
		if is_instance_valid(r_mesh):
			r_mesh.hide()
	if is_instance_valid(_flash_light):
		_flash_light.light_energy = 0.0
		_flash_light.hide()
	hide_ground_telegraph()
	set_process(false)


func get_stage() -> int:
	return _stage


func is_ground_telegraph_visible() -> bool:
	return _telegraph_visible and is_instance_valid(_telegraph_mesh) and _telegraph_mesh.visible


func get_active_wisp_count() -> int:
	var n := 0
	for slot: WispSlot in _wisps:
		if slot.active:
			n += 1
	return n


func is_active() -> bool:
	return _stage != ChargeStage.OFF or _telegraph_visible or get_active_wisp_count() > 0


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_clock += dt
	if _telegraph_visible and _telegraph_mat != null:
		_telegraph_mat.set_shader_parameter(&"clock", _clock)

	_emit_wisps(dt)
	_update_wisps(dt)
	_update_rings(dt)
	_sync_light_and_rings()

	if _stage == ChargeStage.OFF and not _telegraph_visible and get_active_wisp_count() == 0:
		set_process(false)


func _emit_wisps(dt: float) -> void:
	if _stage == ChargeStage.OFF or _stage == ChargeStage.PRE_WHIP_FLASH or dt <= 0.0:
		return
	var rate := SPAWN_RATE_GATHER
	if _stage == ChargeStage.IMPLODE_READY:
		rate = SPAWN_RATE_IMPLODE
	elif _stage == ChargeStage.DASH_SURGE:
		rate = SPAWN_RATE_SURGE
	_spawn_accum += rate * dt
	while _spawn_accum >= 1.0:
		_spawn_accum -= 1.0
		_spawn_one()


func _spawn_one() -> void:
	var slot := _acquire_wisp()
	if slot == null:
		return
	var bone_slot := _pick_bone_slot()
	var anchor := _trunk_world_pos(bone_slot)
	slot.active = true
	slot.age = 0.0
	slot.target_bone_slot = bone_slot

	if _stage == ChargeStage.DASH_SURGE:
		var back := -_heading if _heading.length_squared() > 0.01 else Vector3.FORWARD
		var spread := Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf_range(-0.25, 0.35), _rng.randf_range(-0.35, 0.35))
		slot.origin = anchor + spread * 0.65
		slot.vel = (back + spread * 0.45).normalized() * _rng.randf_range(9.0, 15.0)
		slot.max_life = _rng.randf_range(0.14, 0.24)
		slot.scale_vec = Vector3(0.95, 0.95, _rng.randf_range(1.2, 1.9))
	else:
		var dir := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.55, 0.95), _rng.randf_range(-1.0, 1.0))
		if dir.length_squared() < 0.01:
			dir = Vector3.UP
		dir = dir.normalized()
		var dist := _rng.randf_range(1.5, 2.75) if _stage == ChargeStage.GATHERING else _rng.randf_range(1.1, 2.0)
		slot.origin = anchor + dir * dist
		slot.vel = Vector3.ZERO
		slot.max_life = _rng.randf_range(0.24, 0.38) if _stage == ChargeStage.GATHERING else _rng.randf_range(0.13, 0.21)
		slot.scale_vec = Vector3(_rng.randf_range(0.85, 1.25), _rng.randf_range(0.85, 1.25), _rng.randf_range(1.1, 1.85))
	slot.mesh.show()


func _snap_wisps_inward() -> void:
	for slot: WispSlot in _wisps:
		if not slot.active:
			continue
		# Đẩy toàn bộ hạt đang bay vào sâu gốc vòi để tạo nhịp hút ngược đồng bộ.
		slot.target_bone_slot = maxi(slot.target_bone_slot - 2, 0)
		slot.max_life = minf(slot.max_life, slot.age + 0.16)
	for _i: int in 4:
		_spawn_one()


func _trigger_pre_whip_burst() -> void:
	var tip := _trunk_world_pos(maxi(_trunk_bones.size() - 1, 0))
	for i: int in 8:
		var slot := _acquire_wisp()
		if slot == null:
			break
		var ang := (TAU * float(i)) / 8.0 + _rng.randf_range(-0.18, 0.18)
		var radial := Vector3(cos(ang), _rng.randf_range(-0.2, 0.55), sin(ang)).normalized()
		slot.active = true
		slot.age = 0.0
		slot.max_life = _rng.randf_range(0.12, 0.20)
		slot.origin = tip
		slot.vel = radial * _rng.randf_range(8.5, 13.5)
		slot.target_bone_slot = -1
		slot.scale_vec = Vector3(1.15, 1.15, 1.75)
		slot.mesh.show()


func _update_wisps(dt: float) -> void:
	for slot: WispSlot in _wisps:
		if not slot.active:
			continue
		slot.age += dt
		var u := clampf(slot.age / maxf(slot.max_life, 0.04), 0.0, 1.0)
		if u >= 1.0:
			slot.active = false
			slot.mesh.hide()
			continue

		if _stage == ChargeStage.DASH_SURGE or slot.target_bone_slot < 0:
			slot.origin += slot.vel * dt
			var dir := slot.vel.normalized() if slot.vel.length_squared() > 0.01 else Vector3.BACK
			var up_ref := Vector3.RIGHT if absf(dir.y) > 0.94 else Vector3.UP
			@warning_ignore("shadowed_variable_base_class")
			var basis := Basis.looking_at(dir, up_ref).scaled_local(slot.scale_vec * (1.0 - u * 0.55))
			slot.mesh.global_transform = Transform3D(basis, slot.origin)
		else:
			var dest := _trunk_world_pos(slot.target_bone_slot)
			var pull_u := u * u if _stage == ChargeStage.GATHERING else pow(u, 0.72)
			var pos := slot.origin.lerp(dest, pull_u)
			var dir := (dest - pos)
			if dir.length_squared() < 0.001:
				dir = Vector3.FORWARD
			else:
				dir = dir.normalized()
			var up_ref := Vector3.RIGHT if absf(dir.y) > 0.94 else Vector3.UP
			var streak_z := slot.scale_vec.z * lerpf(1.35, 0.45, pull_u)
			var thickness := slot.scale_vec.x * sin(u * PI)
			@warning_ignore("shadowed_variable_base_class")
			var basis := Basis.looking_at(dir, up_ref).scaled_local(Vector3(thickness, thickness, maxf(streak_z, 0.3)))
			slot.mesh.global_transform = Transform3D(basis, pos)


func _update_rings(dt: float) -> void:
	var show_rings := _stage == ChargeStage.GATHERING or _stage == ChargeStage.IMPLODE_READY
	if not show_rings:
		for r_mesh: MeshInstance3D in _rings:
			r_mesh.hide()
		return

	var tip := _trunk_world_pos(maxi(_trunk_bones.size() - 1, 0))
	var mid := _trunk_world_pos(maxi(_trunk_bones.size() - 3, 0))
	var anchor := mid.lerp(tip, 0.65)
	var cycle_speed := 1.45 if _stage == ChargeStage.GATHERING else 3.4
	_ring_u = fmod(_ring_u + dt * cycle_speed, 1.0)

	for idx: int in _rings.size():
		var r_mesh := _rings[idx]
		var r_mat := _ring_mats[idx]
		var phase_u := fmod(_ring_u + float(idx) * 0.5, 1.0)
		var max_r := 1.85 if _stage == ChargeStage.GATHERING else 1.35
		var min_r := 0.22 if _stage == ChargeStage.GATHERING else 0.10
		var scale_rad := lerpf(max_r, min_r, phase_u * phase_u)
		var alpha := sin(phase_u * PI) * (0.58 if _stage == ChargeStage.GATHERING else 0.76)
		r_mat.albedo_color = Color(1.45, 0.68, 0.10, alpha) if idx == 0 else Color(1.85, 1.24, 0.32, alpha)
		r_mat.emission_energy_multiplier = 2.6 if _stage == ChargeStage.GATHERING else 3.6

		var rot := Basis.from_euler(Vector3(_clock * (1.8 + idx * 0.7), _clock * (1.3 - idx * 0.8), 0.45 * idx))
		r_mesh.global_transform = Transform3D(rot.scaled_local(Vector3.ONE * scale_rad), anchor)
		r_mesh.show()


func _sync_light_and_rings() -> void:
	if _flash_light == null:
		return
	var tip := _trunk_world_pos(maxi(_trunk_bones.size() - 1, 0))
	_flash_light.global_position = tip + Vector3.UP * 0.35
	match _stage:
		ChargeStage.GATHERING:
			_flash_light.light_color = Color(1.0, 0.55, 0.10)
			_flash_light.light_energy = lerpf(0.8, 2.5, _charge)
			_flash_light.omni_range = 7.0
			_flash_light.show()
		ChargeStage.IMPLODE_READY:
			_flash_light.light_color = Color(1.0, 0.74, 0.22)
			_flash_light.light_energy = 3.4
			_flash_light.omni_range = 8.2
			_flash_light.show()
		ChargeStage.DASH_SURGE:
			_flash_light.light_color = Color(1.0, 0.62, 0.16)
			_flash_light.light_energy = 2.6
			_flash_light.omni_range = 7.5
			_flash_light.show()
		ChargeStage.PRE_WHIP_FLASH:
			_flash_light.light_color = Color(1.0, 0.92, 0.58)
			_flash_light.light_energy = 6.8
			_flash_light.omni_range = 10.5
			_flash_light.show()
		_:
			_flash_light.light_energy = 0.0
			_flash_light.hide()


func _acquire_wisp() -> WispSlot:
	for slot: WispSlot in _wisps:
		if not slot.active:
			return slot
	return null


func _pick_bone_slot() -> int:
	if _trunk_bones.is_empty():
		return 0
	if _stage == ChargeStage.IMPLODE_READY:
		@warning_ignore("integer_division")
		return _rng.randi_range(0, maxi(_trunk_bones.size() / 2, 0))
	@warning_ignore("integer_division")
	return _rng.randi_range(maxi(_trunk_bones.size() / 3, 0), _trunk_bones.size() - 1)


func _trunk_world_pos(slot_idx: int) -> Vector3:
	if _skeleton == null or _trunk_bones.is_empty():
		return global_position
	var clamped := clampi(slot_idx, 0, _trunk_bones.size() - 1)
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_trunk_bones[clamped]).origin


func _refresh_processing() -> void:
	var active := _stage != ChargeStage.OFF or _telegraph_visible or get_active_wisp_count() > 0
	set_process(active)
