class_name JarlSlashAftermath
extends RefCounted
## Tập hợp hiệu ứng băng cách điệu đa tầng dùng cho 1H_slash (và tái sử dụng cho vũ khí/chiêu sau):
## Wall Ice Splash áp pháp tuyến tường, Sóng xung kích tia băng, Vòng ấn kết tinh + tia sao 4 cánh,
## Swing Smear quanh cánh tay và Dư chấn dải lạnh chữ S + sao lấp lánh.

const IMPACT_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/jarl_ice_impact.gdshader")
const SLASH_SHADER := preload("res://entities/bosses/ice/frostguard_jarl/fx/shaders/jarl_ice_slash.gdshader")


## Vụ nổ băng áp mặt tường khi lưỡi sóng chạm tường (Splash FBM + 2 vòng xung kích + mảnh văng dội tường + OmniLight).
static func spawn_wall_ice_splash(parent: Node, pos: Vector3, wall_normal: Vector3, width: float, fx: JarlIceFx = null) -> void:
	if not is_instance_valid(parent):
		return
	var nrm := Vector3(wall_normal.x, 0.0, wall_normal.z).normalized()
	if nrm.is_zero_approx():
		nrm = Vector3.FORWARD

	# 1. Mảng băng tuyết bung bẹt áp sát mặt tường (effect == 2), trải rộng theo bề ngang tường để cân chiều cao bờ đá.
	var splash := _ImpactQuadFx.new()
	parent.add_child(splash)
	splash.global_position = pos + nrm * 0.14 + Vector3.UP * 1.05
	splash.look_at(splash.global_position + nrm, Vector3.UP, true)
	splash.play(2, Vector2(maxf(width * 1.55, 4.4), 2.55), 0.44, 1.5)

	# 2. Vòng sóng xung kích tia băng trên mặt sàn + vòng vừa tầm tường áp theo pháp tuyến tường.
	spawn_shockwave_v2(parent, Vector3(pos.x, 0.06, pos.z) + nrm * 0.25, 0.40, maxf(width * 0.95, 3.0), 0.34, Vector3.UP)
	spawn_shockwave_v2(parent, pos + nrm * 0.22 + Vector3.UP * 0.85, 0.25, maxf(width * 0.56, 1.85), 0.28, nrm)

	# 3. Tia sao 4 cánh lóe gắt + đèn OmniLight chớp lạnh tại điểm va tường.
	spawn_anticipation_flare(parent, pos + nrm * 0.28 + Vector3.UP * 0.95, 1.9, 0.20)
	spawn_flash_light(parent, pos + nrm * 0.65 + Vector3.UP * 1.2, 4.6, 8.0, 0.26)

	# 4. Mảnh tinh thể dội bật ngược khỏi tường + lớp sương tuyết bay tạt.
	if is_instance_valid(fx):
		fx.spawn_directional_shatter(pos + nrm * 0.35 + Vector3.UP * 0.95, nrm, 16, 7.2, 1.15)


## Sóng xung kích băng 2 tầng + 12 tia băng xuyên tâm thay thế hoàn toàn CylinderMesh trơn.
static func spawn_shockwave_v2(parent: Node, pos: Vector3, start_r: float, end_r: float, dur: float, up_normal: Vector3 = Vector3.UP) -> void:
	if not is_instance_valid(parent):
		return
	var ring := _ShockwaveV2.new()
	parent.add_child(ring)
	ring.global_position = pos
	var n := up_normal.normalized()
	if n.is_zero_approx():
		n = Vector3.UP
	if absf(n.y) < 0.98:
		ring.look_at(pos + n, Vector3.UP, true)
		ring.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	ring.play(start_r, end_r, dur)


## Vòng ấn lục giác tụ băng xoay quanh socket tay khi gồng + tia sao băng 4 cánh & chớp đèn lúc hoàn tất.
static func spawn_conjure_halo(socket: Node3D, duration: float) -> void:
	if not is_instance_valid(socket):
		return
	var halo := _ConjureHaloFx.new()
	socket.add_child(halo)
	halo.play(maxf(duration, 0.14))


## Tia sao băng 4 cánh chớp sáng sắc nét.
static func spawn_anticipation_flare(parent: Node, pos: Vector3, size: float, dur: float) -> void:
	if not is_instance_valid(parent):
		return
	var flare := _StarFlareFx.new()
	parent.add_child(flare)
	flare.global_position = pos
	flare.play(size, dur)


## Dải khí lạnh chữ S xoắn bốc lên + chùm sao băng 4 cánh lấp lánh khi vỡ dao hoặc vỡ gai băng.
static func spawn_shatter_flourish(parent: Node, pos: Vector3, scale_val: float = 1.0, dur: float = 0.65) -> void:
	if not is_instance_valid(parent):
		return
	var node := _ShatterFlourishFx.new()
	parent.add_child(node)
	node.global_position = pos
	node.play(scale_val, dur)


## Vệt chém swing smear cong ôm theo cú vung tay phải -> trái gắn vào boss lúc phóng 1H_slash.
static func spawn_swing_smear(boss: Enemy, duration: float = 0.24, radius: float = 3.15, arc_rad: float = 2.45) -> void:
	if not is_instance_valid(boss):
		return
	var host: Node = boss.get_parent() if boss.get_parent() != null else boss
	var smear := _SwingSmearFx.new()
	host.add_child(smear)
	smear.global_position = boss.global_position + Vector3.UP * 1.25
	var fwd := boss.get_facing_direction()
	smear.rotation.y = atan2(fwd.x, fwd.z)
	smear.play(duration, radius, arc_rad)


## Đèn chớp lạnh ngắn rọi lên nền sàn tối và giáp boss tại điểm kích hoạt/va chạm.
static func spawn_flash_light(parent: Node, pos: Vector3, peak_energy: float, light_range: float, dur: float, col: Color = Color(0.32, 0.86, 1.0)) -> void:
	if not is_instance_valid(parent):
		return
	var light_fx := _FlashLightFx.new()
	parent.add_child(light_fx)
	light_fx.global_position = pos
	light_fx.play(peak_energy, light_range, dur, col)


## Khói lạnh & sương băng bốc lên lững lờ tồn tại lâu hơn sau khi khe/dải băng tan biến (thuần hình ảnh, 0 sát thương).
static func spawn_lingering_frost_smoke(parent: Node, origin: Vector3, dir: Vector3, length: float, width: float, dur: float = 1.9) -> void:
	if not is_instance_valid(parent):
		return
	var smoke := _LingeringSmokeFx.new()
	parent.add_child(smoke)
	var flat_d := Vector3(dir.x, 0.0, dir.z).normalized()
	if flat_d.is_zero_approx():
		flat_d = Vector3.BACK
	smoke.global_position = Vector3(origin.x, 0.0, origin.z)
	smoke.rotation.y = atan2(flat_d.x, flat_d.z)
	smoke.play(maxf(length, 1.5), maxf(width, 1.2), maxf(dur, 0.8))


## Dư chấn tan vỡ lần lượt theo sóng (gốc -> tường) cho 1H_slash, thuần hình ảnh (0 sát thương, 0 collider).
static func spawn_cascade_rift_aftermath(
	parent: Node,
	rift_xform: Transform3D,
	origin: Vector3,
	dir: Vector3,
	length: float,
	width: float,
	cluster_mms: Array[MultiMeshInstance3D],
	cluster_records: Array[Dictionary],
	cluster_mat: ShaderMaterial,
	rim_container: Node3D,
	rift_mesh: MeshInstance3D,
	rift_mat: ShaderMaterial,
	light: OmniLight3D,
	fx: JarlIceFx,
	shard_count: int,
	spread_speed: float
) -> void:
	if not is_instance_valid(parent):
		return
	var node := _CascadeRiftAftermath.new()
	node.name = "JarlSlashCascadeAftermath"
	parent.add_child(node)
	node.top_level = true
	node.global_transform = rift_xform
	node.begin(
		origin, dir, length, width,
		cluster_mms, cluster_records, cluster_mat,
		rim_container, rift_mesh, rift_mat, light,
		fx, shard_count, spread_speed
	)


# ---------- Các node hiệu ứng nhẹ tự giải phóng ----------

class _ImpactQuadFx extends Node3D:
	var _mat: ShaderMaterial
	var _elapsed: float = 0.0
	var _dur: float = 0.4

	func play(effect_id: int, quad_size: Vector2, dur: float, intensity: float) -> void:
		_dur = maxf(dur, 0.06)
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = quad_size
		mi.mesh = qm
		_mat = ShaderMaterial.new()
		_mat.shader = JarlSlashAftermath.IMPACT_SHADER
		_mat.set_shader_parameter(&"effect", effect_id)
		_mat.set_shader_parameter(&"intensity", intensity)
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


class _ShockwaveV2 extends Node3D:
	var _mi: MeshInstance3D
	var _mat: ShaderMaterial
	var _elapsed: float = 0.0
	var _dur: float = 0.35
	var _r0: float = 0.4
	var _r1: float = 3.0

	func play(r0: float, r1: float, dur: float) -> void:
		_r0 = maxf(r0, 0.1)
		_r1 = maxf(r1, _r0 + 0.2)
		_dur = maxf(dur, 0.06)
		_mi = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(2.0, 2.0)
		_mi.mesh = pm
		_mat = ShaderMaterial.new()
		_mat.shader = JarlSlashAftermath.IMPACT_SHADER
		_mat.set_shader_parameter(&"effect", 1)
		_mat.set_shader_parameter(&"intensity", 1.35)
		_mat.set_shader_parameter(&"seed", randf_range(0.0, 20.0))
		_mi.material_override = _mat
		_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mi)
		_mi.scale = Vector3(_r0, 1.0, _r0)

	func _process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / _dur, 0.0, 1.0)
		var r := lerpf(_r0, _r1, 1.0 - pow(1.0 - u, 2.2))
		_mi.scale = Vector3(r, 1.0, r)
		_mat.set_shader_parameter(&"progress", u)
		if u >= 1.0:
			queue_free()


class _ConjureHaloFx extends Node3D:
	var _ring_mat: ShaderMaterial
	var _ring_node: MeshInstance3D
	var _flare_mat: ShaderMaterial
	var _flare_node: MeshInstance3D
	var _light: OmniLight3D
	var _elapsed: float = 0.0
	var _dur: float = 0.55
	var _flare_dur: float = 0.22

	func play(dur: float) -> void:
		_dur = maxf(dur, 0.12)
		_ring_node = MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2.15, 2.15)
		_ring_node.mesh = qm
		_ring_mat = ShaderMaterial.new()
		_ring_mat.shader = JarlSlashAftermath.IMPACT_SHADER
		_ring_mat.set_shader_parameter(&"effect", 0)
		_ring_mat.set_shader_parameter(&"deep_color", Color(0.02, 0.28, 0.88, 1.0))
		_ring_mat.set_shader_parameter(&"body_color", Color(0.14, 0.78, 1.0, 1.0))
		_ring_mat.set_shader_parameter(&"intensity", 2.35)
		_ring_mat.set_shader_parameter(&"seed", randf_range(0.0, 15.0))
		_ring_node.material_override = _ring_mat
		_ring_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring_node.position = Vector3(0.0, 0.55, 0.0)
		add_child(_ring_node)

		# Vòng thứ hai xoay vuông góc để nhìn thấy ấn tuyết rõ ở cả góc chính diện lẫn bên hông.
		var ring_cross := MeshInstance3D.new()
		ring_cross.mesh = qm
		ring_cross.material_override = _ring_mat
		ring_cross.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring_cross.rotation.x = PI * 0.5
		_ring_node.add_child(ring_cross)

		_flare_node = MeshInstance3D.new()
		var fm := QuadMesh.new()
		fm.size = Vector2(1.85, 1.85)
		_flare_node.mesh = fm
		_flare_mat = ShaderMaterial.new()
		_flare_mat.shader = JarlSlashAftermath.IMPACT_SHADER
		_flare_mat.set_shader_parameter(&"effect", 3)
		_flare_mat.set_shader_parameter(&"intensity", 2.3)
		_flare_node.material_override = _flare_mat
		_flare_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flare_node.position = Vector3(0.0, 0.45, 0.0)
		_flare_node.visible = false
		add_child(_flare_node)

		var flare_cross := MeshInstance3D.new()
		flare_cross.mesh = fm
		flare_cross.material_override = _flare_mat
		flare_cross.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flare_cross.rotation.y = PI * 0.5
		_flare_node.add_child(flare_cross)

		_light = OmniLight3D.new()
		_light.light_color = Color(0.28, 0.84, 1.0)
		_light.omni_range = 5.5
		_light.light_energy = 0.0
		_light.shadow_enabled = false
		add_child(_light)

	func _process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / _dur, 0.0, 1.0)
		_ring_mat.set_shader_parameter(&"progress", u)
		_ring_node.rotation.y += delta * 2.4
		_ring_node.scale = Vector3.ONE * lerpf(1.25, 0.65, u)

		if _elapsed < _dur:
			_light.light_energy = lerpf(0.6, 3.2, u * u)
			return

		_ring_node.visible = false
		_flare_node.visible = true
		var fu := clampf((_elapsed - _dur) / _flare_dur, 0.0, 1.0)
		_flare_mat.set_shader_parameter(&"progress", fu)
		_flare_node.scale = Vector3.ONE * lerpf(0.65, 1.35, sin(fu * PI))
		_light.light_energy = lerpf(4.2, 0.0, fu)
		if fu >= 1.0:
			queue_free()


class _StarFlareFx extends Node3D:
	var _mat: ShaderMaterial
	var _elapsed: float = 0.0
	var _dur: float = 0.24

	func play(size: float, dur: float) -> void:
		_dur = maxf(dur, 0.06)
		var qm := QuadMesh.new()
		qm.size = Vector2(size, size)
		_mat = ShaderMaterial.new()
		_mat.shader = JarlSlashAftermath.IMPACT_SHADER
		_mat.set_shader_parameter(&"effect", 3)
		_mat.set_shader_parameter(&"intensity", 2.35)
		_mat.set_shader_parameter(&"seed", randf_range(0.0, 10.0))
		for rot: Vector3 in [Vector3.ZERO, Vector3(0.0, PI * 0.5, 0.0), Vector3(PI * 0.5, 0.0, 0.0)]:
			var mi := MeshInstance3D.new()
			mi.mesh = qm
			mi.material_override = _mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.rotation = rot
			add_child(mi)

	func _process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / _dur, 0.0, 1.0)
		_mat.set_shader_parameter(&"progress", u)
		scale = Vector3.ONE * lerpf(0.7, 1.25, sin(u * PI))
		if u >= 1.0:
			queue_free()


class _ShatterFlourishFx extends Node3D:
	var _ribbon_mat: ShaderMaterial
	var _glint_mat: ShaderMaterial
	var _elapsed: float = 0.0
	var _dur: float = 0.65

	func play(scale_val: float, dur: float) -> void:
		_dur = maxf(dur, 0.15)
		scale = Vector3.ONE * maxf(scale_val, 0.2)
		var seed_v := randf_range(0.0, 20.0)

		var ribbons := MeshInstance3D.new()
		ribbons.mesh = JarlSlashMeshes.get_shatter_ribbons_mesh()
		_ribbon_mat = ShaderMaterial.new()
		_ribbon_mat.shader = JarlSlashAftermath.IMPACT_SHADER
		_ribbon_mat.set_shader_parameter(&"effect", 4)
		_ribbon_mat.set_shader_parameter(&"intensity", 1.75)
		_ribbon_mat.set_shader_parameter(&"seed", seed_v)
		ribbons.material_override = _ribbon_mat
		ribbons.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ribbons)

		var glints := MeshInstance3D.new()
		glints.mesh = JarlSlashMeshes.get_glint_cluster_mesh()
		_glint_mat = ShaderMaterial.new()
		_glint_mat.shader = JarlSlashAftermath.IMPACT_SHADER
		_glint_mat.set_shader_parameter(&"effect", 3)
		_glint_mat.set_shader_parameter(&"intensity", 2.1)
		_glint_mat.set_shader_parameter(&"seed", seed_v + 4.2)
		glints.material_override = _glint_mat
		glints.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glints)

	func _process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / _dur, 0.0, 1.0)
		_ribbon_mat.set_shader_parameter(&"progress", u)
		_glint_mat.set_shader_parameter(&"progress", u)
		if u >= 1.0:
			queue_free()


class _SwingSmearFx extends Node3D:
	var _mat: ShaderMaterial
	var _elapsed: float = 0.0
	var _dur: float = 0.24

	func play(dur: float, radius: float, arc_rad: float) -> void:
		_dur = maxf(dur, 0.08)
		var mi := MeshInstance3D.new()
		mi.mesh = JarlSlashMeshes.build_swing_smear_mesh(radius, arc_rad, 1.35)
		_mat = ShaderMaterial.new()
		_mat.shader = JarlSlashAftermath.SLASH_SHADER
		_mat.set_shader_parameter(&"mode", 1)
		_mat.set_shader_parameter(&"intensity", 2.1)
		_mat.set_shader_parameter(&"seed", randf_range(0.0, 15.0))
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

		# Lớp phụ mảnh nâng nhẹ để nhìn rõ đường vung ở góc top-down 45 độ.
		var mi2 := MeshInstance3D.new()
		mi2.mesh = mi.mesh
		mi2.material_override = _mat
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi2.position.y = 0.18
		mi2.scale = Vector3(1.06, 1.0, 1.06)
		add_child(mi2)

	func _process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / _dur, 0.0, 1.0)
		_mat.set_shader_parameter(&"progress", u)
		if u >= 1.0:
			queue_free()


class _FlashLightFx extends Node3D:
	var _light: OmniLight3D
	var _peak: float = 4.0
	var _elapsed: float = 0.0
	var _dur: float = 0.25

	func play(peak_energy: float, light_range: float, dur: float, col: Color) -> void:
		_peak = peak_energy
		_dur = maxf(dur, 0.05)
		_light = OmniLight3D.new()
		_light.light_color = col
		_light.omni_range = light_range
		_light.light_energy = _peak
		_light.shadow_enabled = false
		add_child(_light)

	func _process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / _dur, 0.0, 1.0)
		_light.light_energy = _peak * pow(1.0 - u, 1.8)
		if u >= 1.0:
			queue_free()


class _LingeringSmokeFx extends Node3D:
	var _low_mat: StandardMaterial3D
	var _rise_mat: StandardMaterial3D
	var _elapsed: float = 0.0
	var _dur: float = 1.9

	func play(length: float, width: float, dur: float) -> void:
		_dur = maxf(dur, 0.8)
		# Tầng 1: Khói băng lạnh bốc chậm lên cao dọc toàn tuyến (tồn tại lâu rồi mờ dần tự nhiên).
		var rising := CPUParticles3D.new()
		rising.one_shot = true
		rising.explosiveness = 0.42
		rising.amount = clampi(int(length * 3.4), 24, 68)
		rising.lifetime = _dur * 0.88
		var qm_r := QuadMesh.new()
		qm_r.size = Vector2(1.25, 1.25)
		rising.mesh = qm_r
		_rise_mat = JarlIceFx.get_snow_material().duplicate() as StandardMaterial3D
		_rise_mat.albedo_color = Color(0.76, 0.95, 1.0, 0.52)
		rising.material_override = _rise_mat
		rising.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rising.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		rising.emission_box_extents = Vector3(width * 0.44, 0.25, length * 0.48)
		rising.position = Vector3(0.0, 0.30, length * 0.5)
		rising.direction = Vector3.UP
		rising.spread = 36.0
		rising.initial_velocity_min = 0.75
		rising.initial_velocity_max = 1.95
		rising.gravity = Vector3(0.0, 0.28, 0.0)
		rising.scale_amount_min = 0.75
		rising.scale_amount_max = 1.85
		add_child(rising)
		rising.emitting = true

		# Tầng 2: Sương xanh lạnh là là mặt băng tan chậm phía dưới.
		var low_fog := CPUParticles3D.new()
		low_fog.one_shot = true
		low_fog.explosiveness = 0.65
		low_fog.amount = clampi(int(length * 1.8), 14, 38)
		low_fog.lifetime = _dur * 0.92
		var qm_l := QuadMesh.new()
		qm_l.size = Vector2(1.45, 1.45)
		low_fog.mesh = qm_l
		_low_mat = JarlIceFx.get_snow_material().duplicate() as StandardMaterial3D
		_low_mat.albedo_color = Color(0.32, 0.78, 1.0, 0.28)
		low_fog.material_override = _low_mat
		low_fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		low_fog.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		low_fog.emission_box_extents = Vector3(width * 0.48, 0.10, length * 0.48)
		low_fog.position = Vector3(0.0, 0.18, length * 0.5)
		low_fog.direction = Vector3.UP
		low_fog.spread = 75.0
		low_fog.initial_velocity_min = 0.25
		low_fog.initial_velocity_max = 0.85
		low_fog.gravity = Vector3(0.0, 0.12, 0.0)
		low_fog.scale_amount_min = 0.9
		low_fog.scale_amount_max = 1.9
		add_child(low_fog)
		low_fog.emitting = true

	func _process(delta: float) -> void:
		_elapsed += delta
		var u := clampf(_elapsed / _dur, 0.0, 1.0)
		# Giữ rõ khói ở nửa đầu rồi tan mềm hoàn toàn về 0 trong nửa sau.
		var fade := 1.0 - smoothstep_f(0.48, 1.0, u)
		_rise_mat.albedo_color.a = 0.52 * fade
		_low_mat.albedo_color.a = 0.34 * fade
		if u >= 1.0:
			queue_free()

	static func smoothstep_f(e0: float, e1: float, x: float) -> float:
		var t := clampf((x - e0) / maxf(e1 - e0, 0.0001), 0.0, 1.0)
		return t * t * (3.0 - 2.0 * t)


class _CascadeRiftAftermath extends Node3D:
	const CASCADE_DUR: float = 0.50
	const CLOSE_START: float = 0.16
	const CLOSE_DUR: float = 0.68
	const TOTAL_LIFE: float = 1.05

	var _origin: Vector3 = Vector3.ZERO
	var _dir: Vector3 = Vector3.BACK
	var _length: float = 10.0
	var _width: float = 5.0
	var _cluster_mms: Array[MultiMeshInstance3D] = []
	var _records: Array[Dictionary] = []
	var _rim_items: Array[Node3D] = []
	var _cluster_mat: ShaderMaterial
	var _rift_mat: ShaderMaterial
	var _light: OmniLight3D
	var _fx: JarlIceFx
	var _shard_count: int = 12
	var _spread_speed: float = 5.2
	var _elapsed: float = 0.0
	var _rec_cursor: int = 0
	var _rim_cursor: int = 0
	var _next_burst_z: float = 0.4
	var _last_flourish_z: float = -10.0
	var _flourish_count: int = 0
	var _smoke_spawned: bool = false

	func begin(
		origin: Vector3,
		dir: Vector3,
		length: float,
		width: float,
		cluster_mms: Array[MultiMeshInstance3D],
		cluster_records: Array[Dictionary],
		cluster_mat: ShaderMaterial,
		rim_container: Node3D,
		rift_mesh: MeshInstance3D,
		rift_mat: ShaderMaterial,
		light: OmniLight3D,
		fx: JarlIceFx,
		shard_count: int,
		spread_speed: float
	) -> void:
		_origin = origin
		_dir = dir
		_length = maxf(length, 1.2)
		_width = maxf(width, 1.2)
		_cluster_mat = cluster_mat
		_rift_mat = rift_mat
		_light = light
		_fx = fx
		_shard_count = shard_count
		_spread_speed = spread_speed

		for mmi: MultiMeshInstance3D in cluster_mms:
			if is_instance_valid(mmi):
				mmi.reparent(self, false)
				_cluster_mms.append(mmi)
		if is_instance_valid(rim_container):
			rim_container.reparent(self, false)
			for child: Node in rim_container.get_children():
				if child is Node3D:
					_rim_items.append(child as Node3D)
			_rim_items.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.z < b.position.z)
		if is_instance_valid(rift_mesh):
			rift_mesh.reparent(self, false)
		if is_instance_valid(_light):
			_light.reparent(self, false)

		_records = cluster_records.duplicate()
		_records.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["z"]) < float(b["z"]))
		_next_burst_z = minf(0.8, _length * 0.12)

	func _process(delta: float) -> void:
		_elapsed += delta
		var wave_u := clampf(_elapsed / CASCADE_DUR, 0.0, 1.0)
		var wave_z := wave_u * (_length + 0.6)
		if _cluster_mat != null:
			_cluster_mat.set_shader_parameter(&"crack_intensity", 1.0)
			_cluster_mat.set_shader_parameter(&"glow_boost", 2.4)

		# Ẩn từng cụm tinh thể theo sóng dọc trục +Z (từ gần boss ra tới tường).
		var zero_xf := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -40.0, 0.0))
		while _rec_cursor < _records.size() and float(_records[_rec_cursor]["z"]) <= wave_z:
			var rec: Dictionary = _records[_rec_cursor]
			var mmi_idx: int = int(rec["mmi_idx"])
			if mmi_idx >= 0 and mmi_idx < _cluster_mms.size():
				var mmi := _cluster_mms[mmi_idx]
				if is_instance_valid(mmi) and mmi.multimesh != null:
					mmi.multimesh.set_instance_transform(int(rec["inst_idx"]), zero_xf)
			_rec_cursor += 1

		while _rim_cursor < _rim_items.size() and _rim_items[_rim_cursor].position.z <= wave_z:
			if is_instance_valid(_rim_items[_rim_cursor]):
				_rim_items[_rim_cursor].visible = false
			_rim_cursor += 1

		# Bung mảnh băng vỡ rõ rệt bám đúng mặt sóng đang quét qua.
		var burst_step := clampf(_length / 7.0, 1.85, 3.2)
		var host: Node = get_parent() if get_parent() != null else self
		while _next_burst_z <= minf(wave_z, _length):
			var wpos := _origin + _dir * _next_burst_z + Vector3.UP * 1.0
			if is_instance_valid(_fx):
				@warning_ignore("integer_division")
				_fx.spawn_shatter_burst(wpos, maxi(_shard_count / 2, 8), _spread_speed * 1.15, 1.08)
			if _flourish_count < 4 and (_next_burst_z - _last_flourish_z) >= 3.4:
				JarlSlashAftermath.spawn_shatter_flourish(host, wpos - Vector3.UP * 0.45, 1.25, 0.95)
				_last_flourish_z = _next_burst_z
				_flourish_count += 1
			_next_burst_z += burst_step

		if not _smoke_spawned and wave_u >= 0.25:
			_smoke_spawned = true
			JarlSlashAftermath.spawn_lingering_frost_smoke(host, _origin, _dir, _length, _width, 1.95)

		if wave_u >= 1.0:
			for mmi: MultiMeshInstance3D in _cluster_mms:
				if is_instance_valid(mmi):
					mmi.visible = false

		var close_u := clampf((_elapsed - CLOSE_START) / CLOSE_DUR, 0.0, 1.0)
		if _rift_mat != null:
			_rift_mat.set_shader_parameter(&"close_progress", close_u)
			_rift_mat.set_shader_parameter(&"warning_progress", 1.0 - close_u)
		if is_instance_valid(_light):
			_light.light_energy = lerpf(2.8, 0.0, close_u)

		if _elapsed >= TOTAL_LIFE:
			queue_free()
