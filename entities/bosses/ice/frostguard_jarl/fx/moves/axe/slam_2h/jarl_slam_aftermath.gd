class_name JarlSlamAftermath
extends Node3D
## Dư chấn thuần hình ảnh (0 sát thương, 0 collider) cho 2H_slam:
## Chạy độc lập sau khi toàn bộ dải băng nổ vỡ để boss chuyển nhịp & thả cáo đúng lúc,
## khép mượt dải rãnh nứt cong + hố đập rìu và giữ làn khói lạnh bốc lên dọc đường nứt ~1.85s.

const SLASH_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/jarl_ice_slash.gdshader")
const CASCADE_DUR: float = 0.52
const CLOSE_DURATION: float = 0.85
const TOTAL_LIFE: float = 2.10

var _ribbon_mat: ShaderMaterial
var _light: OmniLight3D
var _fx: JarlIceFx
var _cascade_nodes: Array[Node3D] = []
var _cascade_cursor: int = 0
var _last_burst_pos: Vector3 = Vector3.INF
var _last_flourish_pos: Vector3 = Vector3.INF
var _flourish_count: int = 0
var _shard_count: int = 12
var _spread_speed: float = 5.2
var _elapsed: float = 0.0


## Vệt chém swing smear bổ dọc từ đỉnh đầu xuống điểm đập rìu của boss.
static func spawn_vertical_slam_smear(boss: Enemy, duration: float = 0.24) -> void:
	if not is_instance_valid(boss):
		return
	var host: Node = boss.get_parent() if boss.get_parent() != null else boss
	var smear := _VerticalSmearFx.new()
	host.add_child(smear)
	smear.global_position = boss.global_position + Vector3.UP * 0.15
	var fwd := boss.get_facing_direction()
	smear.rotation.y = atan2(fwd.x, fwd.z)
	smear.play(duration)


## Nhận bàn giao dải rãnh cong, đèn và (tuỳ chọn) các cụm băng còn lại để nổ vỡ lần lượt theo đường cong + khói lạnh.
func begin_aftermath(
	ribbon_mesh: MeshInstance3D,
	ribbon_mat: ShaderMaterial,
	light: OmniLight3D,
	path_points: PackedVector3Array,
	fissure_width: float,
	cascade_nodes: Array[Node3D] = [],
	fx: JarlIceFx = null,
	shard_count: int = 12,
	spread_speed: float = 5.2
) -> void:
	_ribbon_mat = ribbon_mat
	_light = light
	_fx = fx
	_shard_count = shard_count
	_spread_speed = spread_speed
	if is_instance_valid(ribbon_mesh):
		ribbon_mesh.reparent(self, true)
	if is_instance_valid(_light):
		_light.reparent(self, true)
	_cascade_nodes.clear()
	for cn: Node3D in cascade_nodes:
		if is_instance_valid(cn):
			cn.reparent(self, true)
			_cascade_nodes.append(cn)

	_spawn_curved_lingering_smoke(path_points, fissure_width)


func force_cancel() -> void:
	queue_free()


func _process(delta: float) -> void:
	_elapsed += delta
	# Nổ vỡ lần lượt các cụm băng dọc đường cong (gốc hố rìu -> đầu vệt) nếu được bàn giao ở nhánh không impale.
	if _cascade_cursor < _cascade_nodes.size():
		var wave_u := clampf(_elapsed / CASCADE_DUR, 0.0, 1.0)
		var target_idx := int(ceilf(wave_u * float(_cascade_nodes.size())))
		var host: Node = get_parent() if get_parent() != null else self
		while _cascade_cursor < mini(target_idx, _cascade_nodes.size()):
			var cn := _cascade_nodes[_cascade_cursor]
			_cascade_cursor += 1
			if not is_instance_valid(cn):
				continue
			var wpos := cn.global_position + Vector3.UP * 1.05
			cn.queue_free()
			if not _last_burst_pos.is_finite() or _last_burst_pos.distance_to(wpos) >= 1.75:
				if is_instance_valid(_fx):
					@warning_ignore("integer_division")
					_fx.spawn_shatter_burst(wpos, maxi(_shard_count / 2, 8), _spread_speed * 1.2, 1.1)
				_last_burst_pos = wpos
			if _flourish_count < 4 and (not _last_flourish_pos.is_finite() or _last_flourish_pos.distance_to(wpos) >= 3.2):
				JarlSlashAftermath.spawn_shatter_flourish(host, wpos - Vector3.UP * 0.45, 1.25, 0.92)
				_last_flourish_pos = wpos
				_flourish_count += 1

	var close_delay := 0.14 if not _cascade_nodes.is_empty() else 0.0
	var close_u := clampf((_elapsed - close_delay) / CLOSE_DURATION, 0.0, 1.0)
	if _ribbon_mat != null:
		_ribbon_mat.set_shader_parameter(&"close_progress", close_u)
		_ribbon_mat.set_shader_parameter(&"warning_progress", 1.0 - close_u)
	if is_instance_valid(_light):
		_light.light_energy = lerpf(3.2, 0.0, close_u)
	if _elapsed >= TOTAL_LIFE:
		queue_free()


func _spawn_curved_lingering_smoke(points: PackedVector3Array, width: float) -> void:
	if points.size() < 2:
		return
	var host: Node = get_parent() if get_parent() != null else self
	# Chia đường cong thành các đoạn ~3.5–4.5m để đặt cụm khói lạnh bám sát theo đúng khúc cua của vệt nứt.
	var seg_start: Vector3 = points[0]
	var accum: float = 0.0
	for i: int in range(1, points.size()):
		var cur: Vector3 = points[i]
		accum += points[i - 1].distance_to(cur)
		var is_last := (i == points.size() - 1)
		if accum >= 3.8 or is_last:
			var span := cur - seg_start
			span.y = 0.0
			var seg_len := maxf(span.length(), 1.2)
			var dir := span.normalized() if span.length_squared() > 0.001 else Vector3.BACK
			JarlSlashAftermath.spawn_lingering_frost_smoke(host, seg_start, dir, seg_len, maxf(width * 1.15, 1.8), 1.85)
			# Bổ sung sương lạnh bung tức thì lúc nổ vỡ để tạo khối mây tuyết mềm dọc toàn vệt cong.
			var puff := CPUParticles3D.new()
			puff.one_shot = true
			puff.explosiveness = 0.88
			puff.amount = clampi(int(seg_len * 3.0), 8, 18)
			puff.lifetime = 1.15
			var qm := QuadMesh.new()
			qm.size = Vector2(1.35, 1.35)
			puff.mesh = qm
			puff.material_override = JarlIceFx.get_snow_material()
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			puff.emission_box_extents = Vector3(maxf(width * 0.48, 0.75), 0.25, seg_len * 0.48)
			puff.direction = Vector3.UP
			puff.spread = 54.0
			puff.initial_velocity_min = 1.1
			puff.initial_velocity_max = 3.2
			puff.gravity = Vector3(0.0, 0.22, 0.0)
			puff.scale_amount_min = 0.85
			puff.scale_amount_max = 1.85
			add_child(puff)
			puff.global_position = seg_start + dir * (seg_len * 0.5) + Vector3.UP * 0.4
			puff.rotation.y = atan2(dir.x, dir.z)
			puff.emitting = true
			seg_start = cur
			accum = 0.0


class _VerticalSmearFx extends Node3D:
	var _mat: ShaderMaterial
	var _elapsed: float = 0.0
	var _dur: float = 0.24

	func play(dur: float) -> void:
		_dur = maxf(dur, 0.08)
		var mi := MeshInstance3D.new()
		mi.mesh = JarlSlamMeshes.build_vertical_slam_smear_mesh(4.6, 4.8, 1.85)
		_mat = ShaderMaterial.new()
		_mat.shader = JarlSlamAftermath.SLASH_SHADER
		_mat.set_shader_parameter(&"mode", 1)
		_mat.set_shader_parameter(&"intensity", 2.3)
		_mat.set_shader_parameter(&"seed", randf_range(0.0, 20.0))
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

	func _process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / _dur, 0.0, 1.0)
		_mat.set_shader_parameter(&"progress", u)
		if u >= 1.0:
			queue_free()
