class_name AshwingWindPortal
extends Node3D
## Đòn Cast 1A: tạo cổng gió trắng 3 lớp nằm ngang 180° trên đầu rồng và bắn mưa orb parabol trong 5s (delay 0.15s).
## Khi orb chạm đất bung nổ 3 tầng dải lụa gió cong tỏa rộng và bốc lên (không dùng vòng hoa nhọn xoay).

const PORTAL_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_portal.gdshader")
const RING_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_ring.gdshader")
const ORB_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_projectile.gdshader")

const MAX_ORBS: int = 16
const SECTORS: int = 8
const TRAIL_SAMPLES: int = 8


class OrbSlot:
	var active: bool = false
	var age: float = 0.0
	var flight_time: float = 0.95
	var burst_age: float = -1.0
	var start_pos: Vector3 = Vector3.ZERO
	var end_pos: Vector3 = Vector3.ZERO
	var pts := PackedVector3Array()
	var orb: MeshInstance3D
	var shell: MeshInstance3D
	var trail: MeshInstance3D
	var trail_mesh: ImmediateMesh
	var ring: MeshInstance3D
	var skirt: MeshInstance3D
	var burst_ring: MeshInstance3D
	var burst_low: MeshInstance3D
	var burst_mid: MeshInstance3D
	var burst_high: MeshInstance3D
	var burst_core: MeshInstance3D
	var ring_mat: ShaderMaterial
	var skirt_mat: ShaderMaterial
	var burst_mat: ShaderMaterial
	var splash_mat: ShaderMaterial


var _field: AshwingWindField
var _portal_mesh: MeshInstance3D
var _portal_outer: MeshInstance3D
var _portal_collar: MeshInstance3D
var _portal_mat: ShaderMaterial
var _portal_outer_mat: ShaderMaterial
var _portal_collar_mat: ShaderMaterial

var _portal_open: bool = false
var _volley_active: bool = false
var _rain_elapsed: float = 0.0
var _next_shot_at: float = 0.0
var _shot_count: int = 0
var _portal_alpha: float = 0.0
var _anchor_pos: Vector3 = Vector3.ZERO
var _spin_t: float = 0.0
var _sector_bag: Array[int] = []
var _last_land: Vector3 = Vector3.INF
var _rng := RandomNumberGenerator.new()
var _orbs: Array[OrbSlot] = []


func setup(wind_field: AshwingWindField) -> void:
	_field = wind_field
	top_level = true
	global_transform = Transform3D.IDENTITY
	_rng.randomize()
	_build_portal_mesh()
	_build_orb_pool()
	set_physics_process(false)


func open_portal() -> void:
	_field.ensure_arena_bounds()
	_portal_open = true
	_anchor_pos = _current_portal_pos()
	_sync_portal_visuals()
	_portal_mesh.show()
	_portal_outer.show()
	_portal_collar.show()
	if is_instance_valid(_field.boss):
		_field.boss.play_sfx_at(&"portal_open", _anchor_pos)
	set_physics_process(true)


func begin_volley() -> void:
	if not _portal_open:
		open_portal()
	_volley_active = true
	_rain_elapsed = 0.0
	_next_shot_at = 0.0
	_shot_count = 0
	_refill_sectors()
	set_physics_process(true)


func clear() -> void:
	_portal_open = false
	_volley_active = false
	_portal_alpha = 0.0
	_rain_elapsed = 0.0
	_shot_count = 0
	if _portal_mesh != null:
		_portal_mesh.hide()
		_portal_outer.hide()
		_portal_collar.hide()
	for slot: OrbSlot in _orbs:
		slot.active = false
		slot.burst_age = -1.0
		slot.orb.hide()
		slot.shell.hide()
		slot.trail.hide()
		slot.ring.hide()
		slot.skirt.hide()
		slot.burst_ring.hide()
		slot.burst_low.hide()
		slot.burst_mid.hide()
		slot.burst_high.hide()
		slot.burst_core.hide()
	set_physics_process(false)


func active_orb_count() -> int:
	var n := 0
	for slot: OrbSlot in _orbs:
		if slot.active or slot.burst_age >= 0.0:
			n += 1
	return n


func is_running() -> bool:
	return _portal_open or _volley_active or active_orb_count() > 0


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_field) or not is_instance_valid(_field.boss):
		clear()
		return

	var d := _field.data
	_spin_t += delta
	if _portal_open:
		_sync_portal_visuals()

	if _volley_active:
		_rain_elapsed += delta
		while _rain_elapsed >= _next_shot_at and _rain_elapsed <= d.portal_rain_duration:
			_spawn_orb()
			_next_shot_at += maxf(d.portal_orb_interval, 0.05)
		if _rain_elapsed >= d.portal_rain_duration:
			_volley_active = false
			_portal_open = false
			if is_instance_valid(_field.boss):
				_field.boss.play_sfx_at(&"portal_close", _anchor_pos)

	var target_alpha := 1.0 if _portal_open else 0.0
	_portal_alpha = move_toward(_portal_alpha, target_alpha, delta * 3.8)
	var show_portal := _portal_alpha > 0.01
	_portal_mesh.visible = show_portal
	_portal_outer.visible = show_portal
	_portal_collar.visible = show_portal
	if show_portal:
		_portal_mat.set_shader_parameter(&"alpha_mult", _portal_alpha)
		_portal_outer_mat.set_shader_parameter(&"alpha_mult", _portal_alpha * 0.92)
		_portal_collar_mat.set_shader_parameter(&"alpha_mult", _portal_alpha * 0.85)

	var cam := get_viewport().get_camera_3d()
	var eye_pos := cam.global_position if cam != null else _field.arena_center + Vector3(0.0, 16.0, 14.0)
	var any_busy := _portal_open or _volley_active or show_portal
	for slot: OrbSlot in _orbs:
		if slot.active:
			any_busy = true
			_step_flying_orb(slot, delta, eye_pos)
		elif slot.burst_age >= 0.0:
			any_busy = true
			_step_burst(slot, delta)

	if not any_busy:
		set_physics_process(false)


func _sync_portal_visuals() -> void:
	var r := _field.data.portal_radius
	_portal_mesh.global_position = _anchor_pos
	_portal_mesh.scale = Vector3(r, r, 1.0)
	_portal_outer.global_position = _anchor_pos + Vector3.UP * 0.04
	_portal_outer.rotation.z = _spin_t * 1.9
	_portal_outer.scale = Vector3(r * 1.45, r * 1.45, 1.0)
	_portal_collar.global_position = _anchor_pos + Vector3.UP * 0.35
	_portal_collar.rotation.y = -_spin_t * 2.4
	_portal_collar.scale = Vector3(r * 1.08, 1.1, r * 1.08)


func _current_portal_pos() -> Vector3:
	var boss_pos := _field.boss.global_position
	return Vector3(boss_pos.x, _field.arena_center.y + _field.data.portal_height, boss_pos.z)


func _spawn_orb() -> void:
	var slot := _acquire_slot()
	if slot == null:
		return
	var d := _field.data
	var landing := _pick_landing_point()
	var jitter := Vector3(_rng.randf_range(-0.9, 0.9), 0.0, _rng.randf_range(-0.9, 0.9))
	slot.start_pos = _anchor_pos + jitter
	slot.end_pos = landing
	slot.age = 0.0
	slot.flight_time = maxf(d.portal_orb_flight_time, 0.3)
	slot.burst_age = -1.0
	slot.active = true

	var rad := d.portal_orb_blast_radius
	slot.ring.global_position = landing + Vector3.UP * 0.06
	slot.ring.scale = Vector3(rad, rad, 1.0)
	slot.ring.show()
	slot.skirt.global_position = landing + Vector3.UP * 0.38
	slot.skirt.scale = Vector3(rad, 1.1, rad)
	slot.skirt.show()
	slot.orb.global_position = slot.start_pos
	slot.orb.show()
	slot.shell.global_position = slot.start_pos
	slot.shell.show()
	slot.trail.show()
	slot.burst_ring.hide()
	slot.burst_low.hide()
	slot.burst_mid.hide()
	slot.burst_high.hide()
	slot.burst_core.hide()
	_shot_count += 1


func _step_flying_orb(slot: OrbSlot, delta: float, eye_pos: Vector3) -> void:
	slot.age += delta
	var d := _field.data
	var u := clampf(slot.age / slot.flight_time, 0.0, 1.0)
	var arc_h := d.portal_orb_arc_height
	var pos := _parabolic_point(slot.start_pos, slot.end_pos, arc_h, u)
	slot.orb.global_position = pos
	slot.shell.global_position = pos
	slot.shell.rotation = Vector3(_spin_t * 6.5, _spin_t * 9.0, 0.0)

	# Dựng vệt cung parabol cong nhiều đoạn bám sát đúng quỹ đạo rơi từ cổng.
	var u_tail := maxf(0.0, u - 0.34)
	for i: int in TRAIL_SAMPLES:
		var uu := lerpf(u_tail, u, float(i) / float(TRAIL_SAMPLES - 1))
		slot.pts[i] = _parabolic_point(slot.start_pos, slot.end_pos, arc_h, uu)
	_rebuild_curved_trail(slot.trail_mesh, slot.pts, eye_pos, 0.38)

	var pulse := clampf(u, 0.0, 1.0)
	slot.ring_mat.set_shader_parameter(&"progress", pulse)
	slot.skirt_mat.set_shader_parameter(&"progress", pulse)

	if u >= 1.0:
		_detonate_orb(slot)


func _parabolic_point(a: Vector3, b: Vector3, arc_h: float, u: float) -> Vector3:
	return a.lerp(b, u) + Vector3.UP * (4.0 * arc_h * u * (1.0 - u))


func _rebuild_curved_trail(mesh: ImmediateMesh, pts: PackedVector3Array, eye_pos: Vector3, head_width: float) -> void:
	mesh.clear_surfaces()
	var n := pts.size()
	if n < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in n:
		var frac := float(i) / float(n - 1)
		var p := pts[i]
		var tang := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)])
		if tang.length_squared() < 0.00001:
			tang = Vector3.UP
		var view := (eye_pos - p).normalized()
		var side := tang.normalized().cross(view)
		if side.length_squared() < 0.001:
			side = Vector3.RIGHT
		else:
			side = side.normalized()
		var half_w := lerpf(0.02, head_width, pow(frac, 1.25))
		var uv_u := lerpf(0.96, 0.22, frac)
		mesh.surface_set_uv(Vector2(uv_u, 0.0))
		mesh.surface_add_vertex(p - side * half_w)
		mesh.surface_set_uv(Vector2(uv_u, 1.0))
		mesh.surface_add_vertex(p + side * half_w)
	mesh.surface_end()


func _detonate_orb(slot: OrbSlot) -> void:
	var d := _field.data
	slot.active = false
	slot.burst_age = 0.0
	slot.orb.hide()
	slot.shell.hide()
	slot.trail.hide()
	slot.ring.hide()
	slot.skirt.hide()

	var rot_0 := _rng.randf_range(0.0, TAU)
	slot.burst_ring.global_position = slot.end_pos + Vector3.UP * 0.06
	slot.burst_ring.scale = Vector3(0.55, 0.55, 1.0)
	slot.burst_ring.show()

	slot.burst_low.global_position = slot.end_pos + Vector3.UP * 0.08
	slot.burst_low.rotation.y = rot_0
	slot.burst_low.scale = Vector3(0.55, 1.0, 0.55)
	slot.burst_low.show()

	slot.burst_mid.global_position = slot.end_pos + Vector3.UP * 0.24
	slot.burst_mid.rotation.y = rot_0 + 1.05
	slot.burst_mid.scale = Vector3(0.42, 1.0, 0.42)
	slot.burst_mid.show()

	slot.burst_high.global_position = slot.end_pos + Vector3.UP * 0.48
	slot.burst_high.rotation.y = rot_0 + 2.15
	slot.burst_high.scale = Vector3(0.34, 1.0, 0.34)
	slot.burst_high.show()

	slot.burst_core.global_position = slot.end_pos + Vector3.UP * 0.36
	slot.burst_core.scale = Vector3.ONE * 0.58
	slot.burst_core.show()

	_field.damage_sphere(slot.end_pos + Vector3.UP * 0.7, d.portal_orb_blast_radius, d.portal_orb_damage, d.portal_orb_knockback, slot.end_pos)
	if is_instance_valid(_field.boss):
		_field.boss.play_sfx_at(&"orb_drop_blast", slot.end_pos, 0.0, 0.0, 0.16)


func _step_burst(slot: OrbSlot, delta: float) -> void:
	slot.burst_age += delta
	var u := clampf(slot.burst_age / 0.44, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.2)
	var blast_r := _field.data.portal_orb_blast_radius

	var ring_r := lerpf(0.55, blast_r * 1.32, ease_u)
	slot.burst_ring.scale = Vector3(ring_r, ring_r, 1.0)

	var s_low := lerpf(0.55, blast_r * 1.32, ease_u)
	slot.burst_low.scale = Vector3(s_low, 1.0 + 0.15 * ease_u, s_low)
	slot.burst_low.rotation.y += delta * 4.2

	var s_mid := lerpf(0.42, blast_r * 1.10, ease_u)
	slot.burst_mid.global_position.y = slot.end_pos.y + lerpf(0.24, 0.88, ease_u)
	slot.burst_mid.scale = Vector3(s_mid, 1.0 + 0.25 * ease_u, s_mid)
	slot.burst_mid.rotation.y += delta * 5.5

	var s_high := lerpf(0.34, blast_r * 0.88, ease_u)
	slot.burst_high.global_position.y = slot.end_pos.y + lerpf(0.48, 1.52, ease_u)
	slot.burst_high.scale = Vector3(s_high, 1.0 + 0.35 * ease_u, s_high)
	slot.burst_high.rotation.y += delta * 6.8

	if u < 0.42:
		var core_s := lerpf(0.58, 0.0, u / 0.42)
		slot.burst_core.scale = Vector3.ONE * maxf(core_s, 0.01)
		slot.burst_core.show()
	else:
		slot.burst_core.hide()

	var fade := 1.0 - smoothstep(0.35, 1.0, u)
	slot.burst_mat.set_shader_parameter(&"alpha_mult", fade * 0.95)
	slot.splash_mat.set_shader_parameter(&"alpha_mult", fade * 1.24)
	if u >= 1.0:
		slot.burst_age = -1.0
		slot.burst_ring.hide()
		slot.burst_low.hide()
		slot.burst_mid.hide()
		slot.burst_high.hide()
		slot.burst_core.hide()


func _pick_landing_point() -> Vector3:
	var d := _field.data
	var lead_n := d.portal_lead_every_n
	if lead_n > 0 and (_shot_count % lead_n) == lead_n - 1 and is_instance_valid(_field.boss.target):
		var target_body := _field.boss.target as CharacterBody3D
		var vel := target_body.velocity if target_body != null else Vector3.ZERO
		vel.y = 0.0
		var candidate := _field.clamp_to_arena(_field.boss.target.global_position + vel * d.portal_lead_time, d.portal_orb_blast_radius * 0.35)
		if not _field.boss.body_colliders.is_point_inside_body(candidate, d.portal_body_padding):
			_last_land = candidate
			return candidate

	var max_r := maxf(_field.effective_radius - d.portal_orb_blast_radius * 0.30, 2.0)
	for attempt: int in 18:
		if _sector_bag.is_empty():
			_refill_sectors()
		var sector: int = _sector_bag.pop_back()
		var a0 := float(sector) / SECTORS * TAU
		var angle := a0 + _rng.randf_range(0.0, TAU / SECTORS)
		var r := sqrt(_rng.randf()) * max_r
		var pt := Vector3(
			_field.arena_center.x + cos(angle) * r,
			_field.arena_center.y,
			_field.arena_center.z + sin(angle) * r
		)
		if _field.boss.body_colliders.is_point_inside_body(pt, d.portal_body_padding):
			continue
		if attempt < 10 and _last_land != Vector3.INF and pt.distance_to(_last_land) < 2.4:
			continue
		_last_land = pt
		return pt

	var away := (_field.arena_center - _field.boss.global_position).slide(Vector3.UP)
	if away.length_squared() < 0.05:
		away = -_field.boss.get_facing_direction()
	return _field.clamp_to_arena(_field.arena_center + away.normalized() * (max_r * 0.78), 1.0)


func _refill_sectors() -> void:
	_sector_bag.clear()
	for i: int in SECTORS:
		_sector_bag.append(i)
	for i: int in range(SECTORS - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := _sector_bag[i]
		_sector_bag[i] = _sector_bag[j]
		_sector_bag[j] = tmp


func _acquire_slot() -> OrbSlot:
	for slot: OrbSlot in _orbs:
		if not slot.active and slot.burst_age < 0.0:
			return slot
	return null


func _build_portal_mesh() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_portal_mat = ShaderMaterial.new()
	_portal_mat.shader = PORTAL_SHADER
	_portal_mesh = _make_mi("SkyPortal", quad, _portal_mat)
	_portal_mesh.rotation.x = -PI * 0.5

	_portal_outer_mat = ShaderMaterial.new()
	_portal_outer_mat.shader = RING_SHADER
	_portal_outer_mat.set_shader_parameter(&"mode", 0.0)
	_portal_outer = _make_mi("SkyPortalOuter", quad, _portal_outer_mat)
	_portal_outer.rotation.x = -PI * 0.5

	var collar_cyl := CylinderMesh.new()
	collar_cyl.top_radius = 1.15
	collar_cyl.bottom_radius = 0.78
	collar_cyl.height = 0.85
	collar_cyl.radial_segments = 20
	collar_cyl.cap_top = false
	collar_cyl.cap_bottom = false
	_portal_collar_mat = ShaderMaterial.new()
	_portal_collar_mat.shader = RING_SHADER
	_portal_collar_mat.set_shader_parameter(&"mode", 1.0)
	_portal_collar_mat.set_shader_parameter(&"progress", 1.0)
	_portal_collar = _make_mi("SkyPortalCollar", collar_cyl, _portal_collar_mat)


func _build_orb_pool() -> void:
	var ring_quad := QuadMesh.new()
	ring_quad.size = Vector2(2.0, 2.0)
	var skirt_cyl := CylinderMesh.new()
	skirt_cyl.top_radius = 1.04
	skirt_cyl.bottom_radius = 0.94
	skirt_cyl.height = 0.72
	skirt_cyl.radial_segments = 16
	skirt_cyl.cap_top = false
	skirt_cyl.cap_bottom = false
	var orb_sphere := SphereMesh.new()
	orb_sphere.radius = 0.48
	orb_sphere.height = 0.96
	orb_sphere.radial_segments = 10
	orb_sphere.rings = 6
	var shell_mesh := AshwingWindMeshes.build_orb_shell_mesh()
	var ribbon_ring_mesh := AshwingWindMeshes.build_wind_ribbon_ring_mesh(3, 2.70, 0.52, 1.15, 0.18)

	var orb_mat := ShaderMaterial.new()
	orb_mat.shader = ORB_SHADER
	orb_mat.set_shader_parameter(&"mode", 0.0)
	orb_mat.set_shader_parameter(&"color_edge", Color(0.55, 0.96, 1.0))
	orb_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
	orb_mat.set_shader_parameter(&"spin_speed", 11.0)

	var shell_mat := ShaderMaterial.new()
	shell_mat.shader = ORB_SHADER
	shell_mat.set_shader_parameter(&"mode", 3.0)
	shell_mat.set_shader_parameter(&"color_edge", Color(0.85, 0.99, 1.0))
	shell_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
	shell_mat.set_shader_parameter(&"spin_speed", 14.0)

	var trail_mat := ShaderMaterial.new()
	trail_mat.shader = ORB_SHADER
	trail_mat.set_shader_parameter(&"mode", 3.0)
	trail_mat.set_shader_parameter(&"color_edge", Color(0.65, 0.96, 1.0))
	trail_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
	trail_mat.set_shader_parameter(&"alpha_mult", 1.12)
	trail_mat.set_shader_parameter(&"spin_speed", 12.0)

	for i: int in MAX_ORBS:
		var slot := OrbSlot.new()
		slot.pts.resize(TRAIL_SAMPLES)

		slot.ring_mat = ShaderMaterial.new()
		slot.ring_mat.shader = RING_SHADER
		slot.ring_mat.set_shader_parameter(&"mode", 0.0)

		slot.skirt_mat = ShaderMaterial.new()
		slot.skirt_mat.shader = RING_SHADER
		slot.skirt_mat.set_shader_parameter(&"mode", 1.0)

		slot.burst_mat = ShaderMaterial.new()
		slot.burst_mat.shader = RING_SHADER
		slot.burst_mat.set_shader_parameter(&"mode", 0.0)

		slot.splash_mat = ShaderMaterial.new()
		slot.splash_mat.shader = ORB_SHADER
		slot.splash_mat.set_shader_parameter(&"mode", 2.0)
		slot.splash_mat.set_shader_parameter(&"color_edge", Color(0.42, 0.95, 1.0))
		slot.splash_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
		slot.splash_mat.set_shader_parameter(&"spin_speed", 10.5)

		slot.ring = _make_mi("OrbRing_%d" % i, ring_quad, slot.ring_mat)
		slot.ring.rotation.x = -PI * 0.5
		slot.skirt = _make_mi("OrbSkirt_%d" % i, skirt_cyl, slot.skirt_mat)
		slot.orb = _make_mi("OrbMesh_%d" % i, orb_sphere, orb_mat)
		slot.shell = _make_mi("OrbShell_%d" % i, shell_mesh, shell_mat)
		slot.shell.scale = Vector3.ONE * 0.50

		slot.trail_mesh = ImmediateMesh.new()
		slot.trail = _make_mi("OrbTrail_%d" % i, slot.trail_mesh, trail_mat)

		slot.burst_ring = _make_mi("OrbBurstRing_%d" % i, ring_quad, slot.burst_mat)
		slot.burst_ring.rotation.x = -PI * 0.5
		slot.burst_low = _make_mi("OrbBurstLow_%d" % i, ribbon_ring_mesh, slot.splash_mat)
		slot.burst_mid = _make_mi("OrbBurstMid_%d" % i, ribbon_ring_mesh, slot.splash_mat)
		slot.burst_high = _make_mi("OrbBurstHigh_%d" % i, ribbon_ring_mesh, slot.splash_mat)
		slot.burst_core = _make_mi("OrbBurstCore_%d" % i, orb_sphere, orb_mat)
		_orbs.append(slot)


func _make_mi(mi_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mi_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.hide()
	add_child(mi)
	return mi
