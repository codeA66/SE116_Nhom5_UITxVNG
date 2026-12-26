class_name AshwingWindBoltFx
extends Node3D
## Xử lý Attack 3 đa lớp V2:
## - Bọc luồng gió trắng dày quanh cánh phải lúc kéo về -> chớp gió dải cong lúc phóng lực
## - Tia laser gió mảnh sắc nhọn 3 lớp xuyên qua Player (gây sát thương 1 lần rồi bay tiếp), CHỈ phát nổ khi chạm tường đá
## - Vụ nổ tường 3 tầng dải lụa gió xoáy đa tầng + phễu xoáy (bỏ sao gai và mảnh hộp vuông)
## - 3 lưỡi gió lưỡi liềm sắc lẹm kèm đuôi dải gió cong lướt sát sân tới tận tường đối diện rồi tan 3 tầng.

const PROJECTILE_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_projectile.gdshader")
const BEAM_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_beam.gdshader")
const RING_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_ring.gdshader")
const CONE_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_cone.gdshader")
const TORNADO_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_tornado.gdshader")

const MAX_REBOUND_BLADES: int = 7


class ReboundBlade:
	var active: bool = false
	var shattering: bool = false
	var shatter_age: float = 0.0
	var traveled: float = 0.0
	var max_range: float = 34.0
	var wall_dist: float = 28.0
	var wall_pos: Vector3 = Vector3.ZERO
	var pos: Vector3 = Vector3.ZERO
	var dir: Vector3 = Vector3.FORWARD
	var shatter_pos: Vector3 = Vector3.ZERO
	var hit_done: bool = false
	var mesh_outer: MeshInstance3D
	var mesh_core: MeshInstance3D
	var mesh_wake: MeshInstance3D
	var shatter_low: MeshInstance3D
	var shatter_mid: MeshInstance3D
	var shatter_high: MeshInstance3D
	var shatter_ribbon_mat: ShaderMaterial


var _field: AshwingWindField
var _spin: float = 0.0
var _rng := RandomNumberGenerator.new()
var _shroud_meshes: Array[MeshInstance3D] = []
var _shroud_mat: ShaderMaterial

var _launch_age: float = -1.0
var _launch_origin: Vector3 = Vector3.ZERO
var _launch_ring: MeshInstance3D
var _launch_flash: MeshInstance3D
var _launch_mat: ShaderMaterial
var _launch_flash_mat: ShaderMaterial

var _bolt_active: bool = false
var _bolt_origin: Vector3 = Vector3.ZERO
var _bolt_pos: Vector3 = Vector3.ZERO
var _bolt_dir: Vector3 = Vector3.FORWARD
var _bolt_traveled: float = 0.0
var _bolt_wall_dist: float = 16.0
var _bolt_wall_pos: Vector3 = Vector3.ZERO
var _bolt_wall_normal: Vector3 = Vector3.FORWARD
var _bolt_hit_done: bool = false
var _bolt_sfx_alt: bool = false
var _bolt_core: MeshInstance3D
var _bolt_fins: MeshInstance3D
var _bolt_rings: Array[MeshInstance3D] = []

var _blast_age: float = -1.0
var _blast_center: Vector3 = Vector3.ZERO
var _blast_ring_low: MeshInstance3D
var _blast_ring_mid: MeshInstance3D
var _blast_ring_high: MeshInstance3D
var _blast_ring_crown: MeshInstance3D
var _blast_vortex: MeshInstance3D
var _blast_coils: MeshInstance3D
var _blast_ring_ground: MeshInstance3D
var _blast_ribbon_mat: ShaderMaterial
var _blast_ring_mat: ShaderMaterial
var _blast_vortex_mat: ShaderMaterial
var _blast_coils_mat: ShaderMaterial

var _rebound_blades: Array[ReboundBlade] = []


func setup(wind_field: AshwingWindField) -> void:
	_field = wind_field
	_rng.randomize()
	_build_shroud()
	_build_bolt_and_blast()
	_build_rebounds()
	set_physics_process(false)


func update_wing_shroud(shoulder_pos: Vector3, wrist_pos: Vector3, tip_pos: Vector3, peel_progress: float, alpha: float) -> void:
	if alpha <= 0.01:
		hide_wing_shroud()
		return
	var peel := clampf(peel_progress, 0.0, 1.0)
	_shroud_mat.set_shader_parameter(&"alpha_mult", alpha * (1.05 - peel * 0.68))
	var forward := (tip_pos - wrist_pos).normalized()
	var pts := [
		shoulder_pos.lerp(wrist_pos, 0.55 + peel * 0.35),
		wrist_pos.lerp(tip_pos, 0.45 + peel * 0.45),
		tip_pos + forward * (0.35 + peel * 1.4),
		shoulder_pos.lerp(tip_pos, 0.48 + peel * 0.45),
	]
	var dirs := [
		(wrist_pos - shoulder_pos).normalized(),
		forward,
		forward,
		(tip_pos - shoulder_pos).normalized(),
	]
	for i: int in _shroud_meshes.size():
		var mi := _shroud_meshes[i]
		var w := 1.28 - peel * 0.35 if i < 3 else 0.92
		var l := 1.65 if i < 3 else 2.2
		mi.global_transform = _field.align_along_direction(dirs[i], pts[i], Vector3(w, l, w))
		mi.show()


func hide_wing_shroud() -> void:
	for mi: MeshInstance3D in _shroud_meshes:
		mi.hide()


func fire_wing_bolt(origin: Vector3, dir_xz: Vector3) -> void:
	hide_wing_shroud()
	_field.ensure_arena_bounds()
	_bolt_dir = dir_xz.slide(Vector3.UP).normalized()
	if _bolt_dir.is_zero_approx():
		_bolt_dir = _field.boss.get_facing_direction()
	_bolt_origin = _field.clamp_origin_inside_arena(Vector3(origin.x, _field.arena_center.y + 0.78, origin.z), 0.85)

	# Tính sẵn chính xác khoảng cách tới mặt tường lan can phía trước; tia chỉ nổ đúng tại mặt tường này.
	var wall_info := _field.probe_forward_wall(_bolt_origin, _bolt_dir, 48.0, 1.0)
	_bolt_wall_dist = maxf(float(wall_info.dist), 2.5)
	_bolt_wall_pos = Vector3(wall_info.pos.x, _field.arena_center.y + 0.40, wall_info.pos.z)
	_bolt_wall_normal = wall_info.inward

	_bolt_traveled = 0.0
	_bolt_pos = _bolt_origin
	_bolt_hit_done = false
	_bolt_active = true
	_launch_age = 0.0
	_launch_origin = _bolt_pos

	_launch_ring.global_transform = _field.align_along_direction(_bolt_dir, _launch_origin + _bolt_dir * 0.35, Vector3(1.5, 1.2, 1.5))
	_launch_flash.global_transform = _field.align_along_direction(_bolt_dir, _launch_origin, Vector3(1.4, 1.2, 1.4))
	_launch_ring.show()
	_launch_flash.show()
	_launch_mat.set_shader_parameter(&"alpha_mult", 1.15)
	_launch_flash_mat.set_shader_parameter(&"alpha_mult", 1.22)
	ScreenShake.add_trauma_at(0.22, _bolt_pos, 8.0, 24.0)
	if is_instance_valid(_field.boss):
		_field.boss.stop_sfx(&"wing_charge")
		_bolt_sfx_alt = not _bolt_sfx_alt
		_field.boss.play_sfx_at(&"wing_bolt_fire_v2" if _bolt_sfx_alt else &"wing_bolt_fire", _bolt_origin)

	_sync_bolt_meshes()
	_bolt_core.show()
	_bolt_fins.show()
	for r_mi: MeshInstance3D in _bolt_rings:
		r_mi.show()
	set_physics_process(true)


func clear() -> void:
	_bolt_active = false
	_launch_age = -1.0
	_blast_age = -1.0
	hide_wing_shroud()
	_launch_ring.hide()
	_launch_flash.hide()
	_bolt_core.hide()
	_bolt_fins.hide()
	for r_mi: MeshInstance3D in _bolt_rings:
		r_mi.hide()
	_blast_ring_low.hide()
	_blast_ring_mid.hide()
	_blast_ring_high.hide()
	_blast_ring_crown.hide()
	_blast_vortex.hide()
	_blast_coils.hide()
	_blast_ring_ground.hide()
	for blade: ReboundBlade in _rebound_blades:
		blade.active = false
		blade.shattering = false
		blade.mesh_outer.hide()
		blade.mesh_core.hide()
		blade.mesh_wake.hide()
		blade.shatter_low.hide()
		blade.shatter_mid.hide()
		blade.shatter_high.hide()
	set_physics_process(false)


func is_bolt_or_blast_active() -> bool:
	if _bolt_active or _blast_age >= 0.0 or _launch_age >= 0.0:
		return true
	for blade: ReboundBlade in _rebound_blades:
		if blade.active or blade.shattering:
			return true
	return false


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_field) or not is_instance_valid(_field.boss):
		clear()
		return
	_spin += delta
	var any_busy := false
	if _launch_age >= 0.0:
		any_busy = true
		_step_launch(delta)
	if _bolt_active:
		any_busy = true
		_step_bolt(delta)
	if _blast_age >= 0.0:
		any_busy = true
		_step_blast(delta)
	for blade: ReboundBlade in _rebound_blades:
		if blade.active or blade.shattering:
			any_busy = true
			_step_rebound_blade(blade, delta)
	if not any_busy:
		set_physics_process(false)


func _step_launch(delta: float) -> void:
	_launch_age += delta
	var u := clampf(_launch_age / 0.26, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.0)
	_launch_ring.scale = Vector3(1.5 + ease_u * 1.8, 1.1 + ease_u * 0.9, 1.5 + ease_u * 1.8)
	var flash_xf := _field.align_along_direction(_bolt_dir, _launch_origin, Vector3(1.4 + ease_u * 1.9, 1.1 + ease_u * 0.4, 1.4 + ease_u * 1.9))
	flash_xf.basis = flash_xf.basis * Basis(Vector3.UP, _launch_age * 6.5)
	_launch_flash.global_transform = flash_xf
	var fade := 1.0 - smoothstep(0.25, 1.0, u)
	_launch_mat.set_shader_parameter(&"alpha_mult", fade * 1.15)
	_launch_flash_mat.set_shader_parameter(&"alpha_mult", fade * 1.22)
	if u >= 1.0:
		_launch_age = -1.0
		_launch_ring.hide()
		_launch_flash.hide()


func _sync_bolt_meshes() -> void:
	var d := _field.data
	var r := d.wing_bolt_radius
	var vis_len := clampf(_bolt_traveled + 1.2, 1.4, d.wing_bolt_length)
	_bolt_core.global_transform = _field.align_along_direction(_bolt_dir, _bolt_pos, Vector3(r, vis_len, r))
	var fin_xf := _field.align_along_direction(_bolt_dir, _bolt_pos, Vector3(r * 1.15, vis_len, r * 1.15))
	fin_xf.basis = fin_xf.basis * Basis(Vector3.UP, _spin * 15.0)
	_bolt_fins.global_transform = fin_xf
	var ring_offsets := [-0.18, -0.46, -0.74]
	var ring_scales := [1.55, 1.85, 1.35]
	for i: int in _bolt_rings.size():
		var c := _bolt_pos + _bolt_dir * (vis_len * float(ring_offsets[i]))
		var rs := r * float(ring_scales[i])
		_bolt_rings[i].global_transform = _field.align_along_direction(_bolt_dir, c, Vector3(rs, 0.72, rs))


func _step_bolt(delta: float) -> void:
	var d := _field.data
	var prev_pos := _bolt_pos
	_bolt_traveled = minf(_bolt_wall_dist, _bolt_traveled + d.wing_bolt_speed * delta)
	_bolt_pos = _bolt_origin + _bolt_dir * _bolt_traveled

	# Trúng hoặc Player lướt qua chỉ nhận sát thương 1 lần; tia vẫn bay xuyên qua cho tới khi đâm trúng tường đá.
	if not _bolt_hit_done:
		if _check_bolt_player_hit(prev_pos, _bolt_pos, d.wing_bolt_radius + 0.42):
			_bolt_hit_done = true

	if _bolt_traveled >= _bolt_wall_dist - 0.05:
		_detonate_wall_blast(_bolt_wall_pos, _bolt_wall_normal)
		return

	_sync_bolt_meshes()


func _check_bolt_player_hit(seg_a: Vector3, seg_b: Vector3, hit_radius: float) -> bool:
	var a2 := Vector2(seg_a.x, seg_a.z)
	var b2 := Vector2(seg_b.x, seg_b.z)
	var ab := b2 - a2
	var len_sq := ab.length_squared()
	if is_instance_valid(_field.boss.target):
		var p := _field.boss.target as Node3D
		if p != null:
			var p2 := Vector2(p.global_position.x, p.global_position.z)
			var t := 0.0 if len_sq < 0.0001 else clampf((p2 - a2).dot(ab) / len_sq, 0.0, 1.0)
			var closest2 := a2 + ab * t
			var sample_pt := Vector3(closest2.x, _bolt_origin.y, closest2.y)
			if _field.damage_sphere(sample_pt, hit_radius, _field.data.wing_bolt_damage, 8.5, _bolt_origin) > 0:
				return true
	var mid := (seg_a + seg_b) * 0.5
	return _field.damage_sphere(mid, hit_radius, _field.data.wing_bolt_damage, 8.5, _bolt_origin) > 0


func _detonate_wall_blast(blast_pos: Vector3, _rebound_dir: Vector3) -> void:
	var d := _field.data
	_bolt_active = false
	_bolt_core.hide()
	_bolt_fins.hide()
	for r_mi: MeshInstance3D in _bolt_rings:
		r_mi.hide()

	_blast_center = blast_pos
	_blast_age = 0.0
	var floor_y := _field.arena_center.y
	var rot_0 := _rng.randf_range(0.0, TAU)

	_blast_ring_low.global_position = Vector3(blast_pos.x, floor_y + 0.18, blast_pos.z)
	_blast_ring_low.rotation.y = rot_0
	_blast_ring_low.scale = Vector3(1.0, 1.0, 1.0)
	_blast_ring_low.show()

	_blast_ring_mid.global_position = Vector3(blast_pos.x, floor_y + 1.10, blast_pos.z)
	_blast_ring_mid.rotation.y = rot_0 + 1.05
	_blast_ring_mid.scale = Vector3(0.92, 1.0, 0.92)
	_blast_ring_mid.show()

	_blast_ring_high.global_position = Vector3(blast_pos.x, floor_y + 2.40, blast_pos.z)
	_blast_ring_high.rotation.y = rot_0 + 2.10
	_blast_ring_high.scale = Vector3(0.84, 1.0, 0.84)
	_blast_ring_high.show()

	_blast_ring_crown.global_position = Vector3(blast_pos.x, floor_y + 3.90, blast_pos.z)
	_blast_ring_crown.rotation.y = rot_0 + 3.15
	_blast_ring_crown.scale = Vector3(0.76, 1.0, 0.76)
	_blast_ring_crown.show()

	_blast_vortex.global_position = Vector3(blast_pos.x, floor_y + 0.12, blast_pos.z)
	_blast_vortex.show()
	_blast_coils.global_position = Vector3(blast_pos.x, floor_y + 0.12, blast_pos.z)
	_blast_coils.show()
	_blast_ring_ground.global_position = Vector3(blast_pos.x, floor_y + 0.14, blast_pos.z)
	_blast_ring_ground.scale = Vector3(1.0, 1.0, 1.0)
	_blast_ring_ground.show()

	_field.damage_sphere(blast_pos, d.wing_wall_blast_radius, d.wing_wall_blast_damage, d.wing_wall_blast_knockback, blast_pos)
	ScreenShake.add_trauma_at(0.58, blast_pos, 12.0, 32.0)
	if is_instance_valid(_field.boss):
		_field.boss.play_sfx_at(&"wall_wind_blast", blast_pos)
	# Đã bỏ 3 vệt gió trượt sàn khi tia laser gió Phase 1 trúng tường.


func _spawn_rebound_blades(origin: Vector3, center_dir: Vector3) -> void:
	var d := _field.data
	var count := mini(d.wing_rebound_blade_count, MAX_REBOUND_BLADES)
	if count <= 0:
		return
	var safe_origin := _field.clamp_origin_inside_arena(Vector3(origin.x, _field.arena_center.y + 0.14, origin.z), 0.85)
	var spread := deg_to_rad(d.wing_rebound_spread_deg)
	for i: int in count:
		var blade := _rebound_blades[i]
		var offset_ang := 0.0 if count == 1 else lerpf(-spread, spread, float(i) / float(count - 1))
		blade.dir = center_dir.rotated(Vector3.UP, offset_ang).normalized()
		blade.pos = Vector3(safe_origin.x, _field.arena_center.y + 0.14, safe_origin.z)
		blade.traveled = 0.0
		blade.max_range = d.wing_rebound_range
		var opp_info := _field.probe_forward_wall(blade.pos, blade.dir, d.wing_rebound_range, 1.0)
		blade.wall_dist = minf(d.wing_rebound_range, maxf(float(opp_info.dist), 3.0))
		blade.wall_pos = Vector3(opp_info.pos.x, _field.arena_center.y + 0.14, opp_info.pos.z)
		blade.shatter_pos = blade.wall_pos
		blade.hit_done = false
		blade.active = true
		blade.shattering = false
		var yaw := atan2(blade.dir.x, blade.dir.z)
		blade.mesh_outer.global_position = blade.pos
		blade.mesh_outer.rotation.y = yaw
		blade.mesh_core.global_position = blade.pos + blade.dir * 0.18 + Vector3.UP * 0.04
		blade.mesh_core.rotation.y = yaw
		blade.mesh_wake.global_position = blade.pos
		blade.mesh_wake.rotation = Vector3(0.0, yaw, 0.0)
		blade.mesh_outer.show()
		blade.mesh_core.show()
		blade.mesh_wake.show()
		blade.shatter_low.hide()
		blade.shatter_mid.hide()
		blade.shatter_high.hide()


func _step_rebound_blade(blade: ReboundBlade, delta: float) -> void:
	if blade.shattering:
		blade.shatter_age += delta
		var u := clampf(blade.shatter_age / 0.46, 0.0, 1.0)
		var ease_u := 1.0 - pow(1.0 - u, 2.1)
		var r := lerpf(1.2, 3.8, ease_u)
		blade.shatter_low.global_position.y = blade.shatter_pos.y + lerpf(0.12, 0.50, ease_u)
		blade.shatter_low.scale = Vector3(r, 1.0 + 0.15 * ease_u, r)
		blade.shatter_low.rotation.y += delta * 4.5
		blade.shatter_mid.global_position.y = blade.shatter_pos.y + lerpf(0.42, 1.35, ease_u)
		blade.shatter_mid.scale = Vector3(r * 0.88, 1.0 + 0.25 * ease_u, r * 0.88)
		blade.shatter_mid.rotation.y += delta * 5.8
		blade.shatter_high.global_position.y = blade.shatter_pos.y + lerpf(0.82, 2.35, ease_u)
		blade.shatter_high.scale = Vector3(r * 0.76, 1.0 + 0.35 * ease_u, r * 0.76)
		blade.shatter_high.rotation.y += delta * 6.9
		blade.shatter_ribbon_mat.set_shader_parameter(&"alpha_mult", (1.0 - smoothstep(0.32, 1.0, u)) * 1.24)
		if u >= 1.0:
			blade.shattering = false
			blade.shatter_low.hide()
			blade.shatter_mid.hide()
			blade.shatter_high.hide()
		return

	var d := _field.data
	var step := minf(d.wing_rebound_speed * delta, maxf(blade.wall_dist - blade.traveled, 0.0))
	var next_pos := blade.pos + blade.dir * step
	blade.traveled += step

	if not blade.hit_done:
		if _field.damage_sphere(next_pos + Vector3.UP * 0.5, 1.55, d.wing_rebound_damage, 7.5, blade.pos) > 0:
			blade.hit_done = true

	if blade.traveled >= blade.wall_dist - 0.15:
		blade.active = false
		blade.shattering = true
		blade.shatter_age = 0.0
		blade.shatter_pos = blade.wall_pos
		blade.mesh_outer.hide()
		blade.mesh_core.hide()
		blade.mesh_wake.hide()
		var rot_0 := atan2(blade.dir.x, blade.dir.z)
		blade.shatter_low.global_position = blade.shatter_pos + Vector3.UP * 0.12
		blade.shatter_low.rotation.y = rot_0
		blade.shatter_low.scale = Vector3(1.2, 1.0, 1.2)
		blade.shatter_mid.global_position = blade.shatter_pos + Vector3.UP * 0.42
		blade.shatter_mid.rotation.y = rot_0 + 1.05
		blade.shatter_mid.scale = Vector3(1.05, 1.0, 1.05)
		blade.shatter_high.global_position = blade.shatter_pos + Vector3.UP * 0.82
		blade.shatter_high.rotation.y = rot_0 + 2.15
		blade.shatter_high.scale = Vector3(0.90, 1.0, 0.90)
		blade.shatter_low.show()
		blade.shatter_mid.show()
		blade.shatter_high.show()
		blade.shatter_ribbon_mat.set_shader_parameter(&"alpha_mult", 1.24)
		if is_instance_valid(_field.boss):
			_field.boss.play_sfx_at(&"blade_shatter", blade.shatter_pos, 0.0, 0.0, 0.12)
		return

	blade.pos = next_pos
	blade.mesh_outer.global_position = blade.pos
	blade.mesh_core.global_position = blade.pos + blade.dir * 0.18 + Vector3.UP * 0.04
	blade.mesh_wake.global_position = blade.pos


func _step_blast(delta: float) -> void:
	var d := _field.data
	_blast_age += delta
	var u := clampf(_blast_age / 0.78, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.2)
	var r := lerpf(1.1, d.wing_wall_blast_radius, ease_u)
	var floor_y := _field.arena_center.y

	_blast_ring_low.global_position.y = floor_y + lerpf(0.18, 0.95, ease_u)
	_blast_ring_low.scale = Vector3(r * 1.08, 1.0 + 0.30 * ease_u, r * 1.08)
	_blast_ring_low.rotation.y += delta * 4.5
	_blast_ring_mid.global_position.y = floor_y + lerpf(1.10, 3.45, ease_u)
	_blast_ring_mid.scale = Vector3(r * 0.94, 1.0 + 0.50 * ease_u, r * 0.94)
	_blast_ring_mid.rotation.y += delta * 5.8
	_blast_ring_high.global_position.y = floor_y + lerpf(2.40, 6.20, ease_u)
	_blast_ring_high.scale = Vector3(r * 0.82, 1.0 + 0.65 * ease_u, r * 0.82)
	_blast_ring_high.rotation.y += delta * 7.0
	_blast_ring_crown.global_position.y = floor_y + lerpf(3.90, 9.20, ease_u)
	_blast_ring_crown.scale = Vector3(r * 0.72, 1.0 + 0.75 * ease_u, r * 0.72)
	_blast_ring_crown.rotation.y += delta * 8.2

	_blast_vortex.scale = Vector3(r * 0.66, lerpf(2.2, 9.5, ease_u), r * 0.66)
	_blast_coils.scale = Vector3(r * 0.68, lerpf(2.4, 9.8, ease_u), r * 0.68)
	_blast_ring_ground.scale = Vector3(r * 1.35, r * 1.35, 1.0)

	var fade := 1.0 - smoothstep(0.36, 1.0, u)
	_blast_ribbon_mat.set_shader_parameter(&"alpha_mult", fade * 1.25)
	_blast_ring_mat.set_shader_parameter(&"alpha_mult", fade * 1.08)
	_blast_vortex_mat.set_shader_parameter(&"alpha_mult", fade * 0.92)
	_blast_coils_mat.set_shader_parameter(&"alpha_mult", fade * 1.15)
	if u >= 1.0:
		_blast_age = -1.0
		_blast_ring_low.hide()
		_blast_ring_mid.hide()
		_blast_ring_high.hide()
		_blast_ring_crown.hide()
		_blast_vortex.hide()
		_blast_coils.hide()
		_blast_ring_ground.hide()


func _build_shroud() -> void:
	_shroud_mat = ShaderMaterial.new()
	_shroud_mat.shader = PROJECTILE_SHADER
	_shroud_mat.set_shader_parameter(&"mode", 3.0)
	_shroud_mat.set_shader_parameter(&"color_edge", Color(0.88, 0.99, 1.0))
	_shroud_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
	_shroud_mat.set_shader_parameter(&"spin_speed", 14.0)

	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.28
	cyl.bottom_radius = 0.68
	cyl.height = 1.25
	cyl.radial_segments = 10
	cyl.cap_top = false
	cyl.cap_bottom = false
	for i: int in 4:
		var mi := _make_mi("WingShroud_%d" % i, cyl, _shroud_mat)
		_shroud_meshes.append(mi)


func _build_bolt_and_blast() -> void:
	_launch_mat = ShaderMaterial.new()
	_launch_mat.shader = RING_SHADER
	_launch_mat.set_shader_parameter(&"mode", 1.0)
	_launch_mat.set_shader_parameter(&"progress", 1.0)
	var launch_cyl := CylinderMesh.new()
	launch_cyl.top_radius = 1.2
	launch_cyl.bottom_radius = 0.5
	launch_cyl.height = 0.85
	launch_cyl.radial_segments = 16
	launch_cyl.cap_top = false
	launch_cyl.cap_bottom = false
	_launch_ring = _make_mi("WingLaunchRing", launch_cyl, _launch_mat)

	_launch_flash_mat = ShaderMaterial.new()
	_launch_flash_mat.shader = PROJECTILE_SHADER
	_launch_flash_mat.set_shader_parameter(&"mode", 2.0)
	_launch_flash_mat.set_shader_parameter(&"color_edge", Color(0.45, 0.96, 1.0))
	_launch_flash_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
	_launch_flash_mat.set_shader_parameter(&"spin_speed", 14.0)
	var launch_ribbon := AshwingWindMeshes.build_wind_ribbon_ring_mesh(3, 2.5, 0.55, 1.15, 0.14)
	_launch_flash = _make_mi("WingLaunchFlash", launch_ribbon, _launch_flash_mat)

	var core_mat := ShaderMaterial.new()
	core_mat.shader = BEAM_SHADER
	core_mat.set_shader_parameter(&"mode", 1.0)
	_bolt_core = _make_mi("WingWindLanceCore", AshwingWindMeshes.build_lance_mesh(), core_mat)

	var helix_mat := ShaderMaterial.new()
	helix_mat.shader = BEAM_SHADER
	helix_mat.set_shader_parameter(&"mode", 2.0)
	_bolt_fins = _make_mi("WingWindLanceHelix", AshwingWindMeshes.build_lance_helix_mesh(), helix_mat)

	var sonic_cyl := CylinderMesh.new()
	sonic_cyl.top_radius = 1.35
	sonic_cyl.bottom_radius = 0.92
	sonic_cyl.height = 0.34
	sonic_cyl.radial_segments = 14
	sonic_cyl.cap_top = false
	sonic_cyl.cap_bottom = false
	var sonic_mat := ShaderMaterial.new()
	sonic_mat.shader = RING_SHADER
	sonic_mat.set_shader_parameter(&"mode", 1.0)
	sonic_mat.set_shader_parameter(&"progress", 1.0)
	for i: int in 3:
		_bolt_rings.append(_make_mi("BoltSonicRing_%d" % i, sonic_cyl, sonic_mat))

	_blast_ribbon_mat = ShaderMaterial.new()
	_blast_ribbon_mat.shader = PROJECTILE_SHADER
	_blast_ribbon_mat.set_shader_parameter(&"mode", 2.0)
	_blast_ribbon_mat.set_shader_parameter(&"color_edge", Color(0.42, 0.94, 1.0))
	_blast_ribbon_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
	_blast_ribbon_mat.set_shader_parameter(&"spin_speed", 12.0)

	_blast_ring_mat = ShaderMaterial.new()
	_blast_ring_mat.shader = RING_SHADER
	_blast_ring_mat.set_shader_parameter(&"mode", 0.0)

	_blast_vortex_mat = ShaderMaterial.new()
	_blast_vortex_mat.shader = TORNADO_SHADER
	_blast_vortex_mat.set_shader_parameter(&"mode", 0.0)
	_blast_vortex_mat.set_shader_parameter(&"color_outer", Color(0.18, 0.72, 0.92))
	_blast_vortex_mat.set_shader_parameter(&"color_core", Color(0.75, 0.97, 1.0))
	_blast_vortex_mat.set_shader_parameter(&"spin_speed", 11.0)

	_blast_coils_mat = ShaderMaterial.new()
	_blast_coils_mat.shader = TORNADO_SHADER
	_blast_coils_mat.set_shader_parameter(&"mode", 1.0)
	_blast_coils_mat.set_shader_parameter(&"color_outer", Color(0.38, 0.92, 1.0))
	_blast_coils_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
	_blast_coils_mat.set_shader_parameter(&"spin_speed", 12.5)

	var blast_ribbon := AshwingWindMeshes.build_wind_ribbon_ring_mesh(4, 2.55, 0.52, 1.20, 0.24)
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_blast_ring_low = _make_mi("WallBlastRibbonLow", blast_ribbon, _blast_ribbon_mat)
	_blast_ring_mid = _make_mi("WallBlastRibbonMid", blast_ribbon, _blast_ribbon_mat)
	_blast_ring_high = _make_mi("WallBlastRibbonHigh", blast_ribbon, _blast_ribbon_mat)
	_blast_ring_crown = _make_mi("WallBlastRibbonCrown", blast_ribbon, _blast_ribbon_mat)
	_blast_vortex = _make_mi("WallBlastVortex", AshwingWindMeshes.build_tornado_funnel_mesh(), _blast_vortex_mat)
	_blast_coils = _make_mi("WallBlastCoils", AshwingWindMeshes.build_tornado_coils_mesh(), _blast_coils_mat)
	_blast_ring_ground = _make_mi("WallBlastRingGround", quad, _blast_ring_mat)
	_blast_ring_ground.rotation.x = -PI * 0.5


func _build_rebounds() -> void:
	var outer_mesh := AshwingWindMeshes.build_rebound_blade_mesh(1.38, 1.18)
	var core_mesh := AshwingWindMeshes.build_rebound_blade_mesh(1.08, 0.94)
	var wake_mesh := AshwingWindMeshes.build_blade_slipstream_wake_mesh(1.38)
	var shatter_ribbon := AshwingWindMeshes.build_wind_ribbon_ring_mesh(3, 2.75, 0.52, 1.18, 0.20)

	var outer_mat := ShaderMaterial.new()
	outer_mat.shader = CONE_SHADER
	outer_mat.set_shader_parameter(&"mode", 3.0)
	outer_mat.set_shader_parameter(&"arena_radius", 0.0)
	outer_mat.set_shader_parameter(&"color_edge", Color(0.24, 0.92, 1.0))
	outer_mat.set_shader_parameter(&"color_core", Color(0.95, 1.0, 1.0))
	outer_mat.set_shader_parameter(&"alpha_mult", 1.22)

	var core_mat := ShaderMaterial.new()
	core_mat.shader = CONE_SHADER
	core_mat.set_shader_parameter(&"mode", 3.0)
	core_mat.set_shader_parameter(&"arena_radius", 0.0)
	core_mat.set_shader_parameter(&"color_edge", Color(0.86, 0.99, 1.0))
	core_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
	core_mat.set_shader_parameter(&"alpha_mult", 1.25)

	var wake_mat := ShaderMaterial.new()
	wake_mat.shader = CONE_SHADER
	wake_mat.set_shader_parameter(&"mode", 4.0)
	wake_mat.set_shader_parameter(&"arena_radius", 0.0)
	wake_mat.set_shader_parameter(&"color_edge", Color(0.28, 0.92, 1.0))
	wake_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
	wake_mat.set_shader_parameter(&"alpha_mult", 1.05)

	for i: int in MAX_REBOUND_BLADES:
		var blade := ReboundBlade.new()
		blade.shatter_ribbon_mat = ShaderMaterial.new()
		blade.shatter_ribbon_mat.shader = PROJECTILE_SHADER
		blade.shatter_ribbon_mat.set_shader_parameter(&"mode", 2.0)
		blade.shatter_ribbon_mat.set_shader_parameter(&"color_edge", Color(0.45, 0.94, 1.0))
		blade.shatter_ribbon_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
		blade.shatter_ribbon_mat.set_shader_parameter(&"spin_speed", 11.5)
		blade.mesh_outer = _make_mi("ReboundOuter_%d" % i, outer_mesh, outer_mat)
		blade.mesh_core = _make_mi("ReboundCore_%d" % i, core_mesh, core_mat)
		blade.mesh_wake = _make_mi("ReboundWake_%d" % i, wake_mesh, wake_mat)
		blade.shatter_low = _make_mi("ReboundShatterLow_%d" % i, shatter_ribbon, blade.shatter_ribbon_mat)
		blade.shatter_mid = _make_mi("ReboundShatterMid_%d" % i, shatter_ribbon, blade.shatter_ribbon_mat)
		blade.shatter_high = _make_mi("ReboundShatterHigh_%d" % i, shatter_ribbon, blade.shatter_ribbon_mat)
		_rebound_blades.append(blade)


func _make_mi(mi_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mi_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.hide()
	add_child(mi)
	return mi
