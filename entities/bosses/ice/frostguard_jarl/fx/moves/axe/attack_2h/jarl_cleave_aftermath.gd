class_name JarlCleaveAftermath
extends Node3D
## Dư chấn thuần hình ảnh (0 sát thương, 0 collider) cho 2H_attack:
## Chạy độc lập sau khi lưỡi chém trời cày hết vệt để boss thu rìu đúng nhịp,
## giữ rãnh xẻ đất + vảy băng dựng rạn sáng -> vỡ đồng loạt + khói lạnh mù mịt ~2.1s.

const SLASH_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/jarl_ice_slash.gdshader")
const CASCADE_START: float = 0.34
const CASCADE_DUR: float = 0.52
const CLOSE_START: float = 0.42
const CLOSE_END: float = 1.42
const TOTAL_LIFE: float = 2.25

var _fx: JarlIceFx
var _gouge_mat: ShaderMaterial
var _blade_mat: ShaderMaterial
var _plow_mat: ShaderMaterial
var _blade_node: Node3D
var _slabs_holder: Node3D
var _slab_mat: ShaderMaterial
var _slab_entries: Array[Dictionary] = []
var _slab_cursor: int = 0
var _last_burst_dist: float = -10.0
var _last_flourish_dist: float = -10.0
var _flourish_count: int = 0
var _smoke_spawned: bool = false
var _light: OmniLight3D
var _start_pt: Vector3 = Vector3.ZERO
var _dir: Vector3 = Vector3.BACK
var _length: float = 18.0
var _width: float = 4.5
var _shard_count: int = 16
var _spread_speed: float = 5.2
var _elapsed: float = 0.0


## Vệt chém swing smear chéo từ trên cao xuống gần sàn theo cú bổ rìu 2H của boss.
static func spawn_2h_swing_smear(boss: Enemy, duration: float = 0.28) -> void:
	if not is_instance_valid(boss):
		return
	var host: Node = boss.get_parent() if boss.get_parent() != null else boss
	var smear := _DiagonalSmearFx.new()
	host.add_child(smear)
	smear.global_position = boss.global_position + Vector3.UP * 1.45
	var fwd := boss.get_facing_direction()
	smear.rotation.y = atan2(fwd.x, fwd.z)
	smear.play(duration)


## Nhận bàn giao trực tiếp các mesh hình ảnh (rãnh xẻ đất, vảy băng dựng bờ, lưỡi trời) để trình diễn dư chấn độc lập.
func begin_aftermath(
	fx: JarlIceFx,
	gouge_mesh: MeshInstance3D,
	gouge_mat: ShaderMaterial,
	slabs_holder: Node3D,
	slab_mat: ShaderMaterial,
	blade_node: Node3D,
	blade_mat: ShaderMaterial,
	plow_mat: ShaderMaterial,
	light: OmniLight3D,
	start_pt: Vector3,
	dir: Vector3,
	length: float,
	width: float,
	shard_count: int,
	spread_speed: float
) -> void:
	_fx = fx
	_gouge_mat = gouge_mat
	_slabs_holder = slabs_holder
	_slab_mat = slab_mat
	_blade_node = blade_node
	_blade_mat = blade_mat
	_plow_mat = plow_mat
	_light = light
	_start_pt = start_pt
	_dir = dir
	_length = length
	_width = width
	_shard_count = shard_count
	_spread_speed = spread_speed

	if is_instance_valid(gouge_mesh):
		gouge_mesh.reparent(self, true)
	if is_instance_valid(_slabs_holder):
		_slabs_holder.reparent(self, true)
		_slab_entries.clear()
		for child: Node in _slabs_holder.get_children():
			var mi := child as MeshInstance3D
			if mi != null:
				var d_along := maxf((mi.global_position - _start_pt).dot(_dir), 0.0)
				_slab_entries.append({"node": mi, "dist": d_along})
		# Sắp thứ tự xuôi chiều lưỡi chém (start_pt -> end_pt) để vảy băng vỡ lần lượt theo sóng.
		_slab_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))
	if is_instance_valid(_blade_node):
		_blade_node.reparent(self, true)
	if is_instance_valid(_light):
		_light.reparent(self, true)


func force_cancel() -> void:
	queue_free()


func _process(delta: float) -> void:
	_elapsed += delta
	# 1. Lưỡi chém trời tan ngược lên cao trong 0.28s đầu sau khi hoàn tất nhát rạch.
	if is_instance_valid(_blade_node):
		var blade_u := clampf(_elapsed / 0.28, 0.0, 1.0)
		if _blade_mat != null:
			_blade_mat.set_shader_parameter(&"fade", 1.0 - blade_u)
		if _plow_mat != null:
			_plow_mat.set_shader_parameter(&"dissolve", blade_u)
		_blade_node.position.y = lerpf(0.0, 4.5, blade_u * blade_u)
		_blade_node.scale.x = lerpf(1.0, 0.18, blade_u)
		if blade_u >= 1.0:
			_blade_node.visible = false

	# 2. Vảy băng dựng bờ rãnh nứt sáng rực trong 0.34s rồi vỡ lần lượt theo sóng từ đầu tới cuối rãnh.
	if _slab_mat != null:
		var crack_u := clampf(_elapsed / CASCADE_START, 0.0, 1.0)
		_slab_mat.set_shader_parameter(&"crack_intensity", crack_u)
		_slab_mat.set_shader_parameter(&"glow_boost", 0.4 + crack_u * 2.4)
	if _elapsed >= CASCADE_START:
		var wave_u := clampf((_elapsed - CASCADE_START) / CASCADE_DUR, 0.0, 1.0)
		var wave_dist := wave_u * (_length + 0.8)
		_advance_slab_cascade(wave_dist)
		if not _smoke_spawned and wave_u >= 0.20:
			_spawn_aftermath_smoke()

	# 3. Rãnh xẻ đất nguội dần và khép gọn nối đuôi theo sóng vỡ băng.
	if _gouge_mat != null:
		var close_u := clampf((_elapsed - CLOSE_START) / maxf(CLOSE_END - CLOSE_START, 0.1), 0.0, 1.0)
		_gouge_mat.set_shader_parameter(&"close_progress", close_u)
		if is_instance_valid(_light):
			_light.light_energy = lerpf(4.8, 0.0, clampf(_elapsed / CLOSE_END, 0.0, 1.0))

	if _elapsed >= TOTAL_LIFE:
		queue_free()


func _advance_slab_cascade(wave_dist: float) -> void:
	var host: Node = get_parent() if get_parent() != null else self
	while _slab_cursor < _slab_entries.size() and float(_slab_entries[_slab_cursor]["dist"]) <= wave_dist:
		var entry: Dictionary = _slab_entries[_slab_cursor]
		var mi := entry["node"] as MeshInstance3D
		var s_dist := float(entry["dist"])
		_slab_cursor += 1
		if not is_instance_valid(mi):
			continue
		var wpos := mi.global_position + Vector3.UP * 0.75
		mi.visible = false
		if s_dist - _last_burst_dist >= 2.0:
			var center_w := _start_pt + _dir * minf(s_dist, _length) + Vector3.UP * 0.80
			if is_instance_valid(_fx):
				@warning_ignore("integer_division")
				_fx.spawn_shatter_burst(center_w, maxi(_shard_count / 2, 8), _spread_speed * 1.18, 1.12)
			_last_burst_dist = s_dist
		if _flourish_count < 4 and s_dist - _last_flourish_dist >= 3.6:
			JarlSlashAftermath.spawn_shatter_flourish(host, wpos - Vector3.UP * 0.3, 1.35, 1.05)
			_last_flourish_dist = s_dist
			_flourish_count += 1


func _spawn_aftermath_smoke() -> void:
	_smoke_spawned = true
	var host: Node = get_parent() if get_parent() != null else self
	# Bung lớp sương tuyết mềm + lớp khói lạnh bốc lên suốt ~1.95s dọc rãnh 18m.
	var burst_mist := CPUParticles3D.new()
	burst_mist.one_shot = true
	burst_mist.explosiveness = 0.82
	burst_mist.amount = clampi(int(_length * 2.0), 18, 38)
	burst_mist.lifetime = 1.25
	var qm := QuadMesh.new()
	qm.size = Vector2(1.4, 1.4)
	burst_mist.mesh = qm
	burst_mist.material_override = JarlIceFx.get_snow_material()
	burst_mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burst_mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	burst_mist.emission_box_extents = Vector3(_width * 0.50, 0.25, _length * 0.48)
	var mid_pt := _start_pt + _dir * (_length * 0.5) + Vector3.UP * 0.45
	burst_mist.direction = Vector3.UP
	burst_mist.spread = 54.0
	burst_mist.initial_velocity_min = 1.2
	burst_mist.initial_velocity_max = 3.4
	burst_mist.gravity = Vector3(0.0, 0.2, 0.0)
	burst_mist.scale_amount_min = 0.85
	burst_mist.scale_amount_max = 1.85
	add_child(burst_mist)
	burst_mist.global_position = mid_pt
	burst_mist.rotation.y = atan2(_dir.x, _dir.z)
	burst_mist.emitting = true
	JarlSlashAftermath.spawn_lingering_frost_smoke(host, _start_pt, _dir, _length, _width * 1.25, 1.95)


class _DiagonalSmearFx extends Node3D:
	var _mat: ShaderMaterial
	var _elapsed: float = 0.0
	var _dur: float = 0.28

	func play(dur: float) -> void:
		_dur = maxf(dur, 0.08)
		var mi := MeshInstance3D.new()
		mi.mesh = JarlCleaveMeshes.build_2h_diagonal_smear_mesh(3.9, 2.6, 1.75)
		_mat = ShaderMaterial.new()
		_mat.shader = JarlCleaveAftermath.SLASH_SHADER
		_mat.set_shader_parameter(&"mode", 1)
		_mat.set_shader_parameter(&"intensity", 2.35)
		_mat.set_shader_parameter(&"seed", randf_range(0.0, 20.0))
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

		var mi2 := MeshInstance3D.new()
		mi2.mesh = mi.mesh
		mi2.material_override = _mat
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi2.position = Vector3(0.14, 0.14, 0.10)
		mi2.scale = Vector3(1.06, 1.04, 1.06)
		add_child(mi2)

	func _process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / _dur, 0.0, 1.0)
		_mat.set_shader_parameter(&"progress", u)
		if u >= 1.0:
			queue_free()
