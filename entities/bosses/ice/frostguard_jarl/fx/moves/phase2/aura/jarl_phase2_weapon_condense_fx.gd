class_name JarlPhase2WeaponCondenseFx
extends Node3D
## Hiệu ứng dùng chung cho Phase 2: tụ hút năng lượng băng vào trong lõi vũ khí rồi bừng sáng chói (~0.20s)
## ngay trước khoảnh khắc bật lướt chém để Player dễ quan sát & phản xạ Dash né từ góc camera 38m.

const SEAL_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/moves/phase2/blink/jarl_phase2_blink_seal.gdshader")
const FLARE_THRESHOLD: float = 0.55

var _pos_fn: Callable
var _owner_ref: Node
var _elapsed: float = 0.0
var _duration: float = 0.20
var _radius: float = 2.8
var _flare_size: float = 3.0
var _flare_fired: bool = false

var _ring_tilted: MeshInstance3D
var _ring_flat: MeshInstance3D
var _ring_mat: ShaderMaterial
var _core_mesh: MeshInstance3D
var _core_mat: StandardMaterial3D
var _glint_root: Node3D
var _glint_h: MeshInstance3D
var _glint_v: MeshInstance3D
var _glint_mat: StandardMaterial3D
var _burst_ring: MeshInstance3D
var _burst_mat: ShaderMaterial
var _flash_light: OmniLight3D

var _shard_nodes: Array[MeshInstance3D] = []
var _shard_angles: PackedFloat32Array = PackedFloat32Array()
var _shard_start_r: PackedFloat32Array = PackedFloat32Array()
var _shard_y_off: PackedFloat32Array = PackedFloat32Array()


## Tạo và gắn hiệu ứng tụ năng lượng vào trong + bừng sáng bám theo vị trí sống của vũ khí.
static func spawn(
	host: Node,
	owner_node: Node,
	pos_fn: Callable,
	duration: float = 0.20,
	radius: float = 2.8,
	flare_size: float = 3.0,
	shard_count: int = 14
) -> JarlPhase2WeaponCondenseFx:
	if not is_instance_valid(host):
		return null
	var fx := JarlPhase2WeaponCondenseFx.new()
	fx.name = &"JarlP2WeaponCondenseFx"
	host.add_child(fx)
	fx.play(owner_node, pos_fn, duration, radius, flare_size, shard_count)
	return fx


func play(
	owner_node: Node,
	pos_fn: Callable,
	duration: float,
	radius: float,
	flare_size: float,
	shard_count: int
) -> void:
	_owner_ref = owner_node
	_pos_fn = pos_fn
	_duration = maxf(duration, 0.08)
	_radius = maxf(radius, 0.9)
	_flare_size = maxf(flare_size, 1.2)
	_elapsed = 0.0
	_flare_fired = false

	global_position = _sample_anchor_pos()

	var pm := PlaneMesh.new()
	pm.size = Vector2(2.0, 2.0)

	# Hai vòng hút năng lượng co rút nhanh vào lõi vũ khí (1 nghiêng về camera 38m, 1 nằm ngang).
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = SEAL_SHADER
	_ring_mat.set_shader_parameter(&"mode", 2)
	_ring_mat.set_shader_parameter(&"progress", 0.92)
	_ring_mat.set_shader_parameter(&"fade", 1.0)
	_ring_mat.set_shader_parameter(&"boost", 1.55)
	_ring_mat.set_shader_parameter(&"seed", randf_range(0.0, 16.0))

	_ring_tilted = MeshInstance3D.new()
	_ring_tilted.mesh = pm
	_ring_tilted.material_override = _ring_mat
	_ring_tilted.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_tilted.rotation_degrees = Vector3(54.0, 0.0, 0.0)
	_ring_tilted.scale = Vector3(_radius, 1.0, _radius)
	add_child(_ring_tilted)

	_ring_flat = MeshInstance3D.new()
	_ring_flat.mesh = pm
	_ring_flat.material_override = _ring_mat
	_ring_flat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_flat.scale = Vector3(_radius * 0.92, 1.0, _radius * 0.92)
	add_child(_ring_flat)

	# Nhân lõi sáng tụ nén ngay tâm vũ khí (phình sáng chói khi tụ xong).
	var sm := SphereMesh.new()
	sm.radius = 0.34
	sm.height = 0.68
	sm.radial_segments = 10
	sm.rings = 6
	_core_mat = StandardMaterial3D.new()
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_core_mat.albedo_color = Color(0.85, 0.98, 1.0, 0.92)
	_core_mat.emission_enabled = true
	_core_mat.emission = Color(0.36, 0.92, 1.0)
	_core_mat.emission_energy_multiplier = 2.6

	_core_mesh = MeshInstance3D.new()
	_core_mesh.mesh = sm
	_core_mesh.material_override = _core_mat
	_core_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core_mesh.scale = Vector3.ONE * 0.16
	add_child(_core_mesh)

	# Tia sao 4 cánh chữ thập hướng thẳng camera (billboard) bừng sáng chói lòa ngay sau khi hút tụ xong!
	_glint_root = Node3D.new()
	_glint_root.visible = false
	add_child(_glint_root)
	_glint_mat = StandardMaterial3D.new()
	_glint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glint_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glint_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_glint_mat.billboard_keep_scale = true
	_glint_mat.no_depth_test = true
	_glint_mat.albedo_color = Color(0.95, 0.995, 1.0, 0.98)
	_glint_mat.emission_enabled = true
	_glint_mat.emission = Color(0.70, 0.96, 1.0)
	_glint_mat.emission_energy_multiplier = 4.2

	var star_mesh := _build_star_blade_mesh(_flare_size * 1.45, _flare_size * 0.16)
	_glint_h = MeshInstance3D.new()
	_glint_h.mesh = star_mesh
	_glint_h.material_override = _glint_mat
	_glint_h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glint_root.add_child(_glint_h)

	_glint_v = MeshInstance3D.new()
	_glint_v.mesh = _build_star_blade_mesh(_flare_size * 0.14, _flare_size * 1.05)
	_glint_v.material_override = _glint_mat
	_glint_v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glint_root.add_child(_glint_v)

	# Các tia mảnh băng xoáy hút mạnh từ ngoài lao thẳng vào lõi vũ khí.
	var cnt := clampi(shard_count, 4, 24)
	_shard_nodes.clear()
	_shard_angles.resize(cnt)
	_shard_start_r.resize(cnt)
	_shard_y_off.resize(cnt)

	@warning_ignore("incompatible_ternary")
	var shard_mesh: Mesh = JarlIceFx._splinter_shard_mesh if JarlIceFx._splinter_shard_mesh != null else _build_fallback_shard()
	@warning_ignore("incompatible_ternary")
	var shard_mat: Material = JarlIceFx._shatter_crystal_mat if JarlIceFx._shatter_crystal_mat != null else _core_mat
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i: int in range(cnt):
		var ang := TAU * float(i) / float(cnt) + rng.randf_range(-0.16, 0.16)
		var sr := rng.randf_range(_radius * 0.82, _radius * 1.38)
		var yo := rng.randf_range(-_radius * 0.42, _radius * 0.42)
		_shard_angles[i] = ang
		_shard_start_r[i] = sr
		_shard_y_off[i] = yo

		var mi := MeshInstance3D.new()
		mi.mesh = shard_mesh
		mi.material_override = shard_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(cos(ang) * sr, yo, sin(ang) * sr)
		mi.scale = Vector3(0.24, 0.72, 0.24)
		add_child(mi)
		_shard_nodes.append(mi)

	# Đèn điểm tăng sáng nhanh từ lúc hút tụ đến đỉnh bừng sáng báo né.
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(0.26, 0.88, 1.0)
	_flash_light.omni_range = _radius * 3.8
	_flash_light.light_energy = 2.0
	_flash_light.shadow_enabled = false
	add_child(_flash_light)


func force_cancel() -> void:
	set_physics_process(false)
	queue_free()


func on_boss_died() -> void:
	force_cancel()


func _physics_process(delta: float) -> void:
	if _owner_ref != null and not is_instance_valid(_owner_ref):
		queue_free()
		return
	global_position = _sample_anchor_pos()
	_elapsed += delta
	var u := clampf(_elapsed / _duration, 0.0, 1.0)

	# Nhịp 1 (0..0.65): hút xoáy nhanh vòng & tia năng lượng vào lõi vũ khí.
	var pull_u := clampf(u / FLARE_THRESHOLD, 0.0, 1.0)
	var ease_in := pull_u * pull_u
	var r_now := lerpf(_radius, 0.14, ease_in)
	var ring_fade := 1.0 if u < FLARE_THRESHOLD else (1.0 - clampf((u - FLARE_THRESHOLD) / 0.22, 0.0, 1.0))

	if is_instance_valid(_ring_tilted):
		_ring_tilted.scale = Vector3(r_now, 1.0, r_now)
		_ring_tilted.rotation.y += delta * 5.2
	if is_instance_valid(_ring_flat):
		_ring_flat.scale = Vector3(r_now * 0.92, 1.0, r_now * 0.92)
		_ring_flat.rotation.y -= delta * 4.4
	if _ring_mat != null:
		_ring_mat.set_shader_parameter(&"progress", lerpf(0.92, 0.14, ease_in))
		_ring_mat.set_shader_parameter(&"fade", ring_fade)

	for i: int in range(_shard_nodes.size()):
		var mi := _shard_nodes[i]
		if not is_instance_valid(mi):
			continue
		if u >= FLARE_THRESHOLD + 0.08:
			mi.visible = false
			continue
		var ang := _shard_angles[i] + ease_in * 2.1
		var rad := lerpf(_shard_start_r[i], 0.05, ease_in)
		var y_now := lerpf(_shard_y_off[i], 0.0, ease_in)
		mi.position = Vector3(cos(ang) * rad, y_now, sin(ang) * rad)
		mi.rotation = Vector3(0.0, -ang, PI * 0.5)
		var sc := lerpf(0.32, 0.05, ease_in)
		mi.scale = Vector3(sc, sc * 2.8, sc)

	# Nhịp 2 (0.65..1.0): bừng sáng chói báo hiệu sắp bật lướt chém ngay!
	if not _flare_fired and u >= FLARE_THRESHOLD:
		_flare_fired = true
		_trigger_bright_flare()

	if is_instance_valid(_core_mesh):
		if u < FLARE_THRESHOLD:
			_core_mesh.scale = Vector3.ONE * lerpf(0.16, 1.35, ease_in)
		else:
			var bu := clampf((u - FLARE_THRESHOLD) / maxf(1.0 - FLARE_THRESHOLD, 0.05), 0.0, 1.0)
			_core_mesh.scale = Vector3.ONE * lerpf(1.75, 0.40, bu)
			if _core_mat != null:
				_core_mat.albedo_color.a = lerpf(1.0, 0.0, bu * bu)
				_core_mat.emission_energy_multiplier = lerpf(4.8, 1.6, bu)

	if is_instance_valid(_glint_root) and _flare_fired:
		var gu := clampf((u - FLARE_THRESHOLD) / maxf(1.0 - FLARE_THRESHOLD, 0.05), 0.0, 1.0)
		var pop_s := sin(minf(gu * 1.15, 1.0) * PI)
		var sx := lerpf(0.45, 1.28, 1.0 - pow(1.0 - gu, 2.5))
		var sy := maxf(pop_s * 1.15, 0.18)
		if is_instance_valid(_glint_h):
			_glint_h.scale = Vector3(sx, sy, 1.0)
		if is_instance_valid(_glint_v):
			_glint_v.scale = Vector3(sy, sx * 0.92, 1.0)
		if _glint_mat != null:
			_glint_mat.albedo_color.a = clampf((1.0 - gu * gu) * 0.98, 0.0, 0.98)

	if is_instance_valid(_burst_ring) and _burst_mat != null:
		var bu2 := clampf((u - FLARE_THRESHOLD) / maxf(1.0 - FLARE_THRESHOLD, 0.05), 0.0, 1.0)
		var b_ease := 1.0 - pow(1.0 - bu2, 2.2)
		var b_sc := lerpf(0.35, _radius * 0.95, b_ease)
		_burst_ring.scale = Vector3(b_sc, 1.0, b_sc)
		_burst_mat.set_shader_parameter(&"progress", b_ease)
		_burst_mat.set_shader_parameter(&"fade", 1.0 - bu2 * bu2)

	if is_instance_valid(_flash_light):
		if u < FLARE_THRESHOLD:
			_flash_light.light_energy = lerpf(2.0, 6.2, ease_in)
		else:
			var bu3 := clampf((u - FLARE_THRESHOLD) / maxf(1.0 - FLARE_THRESHOLD, 0.05), 0.0, 1.0)
			_flash_light.light_energy = lerpf(8.8, 1.4, bu3)

	if _elapsed >= _duration + 0.04:
		set_physics_process(false)
		queue_free()


func _trigger_bright_flare() -> void:
	if is_instance_valid(_glint_root):
		_glint_root.visible = true
	var host: Node = get_parent() if get_parent() != null else self
	JarlSlashAftermath.spawn_anticipation_flare(host, global_position, _flare_size * 1.15, 0.18)
	JarlSlashAftermath.spawn_flash_light(host, global_position, 8.4, _radius * 4.8, 0.18, Color(0.48, 0.95, 1.0))

	# Vòng bừng sáng nhanh tỏa nhẹ ra từ tâm đúng khoảnh khắc tụ xong.
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.0, 2.0)
	_burst_mat = ShaderMaterial.new()
	_burst_mat.shader = SEAL_SHADER
	_burst_mat.set_shader_parameter(&"mode", 2)
	_burst_mat.set_shader_parameter(&"progress", 0.0)
	_burst_mat.set_shader_parameter(&"fade", 1.0)
	_burst_mat.set_shader_parameter(&"boost", 1.85)
	_burst_mat.set_shader_parameter(&"seed", randf_range(0.0, 12.0))

	_burst_ring = MeshInstance3D.new()
	_burst_ring.mesh = pm
	_burst_ring.material_override = _burst_mat
	_burst_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_burst_ring.rotation_degrees = Vector3(54.0, 0.0, 0.0)
	_burst_ring.scale = Vector3(0.35, 1.0, 0.35)
	add_child(_burst_ring)


func _sample_anchor_pos() -> Vector3:
	if _pos_fn.is_valid():
		var res: Variant = _pos_fn.call()
		if res is Vector3:
			return res as Vector3
	return global_position


static func _build_star_blade_mesh(width: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var hh := height * 0.5
	# Hình thoi sắc nhọn 4 đỉnh hướng +Z về phía camera cho tia sao lóe anime cực sắc.
	var left := Vector3(-hw, 0.0, 0.0)
	var right := Vector3(hw, 0.0, 0.0)
	var top := Vector3(0.0, hh, 0.0)
	var bot := Vector3(0.0, -hh, 0.0)
	st.add_vertex(left); st.add_vertex(right); st.add_vertex(top)
	st.add_vertex(left); st.add_vertex(bot); st.add_vertex(right)
	st.generate_normals()
	return st.commit()


static func _build_fallback_shard() -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.45, 0.14)
	return bm
