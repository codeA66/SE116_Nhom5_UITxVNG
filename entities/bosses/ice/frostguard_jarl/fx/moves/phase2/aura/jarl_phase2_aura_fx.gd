class_name JarlPhase2AuraFx
extends Node3D
## Dấu ấn thường trực của Frostguard Jarl trong Phase 2 (dễ nhận diện ngay từ góc camera 38m):
## 1) Vòng ấn cổ tự băng thanh mảnh trượt dưới chân (quay ngược chiều vòng hào quang sau lưng);
## 2) Vệt bước chân đóng băng dùng Object Pool cố định (không cấp phát mỗi bước khi chạy);
## 3) Hơi thở băng mỏng gắn xương đầu trước mõm;
## 4) Vòng xung cổ tự mở rộng từ vòng hào quang sau lưng mỗi khi Jarl gồng / ra chiêu (Reactive Halo).

const AURA_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/aura/jarl_phase2_ground_aura.gdshader")
const FOOTSTEP_POOL_SIZE: int = 8
const PULSE_POOL_SIZE: int = 2

static var _plane_mesh: PlaneMesh
static var _breath_mat: StandardMaterial3D

var _owner_body: Node3D
var _active: bool = false
var _ground_radius: float = 2.45
var _ground_spin_deg: float = -22.0
var _footstep_spacing: float = 1.35
var _footstep_lifetime: float = 1.15

var _ground_ring: MeshInstance3D
var _ground_mat: ShaderMaterial
var _ground_boost: float = 0.0

var _footsteps: Array[Dictionary] = []
var _footstep_cursor: int = 0
var _last_step_pos: Vector3 = Vector3.ZERO
var _step_side: float = 1.0

var _pulses: Array[Dictionary] = []
var _pulse_cursor: int = 0

var _breath_particles: CPUParticles3D


func _ready() -> void:
	set_process(false)
	set_physics_process(false)


## Khởi tạo sẵn pool vệt bước chân, vòng cổ tự chân & hơi thở băng (ẩn toàn bộ ở Phase 1).
func setup(owner_body: Node3D, head_attach: BoneAttachment3D, head_rest_in_rig: Transform3D) -> void:
	_owner_body = owner_body
	_ensure_shared_assets()
	_build_ground_ring()
	_build_footstep_pool()
	_build_pulse_pool()
	_build_frost_breath(head_attach, head_rest_in_rig)
	set_active(false)


func configure(data: FrostguardJarlPhase2Data) -> void:
	if data == null:
		return
	_ground_radius = maxf(data.ground_aura_radius, 0.6)
	_ground_spin_deg = -signf(data.halo_spin_speed_deg if not is_zero_approx(data.halo_spin_speed_deg) else 28.0) * maxf(absf(data.halo_spin_speed_deg) * 0.78, 8.0)
	_footstep_spacing = maxf(data.footstep_trail_spacing, 0.35)
	_footstep_lifetime = maxf(data.footstep_trail_lifetime, 0.2)
	if is_instance_valid(_ground_ring):
		_ground_ring.scale = Vector3(_ground_radius, 1.0, _ground_radius)


func set_active(enabled: bool) -> void:
	_active = enabled
	if is_instance_valid(_ground_ring):
		_ground_ring.visible = enabled
		_ground_ring.scale = Vector3(_ground_radius, 1.0, _ground_radius)
	if is_instance_valid(_breath_particles):
		_breath_particles.visible = enabled
		_breath_particles.emitting = enabled
	if enabled and is_instance_valid(_owner_body):
		_last_step_pos = _owner_body.global_position
		_ground_boost = 1.0
	else:
		_ground_boost = 0.0
		_hide_all_pooled()
	# Tắt hoàn toàn _process khi không ở Phase 2 để tiết kiệm CPU.
	set_process(enabled)


func is_aura_active() -> bool:
	return _active


## Bùng vòng xung cổ tự ngay sau vòng hào quang và tăng sáng vòng chân khi Jarl chuẩn bị ra đòn.
func trigger_reactive_pulse(halo_global_xform: Transform3D) -> void:
	if not _active or _pulses.is_empty():
		return
	_ground_boost = 1.15
	var slot: Dictionary = _pulses[_pulse_cursor]
	_pulse_cursor = (_pulse_cursor + 1) % _pulses.size()
	var mi := slot["mesh"] as MeshInstance3D
	var mat := slot["mat"] as ShaderMaterial
	if not is_instance_valid(mi) or mat == null:
		return
	slot["elapsed"] = 0.0
	slot["active"] = true
	mi.global_transform = Transform3D(halo_global_xform.basis, halo_global_xform.origin)
	mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	mi.scale = Vector3(1.15, 1.0, 1.15)
	mi.visible = true
	mat.set_shader_parameter(&"progress", 0.0)
	mat.set_shader_parameter(&"seed", randf_range(0.0, 12.0))


func get_active_footstep_count() -> int:
	var n := 0
	for slot: Dictionary in _footsteps:
		if bool(slot["active"]):
			n += 1
	return n


func _process(delta: float) -> void:
	if not _active:
		set_process(false)
		return

	# 1. Xoay vòng cổ tự dưới chân ngược chiều vòng hào quang & dịu boost sau xung tấn công.
	if is_instance_valid(_ground_ring):
		_ground_ring.rotation.y += deg_to_rad(_ground_spin_deg) * delta
		if _ground_boost > 0.005:
			_ground_boost = maxf(_ground_boost - delta * 2.1, 0.0)
		if _ground_mat != null:
			_ground_mat.set_shader_parameter(&"boost", _ground_boost)

	# 2. Thả vệt bước chân đóng băng bằng Object Pool mỗi khi Jarl di chuyển đủ khoảng cách.
	if is_instance_valid(_owner_body):
		var cur_pos := _owner_body.global_position
		var delta_xz := Vector2(cur_pos.x - _last_step_pos.x, cur_pos.z - _last_step_pos.z)
		if delta_xz.length() >= _footstep_spacing:
			_spawn_pooled_footstep(cur_pos, delta_xz.normalized())
			_last_step_pos = cur_pos

	# 3. Cập nhật làm mờ dần các vệt bước chân đang hoạt động trong pool.
	for slot: Dictionary in _footsteps:
		if not bool(slot["active"]):
			continue
		var t := float(slot["elapsed"]) + delta
		slot["elapsed"] = t
		var u := clampf(t / _footstep_lifetime, 0.0, 1.0)
		var mi := slot["mesh"] as MeshInstance3D
		var mat := slot["mat"] as ShaderMaterial
		if u >= 1.0:
			slot["active"] = false
			if is_instance_valid(mi):
				mi.visible = false
		elif mat != null:
			mat.set_shader_parameter(&"fade", 1.0 - u * u)

	# 4. Cập nhật vòng xung Reactive Halo đang giãn nở.
	for slot: Dictionary in _pulses:
		if not bool(slot["active"]):
			continue
		var t := float(slot["elapsed"]) + delta
		slot["elapsed"] = t
		var u := clampf(t / 0.42, 0.0, 1.0)
		var mi := slot["mesh"] as MeshInstance3D
		var mat := slot["mat"] as ShaderMaterial
		if u >= 1.0:
			slot["active"] = false
			if is_instance_valid(mi):
				mi.visible = false
		else:
			if is_instance_valid(mi):
				var sc := lerpf(1.15, 2.95, 1.0 - pow(1.0 - u, 2.2))
				mi.scale = Vector3(sc, 1.0, sc)
			if mat != null:
				mat.set_shader_parameter(&"progress", u)


func _spawn_pooled_footstep(body_pos: Vector3, move_dir_xz: Vector2) -> void:
	if _footsteps.is_empty():
		return
	var slot: Dictionary = _footsteps[_footstep_cursor]
	_footstep_cursor = (_footstep_cursor + 1) % _footsteps.size()
	var mi := slot["mesh"] as MeshInstance3D
	var mat := slot["mat"] as ShaderMaterial
	if not is_instance_valid(mi) or mat == null:
		return
	# Đặt lệch trái/phải xen kẽ theo từng bước chân để vệt băng trông tự nhiên như dấu chân gấu thật.
	var right_xz := Vector2(-move_dir_xz.y, move_dir_xz.x) * (_step_side * 0.46)
	_step_side *= -1.0
	slot["active"] = true
	slot["elapsed"] = 0.0
	mi.global_position = Vector3(body_pos.x + right_xz.x, body_pos.y + 0.04, body_pos.z + right_xz.y)
	mi.rotation = Vector3(0.0, randf_range(0.0, TAU), 0.0)
	var sc := randf_range(0.85, 1.22)
	mi.scale = Vector3(sc, 1.0, sc)
	mi.visible = true
	mat.set_shader_parameter(&"fade", 1.0)
	mat.set_shader_parameter(&"seed", randf_range(0.0, 10.0))


func _hide_all_pooled() -> void:
	for slot: Dictionary in _footsteps:
		slot["active"] = false
		var mi := slot["mesh"] as MeshInstance3D
		if is_instance_valid(mi):
			mi.visible = false
	for slot: Dictionary in _pulses:
		slot["active"] = false
		var mi := slot["mesh"] as MeshInstance3D
		if is_instance_valid(mi):
			mi.visible = false


func _build_ground_ring() -> void:
	if _ground_ring != null:
		return
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = AURA_SHADER
	_ground_mat.set_shader_parameter(&"mode", 0)
	_ground_mat.set_shader_parameter(&"fade", 1.0)
	_ground_mat.set_shader_parameter(&"boost", 0.0)

	_ground_ring = MeshInstance3D.new()
	_ground_ring.name = "Phase2GroundRuneRing"
	_ground_ring.mesh = _plane_mesh
	_ground_ring.material_override = _ground_mat
	_ground_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_ring.position = Vector3(0.0, 0.05, 0.0)
	_ground_ring.scale = Vector3(_ground_radius, 1.0, _ground_radius)
	_ground_ring.visible = false
	add_child(_ground_ring)


func _build_footstep_pool() -> void:
	if not _footsteps.is_empty():
		return
	for i: int in range(FOOTSTEP_POOL_SIZE):
		var mat := ShaderMaterial.new()
		mat.shader = AURA_SHADER
		mat.set_shader_parameter(&"mode", 1)
		mat.set_shader_parameter(&"fade", 0.0)
		var mi := MeshInstance3D.new()
		mi.name = "Phase2Footstep_%d" % i
		mi.mesh = _plane_mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.top_level = true
		mi.visible = false
		add_child(mi)
		_footsteps.append({"mesh": mi, "mat": mat, "active": false, "elapsed": 0.0})


func _build_pulse_pool() -> void:
	if not _pulses.is_empty():
		return
	for i: int in range(PULSE_POOL_SIZE):
		var mat := ShaderMaterial.new()
		mat.shader = AURA_SHADER
		mat.set_shader_parameter(&"mode", 2)
		mat.set_shader_parameter(&"fade", 1.0)
		mat.set_shader_parameter(&"progress", 0.0)
		var mi := MeshInstance3D.new()
		mi.name = "Phase2HaloPulse_%d" % i
		mi.mesh = _plane_mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.top_level = true
		mi.visible = false
		add_child(mi)
		_pulses.append({"mesh": mi, "mat": mat, "active": false, "elapsed": 0.0})


func _build_frost_breath(head_attach: BoneAttachment3D, head_rest_in_rig: Transform3D) -> void:
	if not is_instance_valid(head_attach) or _breath_particles != null:
		return
	var pivot := Node3D.new()
	pivot.name = "Phase2FrostBreathPivot"
	# Đặt ngay trước mõm gấu trong không gian model gốc (y=3.40, z=+0.74) để luôn bám chuẩn theo xương đầu.
	pivot.transform = head_rest_in_rig.affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.40, 0.74))
	head_attach.add_child(pivot)

	_breath_particles = CPUParticles3D.new()
	_breath_particles.name = "Phase2FrostBreath"
	_breath_particles.amount = 10
	_breath_particles.lifetime = 0.85
	var qm := QuadMesh.new()
	qm.size = Vector2(0.36, 0.36)
	_breath_particles.mesh = qm
	_breath_particles.material_override = _breath_mat
	_breath_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_breath_particles.direction = Vector3(0.0, -0.15, 1.0)
	_breath_particles.spread = 32.0
	_breath_particles.initial_velocity_min = 0.55
	_breath_particles.initial_velocity_max = 1.15
	_breath_particles.gravity = Vector3(0.0, 0.45, 0.0)
	_breath_particles.scale_amount_min = 0.45
	_breath_particles.scale_amount_max = 1.25
	_breath_particles.visible = false
	_breath_particles.emitting = false
	pivot.add_child(_breath_particles)


static func _ensure_shared_assets() -> void:
	if _plane_mesh == null:
		_plane_mesh = PlaneMesh.new()
		_plane_mesh.size = Vector2(2.0, 2.0)
	if _breath_mat == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for py: int in range(32):
			for px: int in range(32):
				var dx := (float(px) + 0.5) / 16.0 - 1.0
				var dy := (float(py) + 0.5) / 16.0 - 1.0
				var d := sqrt(dx * dx + dy * dy)
				var t := clampf((d - 0.15) / 0.85, 0.0, 1.0)
				var a := 1.0 - t * t * (3.0 - 2.0 * t)
				img.set_pixel(px, py, Color(1.0, 1.0, 1.0, a * a))
		var tex := ImageTexture.create_from_image(img)
		_breath_mat = StandardMaterial3D.new()
		_breath_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_breath_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_breath_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_breath_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_breath_mat.albedo_texture = tex
		_breath_mat.albedo_color = Color(0.84, 0.96, 1.0, 0.34)
