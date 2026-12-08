class_name AshwingP2SpiritProjectiles
extends Node3D
## Pool riêng cho sóng chém Arc Slash 2 lớp kiểu Pyralon, tên gió lớn và hiệu ứng ép tường / va chạm P2-5.

const ANIM := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/spirit/ashwing_p2_spirit_animators.gd")
const DATA := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")
const MESHES := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/spirit/ashwing_p2_spirit_meshes.gd")
const LAYER_WIND_RECEIVER: int = 128
const ARROW_HIT_RADIUS: float = 1.25
const WAKE_FADE: float = 0.28
const WALL_PRESS_DURATION: float = 0.17


class Slash:
	var active: bool = false
	var wall_pressing: bool = false
	var hit: bool = false
	var horizontal: bool = false
	var speed: float = 16.0
	var end_distance: float = 10.0
	var distance: float = 0.0
	var press_age: float = 0.0
	var span: float = 8.0
	var origin: Vector3 = Vector3.ZERO
	var direction: Vector3 = Vector3.FORWARD
	var end_pos: Vector3 = Vector3.ZERO
	var wall_pos: Vector3 = Vector3.ZERO
	var wall_inward: Vector3 = Vector3.BACK
	var base_scale: Vector3 = Vector3.ONE
	var mesh: MeshInstance3D
	var mat: ShaderMaterial


class Arrow:
	var active: bool = false
	var deflected: bool = false
	var speed: float = 21.0
	var end_distance: float = 10.0
	var distance: float = 0.0
	var incline_distance: float = 3.0
	var wake_age: float = 0.0
	var origin: Vector3 = Vector3.ZERO
	var direction: Vector3 = Vector3.FORWARD
	var wall_pos: Vector3 = Vector3.ZERO
	var wall_inward: Vector3 = Vector3.BACK
	var root: Node3D
	var shaft: MeshInstance3D
	var coils: MeshInstance3D
	var wake: MeshInstance3D
	var receiver: WindReceiverComponent
	var shape: CollisionShape3D


class Impact:
	var active: bool = false
	var age: float = 0.0
	var airtime: bool = false
	var is_wall_splash: bool = false
	var ring: MeshInstance3D
	var curl: MeshInstance3D
	var crack: MeshInstance3D
	var ring_mat: ShaderMaterial
	var curl_mat: ShaderMaterial
	var crack_mat: ShaderMaterial


var deflected_count: int = 0
var _wall_splash_total: int = 0
var _arrow_scale: float = 1.45

var _field: AshwingWindField
var _waves: Array[Slash] = []
var _arrows: Array[Arrow] = []
var _impacts: Array[Impact] = []


func setup(wind_field: AshwingWindField, arrow_mesh: Mesh) -> void:
	_field = wind_field
	var axe_wave := MESHES.build_vertical_arc_slash_mesh()
	var sword_wave := MESHES.build_horizontal_arc_slash_mesh()
	var arrow_mat := ANIM.material(0)
	var coil_mesh := MESHES.build_wind_stream_mesh(0.58, -1.9, 1.4, 2.45, 0.105, 2)
	var wake_mesh := MESHES.build_wind_stream_mesh(0.36, -6.2, -0.35, 0.65, 0.095, 3)
	var coil_mat := ANIM.material(1, 0.96)
	var wake_mat := ANIM.material(1, 0.86)
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var curl_mesh := AshwingWindMeshes.build_wind_ribbon_ring_mesh(3, 2.65, 0.62, 1.15, 0.24)
	for i: int in 12:
		var slash_item := Slash.new()
		slash_item.horizontal = i % 2 == 1
		slash_item.mat = ANIM.material(4)
		slash_item.mesh = ANIM.instance(self, "WindSlash%d" % i, sword_wave if slash_item.horizontal else axe_wave, slash_item.mat)
		_waves.append(slash_item)
		_build_arrow(i, arrow_mesh, arrow_mat, coil_mesh, coil_mat, wake_mesh, wake_mat)
	for i: int in 12:
		_build_impact(i, quad, curl_mesh)


func clear() -> void:
	deflected_count = 0
	_wall_splash_total = 0
	for s: Slash in _waves:
		s.active = false
		s.wall_pressing = false
		s.mesh.hide()
	for a: Arrow in _arrows:
		_deactivate_arrow(a)
	for hit: Impact in _impacts:
		_hide_impact(hit)


func active_arrow_count() -> int:
	var active_n: int = 0
	for a: Arrow in _arrows:
		if a.active:
			active_n += 1
	return active_n


func active_wall_press_count() -> int:
	var cnt: int = 0
	for s: Slash in _waves:
		if s.active and s.wall_pressing:
			cnt += 1
	return cnt


func wall_splash_count() -> int:
	return _wall_splash_total


func has_active_projectiles() -> bool:
	if active_arrow_count() > 0:
		return true
	for s: Slash in _waves:
		if s.active:
			return true
	return false


func slash(origin: Vector3, direction: Vector3, horizontal: bool, speed: float, data: DATA = null) -> void:
	var span_val := (data.p2_spirit_sword_arc_width if horizontal else data.p2_spirit_axe_arc_height) if data != null else (8.0 if horizontal else 5.0)
	for s: Slash in _waves:
		if s.active or s.horizontal != horizontal:
			continue
		s.active = true
		s.wall_pressing = false
		s.hit = false
		s.press_age = 0.0
		var y_base := _field.arena_center.y + (0.62 if horizontal else 0.08)
		s.origin = _field.clamp_origin_inside_arena(Vector3(origin.x, y_base, origin.z), 0.95)
		s.direction = direction.slide(Vector3.UP).normalized()
		if s.direction.is_zero_approx():
			s.direction = Vector3.BACK
		var wall := _field.probe_forward_wall(s.origin, s.direction, 48.0, 0.25)
		s.wall_pos = Vector3(wall.pos.x, y_base, wall.pos.z)
		s.wall_inward = wall.inward
		var raw_dist := maxf((s.wall_pos - s.origin).dot(s.direction), 1.2)
		s.end_distance = maxf(raw_dist - (1.05 if horizontal else 0.95), 0.25)
		s.distance = 0.0
		s.speed = speed
		s.span = span_val
		s.base_scale = Vector3(span_val, 1.0, 3.2) if horizontal else Vector3(1.15, span_val, 3.2)
		s.mesh.global_position = s.origin
		s.mesh.rotation = Vector3(0.0, atan2(s.direction.x, s.direction.z), 0.0)
		s.mesh.scale = s.base_scale
		s.mat.set_shader_parameter(&"wall_press", 0.0)
		s.mat.set_shader_parameter(&"opacity", 1.0)
		s.mesh.show()
		return


func fire_arrow(origin: Vector3, direction: Vector3, speed: float, arrow_scale: float = 1.45) -> bool:
	_arrow_scale = maxf(arrow_scale, 0.6)
	for a: Arrow in _arrows:
		if a.active:
			continue
		a.active = true
		a.deflected = false
		a.origin = _field.clamp_origin_inside_arena(origin, 0.9)
		a.direction = direction.slide(Vector3.UP).normalized()
		if a.direction.is_zero_approx():
			a.direction = Vector3.BACK
		a.speed = speed
		a.distance = 0.0
		var wall := _field.probe_forward_wall(a.origin, a.direction, 48.0, 0.15)
		a.wall_pos = wall.pos
		a.wall_inward = wall.inward
		a.end_distance = maxf((a.wall_pos - a.origin).dot(a.direction), 0.10)
		var player := _field.boss.target as Node3D
		var player_distance := origin.distance_to(player.global_position) if is_instance_valid(player) else 4.0
		a.incline_distance = clampf(maxf(player_distance * 1.1, 6.0), 6.0, 10.0)
		var target_y := _field.arena_center.y + 0.95
		var init_slope := 2.0 * (target_y - a.origin.y) / a.incline_distance
		a.root.global_position = a.origin
		a.root.rotation = Vector3(-atan2(init_slope, 1.0), atan2(a.direction.x, a.direction.z), 0.0)
		a.shaft.scale = Vector3.ONE * _arrow_scale
		a.coils.scale = Vector3.ONE * (_arrow_scale * 0.85)
		a.wake.scale = Vector3(_arrow_scale * 0.85, _arrow_scale * 0.85, 0.25)
		a.coils.rotation.z = 0.0
		a.wake_age = 0.0
		(a.wake.material_override as ShaderMaterial).set_shader_parameter(&"trail_fade", 1.0)
		a.shaft.show()
		a.coils.show()
		a.receiver.enabled = true
		a.shape.set_deferred(&"disabled", false)
		a.root.show()
		airburst(a.origin + a.direction * 0.85, a.direction, 1.95)
		return true
	return false


func wall_splash(at: Vector3, wall_inward: Vector3, width: float, tall: bool = false) -> void:
	_wall_splash_total += 1
	for hit: Impact in _impacts:
		if hit.active:
			continue
		hit.active = true
		hit.is_wall_splash = true
		hit.airtime = false
		hit.age = 0.0
		var inward := wall_inward.slide(Vector3.UP).normalized()
		if inward.is_zero_approx():
			inward = Vector3.BACK
		var anchor := Vector3(at.x, _field.arena_center.y + (2.3 if tall else 1.55), at.z) + inward * 0.10
		hit.ring_mat.set_shader_parameter(&"effect", 9)
		hit.ring_mat.set_shader_parameter(&"progress", 0.0)
		hit.ring_mat.set_shader_parameter(&"opacity", 1.0)
		hit.ring.global_position = anchor
		hit.ring.rotation = Vector3(0.0, atan2(inward.x, inward.z), 0.0)
		hit.ring.scale = Vector3(clampf(width * 0.56, 2.2, 6.2), 2.55 if tall else 1.95, 1.0)
		hit.ring.show()
		hit.curl.hide()
		hit.crack.hide()
		return


func impact(point: Vector3, radius: float, cracks: bool = false) -> void:
	for hit: Impact in _impacts:
		if hit.active:
			continue
		hit.active = true
		hit.age = 0.0
		hit.airtime = false
		hit.is_wall_splash = false
		hit.ring_mat.set_shader_parameter(&"effect", 3)
		hit.ring_mat.set_shader_parameter(&"opacity", 1.0)
		var center := Vector3(point.x, _field.arena_center.y + 0.09, point.z)
		hit.ring.global_position = center + Vector3.UP * 0.025
		hit.ring.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		hit.curl.global_position = center
		hit.crack.global_position = center
		hit.ring.scale = Vector3(radius * 1.25, radius * 1.25, 1.0)
		hit.crack.scale = Vector3(radius * 1.1, radius * 1.1, 1.0)
		hit.ring_mat.set_shader_parameter(&"progress", 0.0)
		hit.crack_mat.set_shader_parameter(&"progress", 0.0)
		hit.curl_mat.set_shader_parameter(&"opacity", 0.92)
		hit.curl.scale = Vector3.ONE * 0.28
		hit.ring.show()
		hit.curl.show()
		hit.crack.visible = cracks
		return


func airburst(point: Vector3, direction: Vector3, radius: float) -> void:
	for hit: Impact in _impacts:
		if hit.active:
			continue
		hit.active = true
		hit.airtime = true
		hit.is_wall_splash = false
		hit.age = 0.0
		hit.ring_mat.set_shader_parameter(&"effect", 3)
		hit.ring_mat.set_shader_parameter(&"opacity", 1.0)
		hit.ring.global_position = point
		hit.ring.rotation = Vector3(0.0, atan2(direction.x, direction.z), 0.0)
		hit.ring.scale = Vector3(radius, radius, 1.0)
		hit.ring_mat.set_shader_parameter(&"progress", 0.0)
		hit.ring.show()
		return


func step(delta: float, data: DATA) -> void:
	_step_slashes(delta, data.p2_spirit_weapon_damage)
	_step_arrows(delta, data.p2_spirit_weapon_damage)
	for hit: Impact in _impacts:
		if not hit.active:
			continue
		hit.age += delta
		if hit.is_wall_splash:
			var wu := minf(hit.age / 0.44, 1.0)
			hit.ring_mat.set_shader_parameter(&"progress", wu)
			if wu >= 1.0:
				_hide_impact(hit)
			continue
		var u := minf(hit.age / (0.31 if hit.airtime else 0.48), 1.0)
		hit.ring_mat.set_shader_parameter(&"progress", u)
		if hit.airtime:
			if u >= 1.0:
				_hide_impact(hit)
			continue
		var spread := lerpf(0.28, hit.ring.scale.x * 0.92, ease(u, 0.42))
		hit.crack_mat.set_shader_parameter(&"progress", minf(hit.age / 0.88, 1.0))
		hit.curl_mat.set_shader_parameter(&"opacity", 0.92 * (1.0 - u))
		hit.curl.scale = Vector3(spread, 0.72 + u * 0.65, spread)
		hit.curl.rotation.y += delta * 7.2
		if u >= 1.0:
			hit.ring.hide()
			hit.curl.hide()
			if not hit.crack.visible or hit.age >= 0.88:
				_hide_impact(hit)


func _step_slashes(delta: float, damage: int) -> void:
	for s: Slash in _waves:
		if not s.active:
			continue
		if s.wall_pressing:
			s.press_age += delta
			var t := clampf(s.press_age / WALL_PRESS_DURATION, 0.0, 1.0)
			s.mesh.global_position = s.end_pos.lerp(s.wall_pos + s.wall_inward * 0.16, t)
			s.mesh.scale = Vector3(s.base_scale.x, s.base_scale.y, lerpf(s.base_scale.z, s.base_scale.z * 0.14, t))
			s.mat.set_shader_parameter(&"wall_press", t)
			if t >= 1.0:
				s.active = false
				s.wall_pressing = false
				s.mesh.hide()
			continue

		var previous := s.mesh.global_position
		s.distance = minf(s.distance + s.speed * delta, s.end_distance)
		var point := s.origin + s.direction * s.distance
		s.mesh.global_position = point
		if not s.hit:
			s.hit = _hit_slash(s, (previous + point) * 0.5, damage)
		if s.distance >= s.end_distance:
			s.wall_pressing = true
			s.press_age = 0.0
			s.end_pos = point
			wall_splash(s.wall_pos, s.wall_inward, s.span if s.horizontal else 4.2, not s.horizontal)


func _hit_slash(s: Slash, point: Vector3, damage: int) -> bool:
	var center := Vector3(point.x, _field.arena_center.y + 0.55, point.z) + s.direction * 0.55
	var radius := 0.92 if s.horizontal else 1.25
	if _field.damage_sphere(center, radius, damage, 9.0, point - s.direction) > 0:
		return true
	if s.horizontal:
		var side := s.direction.cross(Vector3.UP).normalized()
		var half_span := s.span * 0.42
		for frac: float in [-1.0, -0.5, 0.5, 1.0]:
			if _field.damage_sphere(center + side * (half_span * frac), radius, damage, 9.0, point - s.direction) > 0:
				return true
	else:
		if _field.damage_sphere(center + Vector3.UP * 1.4, radius, damage, 9.0, point - s.direction) > 0:
			return true
	return false


func _step_arrows(delta: float, damage: int) -> void:
	for a: Arrow in _arrows:
		if not a.active:
			if a.wake_age > 0.0:
				a.wake_age = maxf(a.wake_age - delta, 0.0)
				(a.wake.material_override as ShaderMaterial).set_shader_parameter(&"trail_fade", a.wake_age / WAKE_FADE)
				if a.wake_age <= 0.0:
					a.root.hide()
			continue
		var previous := a.root.global_position
		a.distance = minf(a.distance + a.speed * delta, a.end_distance)
		var point := a.origin + a.direction * a.distance
		var target_y := _field.arena_center.y + 0.95
		var span_y := maxf(a.incline_distance, 4.5)
		var s := clampf(a.distance / span_y, 0.0, 1.0)
		var glide := s * (2.0 - s)
		point.y = lerpf(a.origin.y, target_y, glide)
		a.root.global_position = point
		var dy_dd := (target_y - a.origin.y) * (2.0 * (1.0 - s)) / span_y
		var desired_rx := -atan2(dy_dd, 1.0)
		a.root.rotation = Vector3(rotate_toward(a.root.rotation.x, desired_rx, deg_to_rad(180.0) * delta), atan2(a.direction.x, a.direction.z), 0.0)
		a.coils.rotation.z += delta * 12.5
		a.wake.rotation.z -= delta * 5.2
		a.wake.scale = Vector3(_arrow_scale * 0.85, _arrow_scale * 0.85, lerpf(0.28, _arrow_scale * 1.1, minf(a.distance / 3.8, 1.0)))
		if (not a.deflected and _field.damage_sphere(
				(previous + point) * 0.5, ARROW_HIT_RADIUS, damage, 7.5, point - a.direction) > 0):
			_deactivate_arrow(a, true)
		elif a.distance >= a.end_distance:
			wall_splash(a.wall_pos, a.wall_inward, 3.0, false)
			impact(point, 1.05)
			_deactivate_arrow(a, true)


func _on_arrow_deflected(steer: Vector3, arrow: Arrow) -> void:
	if not arrow.active or arrow.deflected:
		return
	arrow.deflected = true
	deflected_count += 1
	arrow.receiver.enabled = false
	arrow.shape.set_deferred(&"disabled", true)
	var direction := steer.slide(Vector3.UP).normalized()
	arrow.direction = -arrow.direction if direction.is_zero_approx() else direction
	arrow.origin = arrow.root.global_position
	var wall := _field.probe_forward_wall(arrow.origin, arrow.direction, 48.0, 0.15)
	arrow.wall_pos = wall.pos
	arrow.wall_inward = wall.inward
	arrow.distance = 0.0
	arrow.end_distance = maxf((arrow.wall_pos - arrow.origin).dot(arrow.direction), 0.10)
	arrow.incline_distance = 4.5
	arrow.speed *= 1.15
	impact(arrow.origin, 1.25)
	if is_instance_valid(_field) and is_instance_valid(_field.boss):
		_field.boss.play_sfx_at(&"p2_hex_wall_shatter", arrow.origin, -1.5, 0.12)


func _deactivate_arrow(a: Arrow, fade_wake: bool = false) -> void:
	a.active = false
	a.deflected = false
	a.receiver.enabled = false
	a.shape.set_deferred(&"disabled", true)
	a.wake_age = WAKE_FADE if fade_wake else 0.0
	if fade_wake:
		a.shaft.hide()
		a.coils.hide()
	else:
		a.root.hide()


func _hide_impact(hit: Impact) -> void:
	hit.active = false
	hit.is_wall_splash = false
	hit.ring.hide()
	hit.curl.hide()
	hit.crack.hide()


func _build_arrow(index: int, shaft: Mesh, body_mat: ShaderMaterial, coil_mesh: Mesh, coil_mat: ShaderMaterial, wake_mesh: Mesh, wake_mat: ShaderMaterial) -> void:
	var arrow := Arrow.new()
	arrow.root = Node3D.new()
	arrow.root.name = &"SpiritArrow%d" % index
	add_child(arrow.root)
	arrow.shaft = ANIM.instance(arrow.root, "ArrowheadAndShaft", shaft, body_mat)
	arrow.shaft.scale = Vector3.ONE * _arrow_scale
	arrow.coils = ANIM.instance(arrow.root, "TravelVortex", coil_mesh, coil_mat)
	arrow.coils.show()
	# Mỗi vệt một bản sao material để trail_fade riêng từng mũi tên (instance uniform hỏng trên WebGL)
	arrow.wake = ANIM.instance(arrow.root, "TaperedWindWake", wake_mesh, wake_mat.duplicate())
	arrow.wake.show()
	arrow.receiver = WindReceiverComponent.new()
	arrow.receiver.collision_layer = LAYER_WIND_RECEIVER
	arrow.receiver.collision_mask = 0
	arrow.receiver.monitoring = false
	arrow.receiver.enabled = false
	arrow.root.add_child(arrow.receiver)
	arrow.shape = CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = ARROW_HIT_RADIUS
	arrow.shape.shape = sphere
	arrow.shape.disabled = true
	arrow.receiver.add_child(arrow.shape)
	arrow.receiver.pushed.connect(_on_arrow_deflected.bind(arrow))
	arrow.root.hide()
	_arrows.append(arrow)


func _build_impact(index: int, quad: Mesh, curl_mesh: Mesh) -> void:
	var hit := Impact.new()
	hit.ring_mat = ANIM.material(3)
	hit.curl_mat = ANIM.material(1)
	hit.crack_mat = ANIM.material(6)
	hit.ring = ANIM.instance(self, "SpiritShockwave%d" % index, quad, hit.ring_mat)
	hit.ring.rotation.x = -PI * 0.5
	hit.ring.sorting_offset = 0.8
	hit.curl = ANIM.instance(self, "SpiritImpactWind%d" % index, curl_mesh, hit.curl_mat)
	hit.crack = ANIM.instance(self, "SpiritGroundCrack%d" % index, quad, hit.crack_mat)
	hit.crack.rotation.x = -PI * 0.5
	hit.crack.sorting_offset = 0.5
	_impacts.append(hit)
