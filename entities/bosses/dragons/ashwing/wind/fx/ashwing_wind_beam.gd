class_name AshwingWindBeam
extends Node3D
## Xử lý hiệu ứng & sát thương cho:
## - Bite: cầu xoáy cố định kích thước -> nổ dải gió cong + sóng gió lưỡi liềm sắc nét lan tới tường + luồng gió hằn sàn làm chậm nhẹ.
## - Attack 4: cầu lõi vòng xoay -> beam gió khổng lồ chạm tường giữ 2.0s;
##   trúng thì tan ngay (không tách), hụt hết 2.0s sẽ tách từ tường thành 8 cục gió trắng (2 đợt 4+4 lệch nhịp), tồn tại 6.0s.

signal beam_hit_player

const PROJECTILE_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_projectile.gdshader")
const BEAM_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_beam.gdshader")
const RING_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_ring.gdshader")
const CONE_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_cone.gdshader")

const MAX_SPLIT_ORBS: int = 12
const ORB_TRAIL_SAMPLES: int = 24
const MINI_POP_POOL: int = 12
const P2_OUTER_COL := Color(0.08, 0.84, 0.92)
const P2_BODY_COL := Color(0.282, 0.949, 0.902)
const P2_CORE_COL := Color(0.92, 1.0, 0.99)
const CONE_MESH_SPAN: float = 44.0


class HomingOrb:
	var active: bool = false
	var is_phase2: bool = false
	var age: float = 0.0
	var duration: float = 6.0
	var speed: float = 7.5
	var hit_damage: int = DamageInfo.BASE_HIT
	var retarget_interval: float = 0.10
	var turn_rate_deg: float = 105.0
	var expire_blast_radius: float = 0.0
	var expire_damage: int = 0
	var retarget_timer: float = 0.0
	var sample_timer: float = 0.0
	var spiral_sign: float = 1.0
	var phase: float = 0.0
	var pos: Vector3 = Vector3.ZERO
	var vel_dir: Vector3 = Vector3.FORWARD
	var locked_target: Vector3 = Vector3.ZERO
	var trail_pts := PackedVector3Array()
	var mesh: MeshInstance3D
	var shell: MeshInstance3D
	var trail: MeshInstance3D
	var trail_mesh: ImmediateMesh


class MiniPop:
	var active: bool = false
	var age: float = 0.0
	var scale_val: float = 1.0
	var pos: Vector3 = Vector3.ZERO
	var ring: MeshInstance3D
	var ribbon: MeshInstance3D
	var ring_mat: ShaderMaterial
	var ribbon_mat: ShaderMaterial


var _field: AshwingWindField
var _spin: float = 0.0

# Bite VFX & Scar Slow
var _bite_orb_root: Node3D
var _bite_orb_mesh: MeshInstance3D
var _bite_spirals: Array[MeshInstance3D] = []
var _cone_active: bool = false
var _cone_origin: Vector3 = Vector3.ZERO
var _cone_dir: Vector3 = Vector3.FORWARD
var _cone_radius: float = 1.6
var _cone_max_dist: float = 16.0
var _cone_hit_done: bool = false
var _cone_dissipate_played: bool = false
var _cone_fade: float = 0.0
var _scar_age: float = -1.0
var _scar_alpha: float = 0.0
var _slam_age: float = -1.0
var _slam_origin: Vector3 = Vector3.ZERO
var _scar_slow_target: Node3D = null
var _slowed_player: Player = null

var _cone_front: MeshInstance3D
var _cone_surge: MeshInstance3D
var _cone_rays: MeshInstance3D
var _cone_scar: MeshInstance3D
var _cone_front_mat: ShaderMaterial
var _cone_surge_mat: ShaderMaterial
var _cone_rays_mat: ShaderMaterial
var _cone_scar_mat: ShaderMaterial
var _slam_low: MeshInstance3D
var _slam_high: MeshInstance3D
var _slam_mat: ShaderMaterial

# Attack 4 Giant Beam + Staggered 8 Split Monochrome White Orbs
var _core_root: Node3D
var _core_crystal: MeshInstance3D
var _core_ring_a: MeshInstance3D
var _core_ring_b: MeshInstance3D

var _beam_active: bool = false
var _beam_hit_player_done: bool = false
var _beam_origin: Vector3 = Vector3.ZERO
var _beam_wall_pos: Vector3 = Vector3.ZERO
var _beam_inward_normal: Vector3 = Vector3.FORWARD
var _beam_dir: Vector3 = Vector3.FORWARD
var _beam_cur_len: float = 0.0
var _beam_target_len: float = 14.0
var _beam_hold_elapsed: float = 0.0
var _cur_beam_radius: float = 1.75
var _cur_beam_height_scale: float = 1.25
var _cur_beam_hold_dur: float = 2.0
var _cur_beam_damage: int = 100
var _cur_split_count: int = 8
var _cur_split_speed: float = 7.5
var _cur_split_duration: float = 6.0
var _cur_split_retarget: float = 0.10
var _cur_split_turn_deg: float = 105.0
var _cur_split_wave_delay: float = 0.45
var _cur_split_expire_blast_radius: float = 0.0
var _cur_split_expire_damage: int = 0
var _cur_is_phase2: bool = false
var _cur_spawn_split_orbs: bool = true
var _homing_target: Node3D = null
var _beam_outer: MeshInstance3D
var _beam_core: MeshInstance3D
var _beam_helix: MeshInstance3D
var _beam_muzzle_a: MeshInstance3D
var _beam_muzzle_b: MeshInstance3D
var _beam_wall_face: MeshInstance3D
var _beam_wall_floor: MeshInstance3D
var _beam_wall_mat: ShaderMaterial
var _beam_muzzle_mat: ShaderMaterial

var _burst_age: float = -1.0
var _burst_scale: float = 1.0
var _burst_pos: Vector3 = Vector3.ZERO
var _burst_ring: MeshInstance3D
var _burst_low: MeshInstance3D
var _burst_high: MeshInstance3D
var _burst_mat: ShaderMaterial
var _burst_ribbon_mat: ShaderMaterial

var _pending_wave_timer: float = -1.0
var _pending_wave_count: int = 0
var _pending_wave_origin: Vector3 = Vector3.ZERO
var _pending_wave_dir: Vector3 = Vector3.FORWARD
var _homing_orbs: Array[HomingOrb] = []
var _mini_pops: Array[MiniPop] = []
var _p1_orb_mat: ShaderMaterial
var _p1_trail_mat: ShaderMaterial
var _p2_orb_mat: ShaderMaterial
var _p2_trail_mat: ShaderMaterial


func _exit_tree() -> void:
	_clear_scar_slow()


func setup(wind_field: AshwingWindField) -> void:
	_field = wind_field
	top_level = true
	# Trail orb ghi đỉnh ImmediateMesh trực tiếp theo tọa độ thế giới -> phải giữ gốc IDENTITY để không bị lệch theo vị trí boss.
	global_transform = Transform3D.IDENTITY
	_build_bite_fx()
	_build_beam_fx()
	_build_homing_pool()
	_build_mini_pop_pool()
	set_physics_process(false)


func show_bite_charge(mouth_pos: Vector3, spin_delta: float) -> void:
	_spin += spin_delta
	var r := _field.data.bite_charge_orb_radius
	_bite_orb_root.global_position = mouth_pos
	_bite_orb_root.scale = Vector3.ONE * r
	_bite_orb_root.show()
	_bite_orb_mesh.rotation.y = _spin * 5.6
	for i: int in _bite_spirals.size():
		_bite_spirals[i].rotation.y = _spin * (6.8 + float(i) * 1.4) + float(i) * (TAU / 4.0)


func hide_bite_charge() -> void:
	_bite_orb_root.hide()


func fire_bite_cone(origin: Vector3, forward_dir: Vector3) -> void:
	hide_bite_charge()
	_field.ensure_arena_bounds()
	var d := _field.data
	_cone_origin = _field.clamp_origin_inside_arena(Vector3(origin.x, _field.arena_center.y + 0.08, origin.z), 0.85)
	_cone_dir = forward_dir.slide(Vector3.UP).normalized()
	if _cone_dir.is_zero_approx():
		_cone_dir = Vector3.FORWARD

	# Dùng chung probe_forward_wall để đo tới tận tường đá đấu trường (không bị kẹt giữa sân).
	var wall_info := _field.probe_forward_wall(_cone_origin, _cone_dir, d.bite_cone_range, 1.0)
	_cone_max_dist = clampf(float(wall_info.dist) + 0.6, 5.0, CONE_MESH_SPAN)
	_cone_radius = 1.6
	_cone_hit_done = false
	_cone_dissipate_played = false
	_cone_fade = 1.0
	_cone_active = true
	_scar_age = 0.0
	_scar_alpha = 1.0
	_scar_slow_target = _field.boss.target if is_instance_valid(_field.boss) and is_instance_valid(_field.boss.target) else null
	_slam_age = 0.0
	_slam_origin = Vector3(_cone_origin.x, _field.arena_center.y + 0.08, _cone_origin.z)

	var yaw := atan2(_cone_dir.x, _cone_dir.z)
	for mesh_node: MeshInstance3D in [_cone_front, _cone_surge, _cone_rays, _cone_scar]:
		mesh_node.global_position = _cone_origin if mesh_node != _cone_scar else Vector3(_cone_origin.x, _field.arena_center.y + 0.10, _cone_origin.z)
		mesh_node.rotation.y = yaw
		mesh_node.show()
	_cone_front.scale = Vector3(_cone_radius, 1.0, _cone_radius)
	var surge_r := _cone_radius * 0.78
	_cone_surge.global_position = _cone_origin + Vector3.UP * 0.04
	_cone_surge.scale = Vector3(surge_r, 1.0, surge_r)
	_cone_rays.scale = Vector3.ONE
	_cone_scar.scale = Vector3.ONE

	for mat: ShaderMaterial in [_cone_front_mat, _cone_surge_mat, _cone_rays_mat, _cone_scar_mat]:
		mat.set_shader_parameter(&"arena_center", _field.arena_center)
		mat.set_shader_parameter(&"arena_radius", _field.wall_radius + 0.25)
		mat.set_shader_parameter(&"origin_world", _cone_origin)
		mat.set_shader_parameter(&"reveal_radius", _cone_radius)
	_cone_front_mat.set_shader_parameter(&"alpha_mult", 1.18)
	_cone_surge_mat.set_shader_parameter(&"alpha_mult", 0.96)
	_cone_rays_mat.set_shader_parameter(&"alpha_mult", 1.05)
	_cone_scar_mat.set_shader_parameter(&"alpha_mult", 0.92)

	_slam_low.global_position = _slam_origin
	_slam_low.rotation.y = yaw
	_slam_low.scale = Vector3(1.1, 1.0, 1.1)
	_slam_low.show()
	_slam_high.global_position = _slam_origin + Vector3.UP * 0.24
	_slam_high.rotation.y = yaw + 1.1
	_slam_high.scale = Vector3(0.85, 1.0, 0.85)
	_slam_high.show()
	_slam_mat.set_shader_parameter(&"alpha_mult", 1.22)
	if is_instance_valid(_field.boss):
		_field.boss.stop_sfx(&"bite_charge")
		_field.boss.play_sfx_at(&"bite_cone_slam", _cone_origin)
	set_physics_process(true)


func show_beam_charge(mouth_pos: Vector3, pulse_delta: float) -> void:
	_spin += pulse_delta
	_core_root.global_position = mouth_pos
	_core_root.show()
	_core_crystal.rotation = Vector3(_spin * 2.5, _spin * 4.2, 0.0)
	_core_ring_a.rotation.y = _spin * 5.8
	_core_ring_b.rotation.x = -_spin * 4.9


func hide_beam_charge() -> void:
	_core_root.hide()


func fire_wind_beam(origin: Vector3, dir_3d: Vector3) -> void:
	var d := _field.data
	_cur_beam_radius = d.beam_radius
	_cur_beam_height_scale = d.beam_height_scale
	_cur_beam_hold_dur = d.beam_hold_duration
	_cur_beam_damage = d.beam_damage
	_cur_split_count = d.split_orb_count
	_cur_split_speed = d.split_orb_speed
	_cur_split_duration = d.split_orb_duration
	_cur_split_retarget = d.split_orb_retarget_interval
	_cur_split_turn_deg = d.split_orb_turn_rate_deg
	_cur_split_wave_delay = d.split_orb_wave_delay
	_cur_split_expire_blast_radius = 0.0
	_cur_split_expire_damage = 0
	_cur_is_phase2 = false
	_cur_spawn_split_orbs = true
	_launch_beam(origin, dir_3d)


func fire_phase2_wind_beam(origin: Vector3, dir_3d: Vector3, p2: Resource, spawn_split_orbs: bool = true, hold_override: float = -1.0) -> void:
	var d := _field.data
	_cur_beam_radius = d.beam_radius * float(p2.get(&"p2_beam_radius_mult"))
	_cur_beam_height_scale = float(p2.get(&"p2_beam_height_scale"))
	_cur_beam_hold_dur = hold_override if hold_override > 0.0 else float(p2.get(&"p2_beam_hold_duration"))
	_cur_beam_damage = int(p2.get(&"p2_beam_damage"))
	_cur_split_count = int(p2.get(&"p2_split_orb_count"))
	_cur_split_speed = float(p2.get(&"p2_split_orb_speed"))
	_cur_split_duration = float(p2.get(&"p2_split_orb_duration"))
	_cur_split_retarget = float(p2.get(&"p2_split_orb_retarget_interval"))
	_cur_split_turn_deg = float(p2.get(&"p2_split_orb_turn_rate_deg"))
	_cur_split_wave_delay = float(p2.get(&"p2_split_orb_wave_delay"))
	_cur_split_expire_blast_radius = float(p2.get(&"p2_split_orb_expire_blast_radius"))
	_cur_split_expire_damage = int(p2.get(&"p2_split_orb_expire_damage"))
	_cur_is_phase2 = true
	_cur_spawn_split_orbs = spawn_split_orbs
	_launch_beam(origin, dir_3d)


func sweep_beam_direction(new_dir_xz: Vector3) -> void:
	if not _beam_active or not is_instance_valid(_field):
		return
	var flat := new_dir_xz.slide(Vector3.UP).normalized()
	if flat.is_zero_approx():
		return
	_beam_dir = flat
	var hit_info := _field.probe_forward_wall(_beam_origin, _beam_dir, _field.data.beam_max_distance, 1.0)
	var was_full := _beam_cur_len >= _beam_target_len - 0.5
	_beam_target_len = maxf(float(hit_info.dist), 4.0)
	_beam_wall_pos = Vector3(hit_info.pos.x, _beam_origin.y, hit_info.pos.z)
	_beam_inward_normal = hit_info.inward
	if was_full:
		_beam_cur_len = _beam_target_len
	_sync_beam_meshes()


func _launch_beam(origin: Vector3, dir_3d: Vector3) -> void:
	hide_beam_charge()
	_field.ensure_arena_bounds()
	if is_instance_valid(_field.boss) and is_instance_valid(_field.boss.target):
		_homing_target = _field.boss.target as Node3D
	_beam_dir = dir_3d.slide(Vector3.UP).normalized()
	if _beam_dir.is_zero_approx():
		_beam_dir = _field.boss.get_facing_direction()
	var mouth_y := clampf(origin.y, _field.arena_center.y + 1.0, _field.arena_center.y + 3.6)
	_beam_origin = _field.clamp_origin_inside_arena(Vector3(origin.x, mouth_y, origin.z), 0.85)

	# Dò chính xác mặt tường đá đối diện để tia beam chạm tận tường và giữ tới hết thời gian bắn.
	var hit_info := _field.probe_forward_wall(_beam_origin, _beam_dir, _field.data.beam_max_distance, 1.0)
	_beam_target_len = maxf(float(hit_info.dist), 4.0)
	_beam_wall_pos = Vector3(hit_info.pos.x, _beam_origin.y, hit_info.pos.z)
	_beam_inward_normal = hit_info.inward
	_beam_cur_len = minf(2.2, _beam_target_len)
	_beam_hold_elapsed = 0.0
	_beam_hit_player_done = false
	_beam_active = true

	var rx := _cur_beam_radius
	var rz := _cur_beam_radius * _cur_beam_height_scale
	_beam_muzzle_a.global_transform = _field.align_along_direction(_beam_dir, _beam_origin + _beam_dir * 0.28, Vector3(rx * 1.38, 0.95, rz * 1.38))
	_beam_muzzle_b.global_transform = _field.align_along_direction(_beam_dir, _beam_origin + _beam_dir * 0.85, Vector3(rx * 1.12, rx * 1.12, rz * 1.12))
	_beam_muzzle_a.show()
	_beam_muzzle_b.show()
	_beam_outer.show()
	_beam_core.show()
	_beam_helix.show()
	_beam_wall_face.hide()
	_beam_wall_floor.hide()
	_sync_beam_meshes()
	_beam_outer.reset_physics_interpolation()
	_beam_core.reset_physics_interpolation()
	_beam_helix.reset_physics_interpolation()
	_beam_muzzle_a.reset_physics_interpolation()
	_beam_muzzle_b.reset_physics_interpolation()
	_trigger_burst(_beam_origin + _beam_dir * 0.5, 1.4)
	if is_instance_valid(_field.boss):
		_field.boss.stop_sfx(&"beam_charge")
		_field.boss.play_sfx_at(&"beam_fire", _beam_origin)
	set_physics_process(true)


func update_beam_origin(new_origin: Vector3) -> void:
	if not _beam_active or not is_instance_valid(_field):
		return
	var mouth_y := clampf(new_origin.y, _field.arena_center.y + 1.0, _field.arena_center.y + 3.6)
	_beam_origin = _field.clamp_origin_inside_arena(Vector3(new_origin.x, mouth_y, new_origin.z), 0.85)
	_beam_wall_pos.y = _beam_origin.y
	var reached := _beam_cur_len >= _beam_target_len - 0.5
	_beam_target_len = maxf((_beam_wall_pos - _beam_origin).slide(Vector3.UP).dot(_beam_dir), 4.0)
	if reached:
		_beam_cur_len = _beam_target_len
	_sync_beam_meshes()


func clear() -> void:
	_clear_scar_slow()
	if is_instance_valid(_field) and is_instance_valid(_field.boss):
		_field.boss.stop_sfx(&"bite_charge")
		_field.boss.stop_sfx(&"beam_charge")
		_field.boss.stop_sfx(&"beam_fire")
	_cone_active = false
	_cone_dissipate_played = false
	_cone_fade = 0.0
	_scar_age = -1.0
	_scar_alpha = 0.0
	_scar_slow_target = null
	_slam_age = -1.0
	_beam_active = false
	_beam_hit_player_done = false
	_homing_target = null
	_burst_age = -1.0
	_pending_wave_timer = -1.0
	_pending_wave_count = 0
	_bite_orb_root.hide()
	_cone_front.hide()
	_cone_surge.hide()
	_cone_rays.hide()
	_cone_scar.hide()
	_slam_low.hide()
	_slam_high.hide()
	_core_root.hide()
	_hide_beam_meshes()
	_burst_ring.hide()
	_burst_low.hide()
	_burst_high.hide()
	for orb: HomingOrb in _homing_orbs:
		orb.active = false
		orb.mesh.hide()
		orb.shell.hide()
		orb.trail.hide()
	for mp: MiniPop in _mini_pops:
		mp.active = false
		mp.ring.hide()
		mp.ribbon.hide()
	set_physics_process(false)


func active_homing_count() -> int:
	var n := 0
	for orb: HomingOrb in _homing_orbs:
		if orb.active:
			n += 1
	return n


func pending_homing_count() -> int:
	return _pending_wave_count if _pending_wave_timer >= 0.0 else 0


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_field) or not is_instance_valid(_field.boss):
		clear()
		return
	_spin += delta
	var any_busy := false
	if _slam_age >= 0.0:
		any_busy = true
		_step_slam(delta)
	if _cone_active or _cone_fade > 0.01 or _scar_age >= 0.0:
		any_busy = true
		_step_bite_cone(delta)
	if _beam_active:
		any_busy = true
		_step_beam(delta)
	if _burst_age >= 0.0:
		any_busy = true
		_step_burst(delta)
	if _pending_wave_timer >= 0.0:
		any_busy = true
		_pending_wave_timer -= delta
		if _pending_wave_timer <= 0.0:
			var count := _pending_wave_count
			_pending_wave_timer = -1.0
			_pending_wave_count = 0
			if count > 0:
				_spawn_orb_wave(_pending_wave_origin, _pending_wave_dir, count, 1)
				_trigger_burst(_pending_wave_origin, 2.0)
				if is_instance_valid(_field.boss):
					_field.boss.play_sfx_at(&"orb_split", _pending_wave_origin, 0.0, 0.08)

	var cam := get_viewport().get_camera_3d()
	var eye_pos := cam.global_position if cam != null else _field.arena_center + Vector3(0.0, 16.0, 14.0)
	for orb: HomingOrb in _homing_orbs:
		if orb.active:
			any_busy = true
			_step_homing_orb(orb, delta, eye_pos)
	for mp: MiniPop in _mini_pops:
		if mp.active:
			any_busy = true
			_step_mini_pop(mp, delta)
	if not any_busy:
		_clear_scar_slow()
		set_physics_process(false)


func _step_slam(delta: float) -> void:
	_slam_age += delta
	var u := clampf(_slam_age / 0.34, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.2)
	var r := lerpf(1.1, 4.2, ease_u)
	_slam_low.scale = Vector3(r, 1.0 + 0.15 * ease_u, r)
	_slam_low.rotation.y += delta * 4.5
	_slam_high.global_position.y = _slam_origin.y + lerpf(0.24, 0.95, ease_u)
	_slam_high.scale = Vector3(r * 0.78, 1.0 + 0.25 * ease_u, r * 0.78)
	_slam_high.rotation.y += delta * 6.0
	_slam_mat.set_shader_parameter(&"alpha_mult", (1.0 - smoothstep(0.32, 1.0, u)) * 1.22)
	if u >= 1.0:
		_slam_age = -1.0
		_slam_low.hide()
		_slam_high.hide()


func _step_bite_cone(delta: float) -> void:
	var d := _field.data
	if _cone_active:
		_cone_radius += d.bite_cone_wave_speed * delta
		_cone_front.scale = Vector3(_cone_radius, 1.0, _cone_radius)
		var surge_r := maxf(1.2, _cone_radius * 0.78)
		_cone_surge.scale = Vector3(surge_r, 1.0, surge_r)
		_cone_rays_mat.set_shader_parameter(&"reveal_radius", _cone_radius)
		_cone_scar_mat.set_shader_parameter(&"reveal_radius", _cone_radius)
		_check_cone_hit()
		if _cone_radius >= _cone_max_dist:
			_cone_active = false
			if not _cone_dissipate_played and is_instance_valid(_field.boss):
				_cone_dissipate_played = true
				_field.boss.play_sfx_at(&"cone_dissipate", _cone_origin + _cone_dir * (_cone_max_dist * 0.5))
	else:
		_cone_fade = maxf(0.0, _cone_fade - delta * 3.6)

	var wave_alpha := _cone_fade
	_cone_front_mat.set_shader_parameter(&"alpha_mult", wave_alpha * 1.18)
	_cone_surge_mat.set_shader_parameter(&"alpha_mult", wave_alpha * 0.96)
	_cone_rays_mat.set_shader_parameter(&"alpha_mult", wave_alpha * 1.05)
	if not _cone_active and _cone_fade <= 0.01:
		_cone_front.hide()
		_cone_surge.hide()
		_cone_rays.hide()

	if _scar_age >= 0.0:
		_scar_age += delta
		var dur := maxf(d.bite_cone_scar_duration, 0.4)
		var u := clampf(_scar_age / dur, 0.0, 1.0)
		_scar_alpha = 1.0 - smoothstep(0.62, 1.0, u)
		_cone_scar_mat.set_shader_parameter(&"alpha_mult", _scar_alpha * 0.92)
		_update_scar_slow()
		if u >= 1.0:
			_scar_age = -1.0
			_scar_alpha = 0.0
			_cone_scar.hide()
			_clear_scar_slow()


func _check_cone_hit() -> void:
	if _cone_hit_done or not is_instance_valid(_field.boss.target):
		return
	var p := _field.boss.target as Node3D
	if p == null:
		return
	var hb := p.get_node_or_null("HurtboxComponent") as HurtboxComponent
	if hb == null or not hb.is_alive():
		return
	var d := _field.data
	var offset := (p.global_position - _cone_origin).slide(Vector3.UP)
	var dist := offset.length()
	var half_band := d.bite_cone_band_thickness * 0.55
	if dist < maxf(1.0, _cone_radius - half_band) or dist > _cone_radius + half_band * 0.5:
		return
	var cos_half := cos(deg_to_rad(d.bite_cone_angle_deg * 0.5))
	if dist > 0.2 and offset.normalized().dot(_cone_dir) < cos_half:
		return
	if _field.deal_wind_damage(hb, d.bite_cone_damage, _cone_origin, d.bite_cone_knockback, p.global_position):
		_cone_hit_done = true


func _update_scar_slow() -> void:
	if _scar_alpha <= 0.12 or not is_instance_valid(_field.boss):
		_clear_scar_slow()
		return
	var target_node: Node3D = _field.boss.target if is_instance_valid(_field.boss.target) else _scar_slow_target
	if not is_instance_valid(target_node):
		_clear_scar_slow()
		return
	var p := target_node as Player
	if p == null:
		_clear_scar_slow()
		return
	var d := _field.data
	if p.global_position.y > _field.arena_center.y + 0.78:
		_clear_scar_slow()
		return
	var arena_flat := (p.global_position - _field.arena_center).slide(Vector3.UP)
	if arena_flat.length() > _field.wall_radius + 0.15:
		_clear_scar_slow()
		return
	var offset := (p.global_position - _cone_origin).slide(Vector3.UP)
	var dist := offset.length()
	var cos_half := cos(deg_to_rad(d.bite_cone_angle_deg * 0.5))
	var in_scar := dist >= 1.2 and dist <= _cone_radius - 0.2 and offset.normalized().dot(_cone_dir) >= cos_half
	if in_scar:
		p.set_terrain_speed(self, d.bite_cone_scar_slow_factor)
		_slowed_player = p
	else:
		_clear_scar_slow()


func _clear_scar_slow() -> void:
	if is_instance_valid(_slowed_player):
		_slowed_player.set_terrain_speed(self, 1.0)
	_slowed_player = null


func _step_beam(delta: float) -> void:
	var d := _field.data
	if _beam_cur_len < _beam_target_len:
		_beam_cur_len = minf(_beam_target_len, _beam_cur_len + d.beam_speed * delta)
	else:
		_beam_hold_elapsed += delta
		var pulse := 1.0 + 0.16 * sin(_beam_hold_elapsed * 22.0)
		var wall_face_pos := Vector3(_beam_wall_pos.x, clampf(_beam_origin.y * 0.78, _field.arena_center.y + 1.0, _field.arena_center.y + 2.2), _beam_wall_pos.z) + _beam_inward_normal * 0.20
		var face_xf := _field.align_along_direction(_beam_inward_normal, wall_face_pos, Vector3(3.2 * pulse, 1.45 * pulse, 3.2 * pulse))
		face_xf.basis = face_xf.basis * Basis(Vector3.UP, _beam_hold_elapsed * 5.2)
		_beam_wall_face.global_transform = face_xf
		var wall_just_shown := not _beam_wall_face.visible
		_beam_wall_face.show()
		_beam_wall_floor.global_position = Vector3(_beam_wall_pos.x, _field.arena_center.y + 0.14, _beam_wall_pos.z)
		_beam_wall_floor.rotation.y = _beam_hold_elapsed * 4.8
		_beam_wall_floor.scale = Vector3(3.3 * pulse, 1.1, 3.3 * pulse)
		_beam_wall_floor.show()
		if wall_just_shown:
			_beam_wall_face.reset_physics_interpolation()
			_beam_wall_floor.reset_physics_interpolation()
		_beam_wall_mat.set_shader_parameter(&"alpha_mult", 1.22)

	_sync_beam_meshes()

	# Trúng Player chỉ gây 1 sát thương duy nhất rồi tiếp tục giữ tia beam tới lúc tách orb ở tường.
	var tip := _beam_origin + _beam_dir * _beam_cur_len
	if not _beam_hit_player_done and _check_beam_segment_hit(_beam_origin, tip, _cur_beam_radius + 0.22):
		var contact := _field.boss.target.global_position if is_instance_valid(_field.boss.target) else (tip + _beam_origin) * 0.5
		_beam_hit_player_done = true
		_trigger_burst(contact, 1.8)
		beam_hit_player.emit()

	# Hết thời gian giữ beam chạm tường -> nổ tường; chỉ tách orb ở đợt bắn yêu cầu.
	if _beam_hold_elapsed >= _cur_beam_hold_dur:
		_beam_active = false
		_hide_beam_meshes()
		if is_instance_valid(_field.boss):
			_field.boss.stop_sfx(&"beam_fire")
		_trigger_burst(_beam_wall_pos, 2.8)
		if _cur_spawn_split_orbs:
			var spawn_pt := _beam_wall_pos + _beam_inward_normal * 0.45
			var total := mini(_cur_split_count, MAX_SPLIT_ORBS)
			@warning_ignore("integer_division")
			var wave1 := total / 2 + (total % 2)
			var wave2 := total - wave1
			_spawn_orb_wave(spawn_pt, _beam_inward_normal, wave1, 0)
			if is_instance_valid(_field.boss):
				_field.boss.play_sfx_at(&"orb_split", spawn_pt)
			if wave2 > 0:
				if _cur_split_wave_delay <= 0.01:
					_spawn_orb_wave(spawn_pt, _beam_inward_normal, wave2, 1)
				else:
					_pending_wave_count = wave2
					_pending_wave_timer = _cur_split_wave_delay
					_pending_wave_origin = spawn_pt
					_pending_wave_dir = _beam_inward_normal


func _sync_beam_meshes() -> void:
	var rx := _cur_beam_radius
	var rz := _cur_beam_radius * _cur_beam_height_scale
	var mid := _beam_origin + _beam_dir * (_beam_cur_len * 0.5)
	var core_len := maxf(_beam_cur_len - 0.08, 0.5)
	_beam_outer.global_transform = _field.align_along_direction(_beam_dir, mid, Vector3(rx, _beam_cur_len, rz))
	_beam_core.global_transform = _field.align_along_direction(_beam_dir, mid, Vector3(rx * 0.54, core_len, rz * 0.54))
	var helix_xform := _field.align_along_direction(_beam_dir, mid, Vector3(rx * 0.96, _beam_cur_len, rz * 0.96))
	helix_xform.basis = helix_xform.basis * Basis(Vector3.UP, _spin * 11.0)
	_beam_helix.global_transform = helix_xform
	var muzzle_pulse := 1.0 + 0.14 * sin(_spin * 24.0)
	_beam_muzzle_a.global_transform = _field.align_along_direction(_beam_dir, _beam_origin + _beam_dir * 0.28, Vector3(rx * 1.38 * muzzle_pulse, 0.95, rz * 1.38 * muzzle_pulse))
	_beam_muzzle_b.global_transform = _field.align_along_direction(_beam_dir, _beam_origin + _beam_dir * 0.85, Vector3(rx * 1.12 * muzzle_pulse, rx * 1.12 * muzzle_pulse, rz * 1.12 * muzzle_pulse))
	_beam_muzzle_mat.set_shader_parameter(&"alpha_mult", 1.15)


func _hide_beam_meshes() -> void:
	_beam_outer.hide()
	_beam_core.hide()
	_beam_helix.hide()
	_beam_muzzle_a.hide()
	_beam_muzzle_b.hide()
	_beam_wall_face.hide()
	_beam_wall_floor.hide()


func _check_beam_segment_hit(seg_a: Vector3, seg_b: Vector3, hit_radius: float) -> bool:
	var p := _resolve_homing_target()
	if p == null:
		return false
	var hb := p.get_node_or_null("HurtboxComponent") as HurtboxComponent
	if hb == null or not hb.is_alive():
		return false
	var a2 := Vector2(seg_a.x, seg_a.z)
	var b2 := Vector2(seg_b.x, seg_b.z)
	var p2 := Vector2(p.global_position.x, p.global_position.z)
	var ab := b2 - a2
	var len_sq := ab.length_squared()
	var t := 0.0 if len_sq < 0.0001 else clampf((p2 - a2).dot(ab) / len_sq, 0.0, 1.0)
	var closest2 := a2 + ab * t
	if p2.distance_to(closest2) > hit_radius:
		return false
	var rz := _cur_beam_radius * _cur_beam_height_scale
	if p.global_position.y + 1.15 < _beam_origin.y - rz - 0.30 or p.global_position.y > _beam_origin.y + rz + 0.30:
		return false
	var contact := Vector3(closest2.x, clampf(p.global_position.y + 0.7, _field.arena_center.y + 0.5, _beam_origin.y), closest2.y)
	return _field.deal_wind_damage(hb, _cur_beam_damage, _beam_origin, 8.5, contact)


func _resolve_homing_target() -> Node3D:
	if is_instance_valid(_field) and is_instance_valid(_field.boss) and is_instance_valid(_field.boss.target):
		_homing_target = _field.boss.target as Node3D
		return _homing_target
	if is_instance_valid(_homing_target):
		return _homing_target
	return null


	# Lắp ráp helper sinh batch orb Phase 2 từ các điểm nguồn bất kỳ (dùng cho 8 khớp cánh P2-4).
func spawn_phase2_orbs_from_points(origins: Array[Vector3], dirs: Array[Vector3], p2: Resource) -> int:
	if origins.is_empty() or p2 == null or not is_instance_valid(_field):
		return 0
	_field.ensure_arena_bounds()
	if is_instance_valid(_field.boss) and is_instance_valid(_field.boss.target):
		_homing_target = _field.boss.target as Node3D
	var live_target := _resolve_homing_target()
	var orb_r := _field.data.split_orb_radius * 1.12
	var spd := float(p2.get(&"p2_split_orb_speed"))
	var dur := float(p2.get(&"p2_split_orb_duration"))
	var retarg := float(p2.get(&"p2_split_orb_retarget_interval"))
	var turn_deg := float(p2.get(&"p2_split_orb_turn_rate_deg"))
	var dmg := int(p2.get(&"p2_split_orb_damage"))
	var pop_r := float(p2.get(&"p2_split_orb_expire_blast_radius"))
	var pop_dmg := int(p2.get(&"p2_split_orb_expire_damage"))

	var count := mini(origins.size(), MAX_SPLIT_ORBS)
	var spawned := 0
	for i: int in count:
		var orb := _acquire_homing_orb()
		var base_dir := dirs[i].slide(Vector3.UP).normalized() if i < dirs.size() else _field.boss.get_facing_direction()
		if base_dir.is_zero_approx():
			base_dir = Vector3.FORWARD
		var safe_origin := _field.clamp_origin_inside_arena(origins[i], 0.65)
		var fallback_target := safe_origin + base_dir * 6.0
		orb.active = true
		orb.is_phase2 = true
		orb.age = 0.0
		orb.duration = dur
		orb.speed = spd
		orb.hit_damage = dmg
		orb.retarget_interval = retarg
		orb.turn_rate_deg = turn_deg
		orb.expire_blast_radius = pop_r
		orb.expire_damage = pop_dmg
		orb.retarget_timer = 0.02
		orb.sample_timer = 0.0
		orb.spiral_sign = 1.0 if (i % 2 == 0) else -1.0
		orb.phase = float(i) * 0.92
		orb.pos = Vector3(safe_origin.x, maxf(safe_origin.y, _field.arena_center.y + 0.95), safe_origin.z)
		orb.vel_dir = base_dir
		orb.locked_target = live_target.global_position if is_instance_valid(live_target) else fallback_target
		for k: int in ORB_TRAIL_SAMPLES:
			orb.trail_pts[k] = orb.pos
		orb.trail_mesh.clear_surfaces()
		orb.mesh.material_override = _p2_orb_mat
		orb.shell.material_override = _p2_trail_mat
		orb.trail.material_override = _p2_trail_mat
		orb.mesh.global_position = orb.pos
		orb.mesh.scale = Vector3.ONE * orb_r
		orb.mesh.show()
		orb.shell.global_position = orb.pos
		orb.shell.scale = Vector3.ONE * (orb_r * 1.42)
		orb.shell.show()
		orb.trail.show()
		spawned += 1
	if spawned > 0:
		set_physics_process(true)
	return spawned


func _acquire_homing_orb() -> HomingOrb:
	for orb: HomingOrb in _homing_orbs:
		if not orb.active:
			return orb
	var oldest: HomingOrb = _homing_orbs[0]
	for orb: HomingOrb in _homing_orbs:
		if orb.age > oldest.age:
			oldest = orb
	return oldest


func _spawn_orb_wave(origin: Vector3, base_inward_dir: Vector3, count: int, wave_idx: int) -> void:
	if count <= 0:
		return
	var d := _field.data
	var base_dir := base_inward_dir.slide(Vector3.UP).normalized()
	if base_dir.is_zero_approx():
		base_dir = (_field.arena_center - origin).slide(Vector3.UP).normalized()
	var live_target := _resolve_homing_target()
	var target_pos := live_target.global_position if is_instance_valid(live_target) else origin + base_dir * 6.0
	var max_deg := 58.0 if wave_idx == 0 else 76.0
	var orb_r := d.split_orb_radius * (1.12 if _cur_is_phase2 else 1.0)
	var o_mat := _p2_orb_mat if _cur_is_phase2 else _p1_orb_mat
	var t_mat := _p2_trail_mat if _cur_is_phase2 else _p1_trail_mat

	var idx := 0
	for orb: HomingOrb in _homing_orbs:
		if idx >= count:
			break
		if orb.active:
			continue
		var frac := 0.5 if count == 1 else float(idx) / float(count - 1)
		var angle := deg_to_rad(lerpf(-max_deg, max_deg, frac))
		orb.active = true
		orb.is_phase2 = _cur_is_phase2
		orb.age = 0.0
		orb.duration = _cur_split_duration
		orb.speed = _cur_split_speed
		orb.hit_damage = _cur_beam_damage if _cur_is_phase2 else DamageInfo.BASE_HIT
		orb.retarget_interval = _cur_split_retarget
		orb.turn_rate_deg = _cur_split_turn_deg
		orb.expire_blast_radius = _cur_split_expire_blast_radius if _cur_is_phase2 else 0.0
		orb.expire_damage = _cur_split_expire_damage if _cur_is_phase2 else 0
		orb.retarget_timer = orb.retarget_interval
		orb.sample_timer = 0.0
		orb.spiral_sign = 1.0 if ((idx + wave_idx) % 2 == 0) else -1.0
		orb.phase = float(idx) * 1.15 + float(wave_idx) * 1.57
		orb.pos = Vector3(origin.x, _field.arena_center.y + 0.95, origin.z)
		orb.vel_dir = base_dir.rotated(Vector3.UP, angle).normalized()
		orb.locked_target = target_pos
		for k: int in ORB_TRAIL_SAMPLES:
			orb.trail_pts[k] = orb.pos
		orb.trail_mesh.clear_surfaces()
		orb.mesh.material_override = o_mat
		orb.shell.material_override = t_mat
		orb.trail.material_override = t_mat
		orb.mesh.global_position = orb.pos
		orb.mesh.scale = Vector3.ONE * orb_r
		orb.mesh.show()
		orb.shell.global_position = orb.pos
		orb.shell.scale = Vector3.ONE * (orb_r * 1.42)
		orb.shell.show()
		orb.trail.show()
		idx += 1


func _step_homing_orb(orb: HomingOrb, delta: float, eye_pos: Vector3) -> void:
	var d := _field.data
	orb.age += delta
	if orb.age >= orb.duration:
		var end_pos := orb.pos
		var do_pop := orb.is_phase2
		var pop_r := orb.expire_blast_radius
		var pop_dmg := orb.expire_damage
		orb.active = false
		orb.mesh.hide()
		orb.shell.hide()
		orb.trail.hide()
		if do_pop:
			_trigger_mini_pop(end_pos, maxf(pop_r * 0.58, 0.75))
			if pop_r > 0.05 and pop_dmg > 0:
				_field.damage_sphere(end_pos, pop_r, pop_dmg, 6.5, end_pos)
		if is_instance_valid(_field.boss):
			if do_pop:
				_field.boss.play_sfx_at(&"p2_orb_miniblast", end_pos, 0.0, 0.0, 0.10)
			else:
				_field.boss.play_sfx_at(&"orb_vanish", end_pos, 0.0, 0.0, 0.14)
		return

	# Luôn giữ tham chiếu Player mới nhất dù boss đã kết thúc đòn, tránh orb bay mất dấu ở góc xa.
	orb.retarget_timer -= delta
	if orb.retarget_timer <= 0.0:
		orb.retarget_timer += maxf(orb.retarget_interval, 0.04)
		var tgt := _resolve_homing_target()
		if is_instance_valid(tgt):
			orb.locked_target = tgt.global_position

	var desired := (orb.locked_target - orb.pos).slide(Vector3.UP)
	var dist := desired.length()
	var align_factor := 1.0
	if dist > 0.05:
		var cur_ang := atan2(orb.vel_dir.x, orb.vel_dir.z)
		var tgt_ang := atan2(desired.x, desired.z)
		var diff := wrapf(tgt_ang - cur_ang, -PI, PI)
		# Tăng tốc độ bẻ lái khi orb ở xa hoặc quay đầu ngược hướng để luôn tìm tới chỗ Player.
		var turn_boost := 1.0 + clampf(dist / 10.0, 0.0, 1.35) + clampf(absf(diff) / PI, 0.0, 1.0) * 1.15
		var max_turn := deg_to_rad(orb.turn_rate_deg * turn_boost) * delta
		var step_ang := clampf(diff, -max_turn, max_turn)
		orb.vel_dir = Vector3(sin(cur_ang + step_ang), 0.0, cos(cur_ang + step_ang))
		align_factor = clampf(cos(diff), 0.15, 1.0)

	var side := Vector3(-orb.vel_dir.z, 0.0, orb.vel_dir.x)
	var spiral_fade := smoothstep(0.0, 0.25, orb.age) * (1.0 - smoothstep(orb.duration - 0.5, orb.duration, orb.age))
	var close_damp := clampf(dist / 2.2, 0.20, 1.0)
	var weave := cos(orb.age * d.split_orb_spiral_freq + orb.phase) * d.split_orb_spiral_amp * orb.spiral_sign * spiral_fade * align_factor * close_damp
	var move_vec := (orb.vel_dir * orb.speed + side * weave) * delta
	orb.pos += move_vec
	orb.pos.y = move_toward(orb.pos.y, _field.arena_center.y + 0.95, 5.5 * delta)

	# Lấy mẫu lịch sử vị trí để dựng vệt lụa cong dài bám theo quỹ đạo spiral thật.
	orb.sample_timer += delta
	if orb.sample_timer >= 0.022:
		orb.sample_timer -= 0.022
		for k: int in ORB_TRAIL_SAMPLES - 1:
			orb.trail_pts[k] = orb.trail_pts[k + 1]
	orb.trail_pts[ORB_TRAIL_SAMPLES - 1] = orb.pos
	var orb_r := d.split_orb_radius * (1.12 if orb.is_phase2 else 1.0)
	_rebuild_curved_trail(orb.trail_mesh, orb.trail_pts, eye_pos, orb_r * 0.96)

	orb.mesh.global_position = orb.pos
	orb.shell.global_position = orb.pos
	orb.shell.rotation = Vector3(_spin * 7.5, _spin * 11.0 * orb.spiral_sign, 0.0)

	var hit_dmg := orb.hit_damage
	if _field.damage_sphere(orb.pos, orb_r + 0.25, hit_dmg, 6.0, orb.pos - move_vec.normalized()) > 0:
		var hit_pos := orb.pos
		var was_p2 := orb.is_phase2
		orb.active = false
		orb.mesh.hide()
		orb.shell.hide()
		orb.trail.hide()
		if was_p2:
			_trigger_mini_pop(hit_pos, 1.15)
		else:
			_trigger_burst(hit_pos, 1.35)
		if is_instance_valid(_field.boss):
			_field.boss.play_sfx_at(&"orb_vanish", hit_pos, 0.5, 0.06, 0.12)


func _rebuild_curved_trail(mesh: ImmediateMesh, pts: PackedVector3Array, eye_pos: Vector3, head_width: float) -> void:
	mesh.clear_surfaces()
	var n := pts.size()
	if n < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in n:
		var frac := float(i) / float(n - 1)
		var p := pts[i]
		var tang := pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		if tang.length_squared() < 0.00001:
			tang = Vector3.FORWARD
		var view := (eye_pos - p).normalized()
		var side := tang.normalized().cross(view)
		if side.length_squared() < 0.001:
			side = Vector3.RIGHT
		else:
			side = side.normalized()
		var half_w := lerpf(0.015, head_width, pow(frac, 1.25))
		var uv_u := lerpf(0.96, 0.22, frac)
		mesh.surface_set_uv(Vector2(uv_u, 0.0))
		mesh.surface_add_vertex(p - side * half_w)
		mesh.surface_set_uv(Vector2(uv_u, 1.0))
		mesh.surface_add_vertex(p + side * half_w)
	mesh.surface_end()


func _trigger_burst(pos: Vector3, scale_val: float) -> void:
	_burst_pos = Vector3(pos.x, _field.arena_center.y + 0.14, pos.z)
	_burst_scale = maxf(scale_val, 0.5)
	_burst_age = 0.0
	_burst_ring.global_position = _burst_pos
	_burst_ring.scale = Vector3(_burst_scale * 0.45, _burst_scale * 0.45, 1.0)
	_burst_ring.show()
	_burst_low.global_position = _burst_pos
	_burst_low.rotation.y = _spin * 2.0
	_burst_low.scale = Vector3(_burst_scale * 0.45, 1.0, _burst_scale * 0.45)
	_burst_low.show()
	_burst_high.global_position = _burst_pos + Vector3.UP * 0.35
	_burst_high.rotation.y = _spin * 2.0 + 1.15
	_burst_high.scale = Vector3(_burst_scale * 0.36, 1.0, _burst_scale * 0.36)
	_burst_high.show()
	_burst_mat.set_shader_parameter(&"alpha_mult", 1.05)
	_burst_ribbon_mat.set_shader_parameter(&"alpha_mult", 1.22)


func _step_burst(delta: float) -> void:
	_burst_age += delta
	var u := clampf(_burst_age / 0.38, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.1)
	var r := lerpf(_burst_scale * 0.45, _burst_scale * 1.55, ease_u)
	_burst_ring.scale = Vector3(r, r, 1.0)
	_burst_low.scale = Vector3(r * 0.92, 1.0 + 0.2 * ease_u, r * 0.92)
	_burst_low.rotation.y += delta * 4.8
	_burst_high.global_position.y = _burst_pos.y + lerpf(0.35, 1.15, ease_u)
	_burst_high.scale = Vector3(r * 0.72, 1.0 + 0.3 * ease_u, r * 0.72)
	_burst_high.rotation.y += delta * 6.4
	var fade := 1.0 - smoothstep(0.35, 1.0, u)
	_burst_mat.set_shader_parameter(&"alpha_mult", fade * 1.05)
	_burst_ribbon_mat.set_shader_parameter(&"alpha_mult", fade * 1.22)
	if u >= 1.0:
		_burst_age = -1.0
		_burst_ring.hide()
		_burst_low.hide()
		_burst_high.hide()


func _build_bite_fx() -> void:
	_bite_orb_root = Node3D.new()
	_bite_orb_root.name = &"BiteSpiralOrb"
	_bite_orb_root.hide()
	add_child(_bite_orb_root)

	var orb_mat := ShaderMaterial.new()
	orb_mat.shader = PROJECTILE_SHADER
	orb_mat.set_shader_parameter(&"mode", 0.0)
	orb_mat.set_shader_parameter(&"spin_speed", 12.0)

	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 10
	sphere.rings = 5
	_bite_orb_mesh = MeshInstance3D.new()
	_bite_orb_mesh.mesh = sphere
	_bite_orb_mesh.material_override = orb_mat
	_bite_orb_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bite_orb_root.add_child(_bite_orb_mesh)

	var spiral_mat := ShaderMaterial.new()
	spiral_mat.shader = PROJECTILE_SHADER
	spiral_mat.set_shader_parameter(&"mode", 3.0)
	spiral_mat.set_shader_parameter(&"spin_speed", -11.0)
	var strip := QuadMesh.new()
	strip.size = Vector2(2.8, 0.36)
	for i: int in 4:
		var mi := MeshInstance3D.new()
		mi.mesh = strip
		mi.material_override = spiral_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.rotation.z = float(i) * 0.45 - 0.65
		_bite_orb_root.add_child(mi)
		_bite_spirals.append(mi)

	var crescent_blades := AshwingWindMeshes.build_bite_crescent_blades_mesh(62.0)
	var wedge_rays := AshwingWindMeshes.build_cone_wedge_mesh(60.0, 1.0, CONE_MESH_SPAN, 0.06, 0.24, 28, 14)
	var wedge_scar := AshwingWindMeshes.build_cone_wedge_mesh(58.0, 1.0, CONE_MESH_SPAN, 0.04, 0.04, 24, 14)

	_cone_front_mat = _make_cone_mat(0.0, Color(0.32, 0.94, 1.0), Color(1.0, 1.0, 1.0))
	_cone_surge_mat = _make_cone_mat(0.0, Color(0.24, 0.88, 1.0), Color(0.96, 1.0, 1.0))
	_cone_rays_mat = _make_cone_mat(1.0, Color(0.38, 0.95, 1.0), Color(1.0, 1.0, 1.0))
	_cone_scar_mat = _make_cone_mat(2.0, Color(0.26, 0.88, 0.98), Color(0.88, 0.99, 1.0))

	_cone_front = _make_mi("WindConeFront", crescent_blades, _cone_front_mat)
	_cone_surge = _make_mi("WindConeSurge", crescent_blades, _cone_surge_mat)
	_cone_rays = _make_mi("WindConeRays", wedge_rays, _cone_rays_mat)
	_cone_scar = _make_mi("WindConeScar", wedge_scar, _cone_scar_mat)

	var slam_ribbon := AshwingWindMeshes.build_wind_ribbon_ring_mesh(3, 2.65, 0.55, 1.15, 0.16)
	_slam_mat = ShaderMaterial.new()
	_slam_mat.shader = PROJECTILE_SHADER
	_slam_mat.set_shader_parameter(&"mode", 2.0)
	_slam_mat.set_shader_parameter(&"color_edge", Color(0.36, 0.94, 1.0))
	_slam_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
	_slam_mat.set_shader_parameter(&"spin_speed", 11.0)
	_slam_low = _make_mi("BiteSlamLow", slam_ribbon, _slam_mat)
	_slam_high = _make_mi("BiteSlamHigh", slam_ribbon, _slam_mat)


func _build_beam_fx() -> void:
	_core_root = Node3D.new()
	_core_root.name = &"BeamRingedCore"
	_core_root.hide()
	add_child(_core_root)

	var crystal := SphereMesh.new()
	crystal.radius = 0.48
	crystal.height = 0.96
	crystal.radial_segments = 6
	crystal.rings = 3
	var crystal_mat := ShaderMaterial.new()
	crystal_mat.shader = PROJECTILE_SHADER
	crystal_mat.set_shader_parameter(&"mode", 0.0)
	_core_crystal = MeshInstance3D.new()
	_core_crystal.mesh = crystal
	_core_crystal.material_override = crystal_mat
	_core_crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core_root.add_child(_core_crystal)

	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 1.0
	ring_mesh.bottom_radius = 1.0
	ring_mesh.height = 0.24
	ring_mesh.radial_segments = 16
	ring_mesh.cap_top = false
	ring_mesh.cap_bottom = false
	var ring_mat := ShaderMaterial.new()
	ring_mat.shader = PROJECTILE_SHADER
	ring_mat.set_shader_parameter(&"mode", 2.0)
	_core_ring_a = MeshInstance3D.new()
	_core_ring_a.mesh = ring_mesh
	_core_ring_a.material_override = ring_mat
	_core_ring_a.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core_root.add_child(_core_ring_a)

	_core_ring_b = MeshInstance3D.new()
	_core_ring_b.mesh = ring_mesh
	_core_ring_b.scale = Vector3(1.22, 1.0, 1.22)
	_core_ring_b.rotation_degrees = Vector3(68.0, 0.0, 32.0)
	_core_ring_b.material_override = ring_mat
	_core_ring_b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core_root.add_child(_core_ring_b)

	var beam_cyl := CylinderMesh.new()
	beam_cyl.top_radius = 0.92
	beam_cyl.bottom_radius = 1.04
	beam_cyl.height = 1.0
	beam_cyl.radial_segments = 18
	beam_cyl.cap_top = false
	beam_cyl.cap_bottom = false

	var outer_mat := ShaderMaterial.new()
	outer_mat.shader = BEAM_SHADER
	outer_mat.set_shader_parameter(&"mode", 0.0)
	_beam_outer = _make_mi("WindBeamOuter", beam_cyl, outer_mat)
	_beam_outer.sorting_offset = 0.20
	_beam_outer.extra_cull_margin = 8.0

	var core_mat := ShaderMaterial.new()
	core_mat.shader = BEAM_SHADER
	core_mat.set_shader_parameter(&"mode", 1.0)
	_beam_core = _make_mi("WindBeamCore", beam_cyl, core_mat)
	_beam_core.sorting_offset = 0.0
	_beam_core.extra_cull_margin = 8.0

	var helix_mat := ShaderMaterial.new()
	helix_mat.shader = BEAM_SHADER
	helix_mat.set_shader_parameter(&"mode", 2.0)
	_beam_helix = _make_mi("WindBeamHelix", AshwingWindMeshes.build_beam_helix_mesh(), helix_mat)
	_beam_helix.sorting_offset = 0.40
	_beam_helix.extra_cull_margin = 8.0

	var muzzle_mesh := AshwingWindMeshes.build_orb_shell_mesh()
	var muzzle_cyl := CylinderMesh.new()
	muzzle_cyl.top_radius = 1.25
	muzzle_cyl.bottom_radius = 0.72
	muzzle_cyl.height = 0.75
	muzzle_cyl.radial_segments = 18
	muzzle_cyl.cap_top = false
	muzzle_cyl.cap_bottom = false
	_beam_muzzle_mat = ShaderMaterial.new()
	_beam_muzzle_mat.shader = RING_SHADER
	_beam_muzzle_mat.set_shader_parameter(&"mode", 1.0)
	_beam_muzzle_mat.set_shader_parameter(&"progress", 1.0)
	_beam_muzzle_a = _make_mi("BeamMuzzleA", muzzle_cyl, _beam_muzzle_mat)
	_beam_muzzle_a.sorting_offset = 0.55
	_beam_muzzle_a.extra_cull_margin = 8.0
	_beam_muzzle_b = _make_mi("BeamMuzzleB", muzzle_mesh, _beam_muzzle_mat)
	_beam_muzzle_b.sorting_offset = 0.65
	_beam_muzzle_b.extra_cull_margin = 8.0

	_beam_wall_mat = ShaderMaterial.new()
	_beam_wall_mat.shader = PROJECTILE_SHADER
	_beam_wall_mat.set_shader_parameter(&"mode", 2.0)
	_beam_wall_mat.set_shader_parameter(&"color_edge", Color(0.40, 0.95, 1.0))
	_beam_wall_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
	_beam_wall_mat.set_shader_parameter(&"spin_speed", 12.0)
	var wall_face_mesh := AshwingWindMeshes.build_wind_ribbon_ring_mesh(4, 2.6, 0.48, 1.18, 0.22)
	var wall_floor_mesh := AshwingWindMeshes.build_wind_ribbon_ring_mesh(3, 2.7, 0.52, 1.15, 0.16)
	_beam_wall_face = _make_mi("BeamWallFace", wall_face_mesh, _beam_wall_mat)
	_beam_wall_face.sorting_offset = 0.75
	_beam_wall_face.extra_cull_margin = 8.0
	_beam_wall_floor = _make_mi("BeamWallFloor", wall_floor_mesh, _beam_wall_mat)
	_beam_wall_floor.sorting_offset = 0.85
	_beam_wall_floor.extra_cull_margin = 8.0

	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var burst_ribbon := AshwingWindMeshes.build_wind_ribbon_ring_mesh(3, 2.65, 0.52, 1.16, 0.18)
	_burst_mat = ShaderMaterial.new()
	_burst_mat.shader = RING_SHADER
	_burst_mat.set_shader_parameter(&"mode", 0.0)
	_burst_ribbon_mat = ShaderMaterial.new()
	_burst_ribbon_mat.shader = PROJECTILE_SHADER
	_burst_ribbon_mat.set_shader_parameter(&"mode", 2.0)
	_burst_ribbon_mat.set_shader_parameter(&"color_edge", Color(0.45, 0.95, 1.0))
	_burst_ribbon_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
	_burst_ribbon_mat.set_shader_parameter(&"spin_speed", 11.0)
	_burst_ring = _make_mi("BeamWindBurstRing", quad, _burst_mat)
	_burst_ring.rotation.x = -PI * 0.5
	_burst_low = _make_mi("BeamWindBurstLow", burst_ribbon, _burst_ribbon_mat)
	_burst_high = _make_mi("BeamWindBurstHigh", burst_ribbon, _burst_ribbon_mat)


func _build_homing_pool() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 10
	sphere.rings = 5
	var shell_mesh := AshwingWindMeshes.build_orb_shell_mesh()

	# Tông trắng tinh cho Phase 1; tông cyan-mint dải ribbon cơ thể rồng cho Phase 2.
	_p1_orb_mat = ShaderMaterial.new()
	_p1_orb_mat.shader = PROJECTILE_SHADER
	_p1_orb_mat.set_shader_parameter(&"mode", 0.0)
	_p1_orb_mat.set_shader_parameter(&"color_edge", Color(0.95, 0.99, 1.0))
	_p1_orb_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
	_p1_orb_mat.set_shader_parameter(&"alpha_mult", 1.25)
	_p1_orb_mat.set_shader_parameter(&"spin_speed", 12.0)

	_p1_trail_mat = ShaderMaterial.new()
	_p1_trail_mat.shader = PROJECTILE_SHADER
	_p1_trail_mat.set_shader_parameter(&"mode", 3.0)
	_p1_trail_mat.set_shader_parameter(&"color_edge", Color(0.94, 0.98, 1.0))
	_p1_trail_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
	_p1_trail_mat.set_shader_parameter(&"alpha_mult", 1.22)
	_p1_trail_mat.set_shader_parameter(&"spin_speed", 14.0)

	_p2_orb_mat = ShaderMaterial.new()
	_p2_orb_mat.shader = PROJECTILE_SHADER
	_p2_orb_mat.set_shader_parameter(&"mode", 0.0)
	_p2_orb_mat.set_shader_parameter(&"color_edge", P2_OUTER_COL)
	_p2_orb_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
	_p2_orb_mat.set_shader_parameter(&"alpha_mult", 1.28)
	_p2_orb_mat.set_shader_parameter(&"spin_speed", 14.0)

	_p2_trail_mat = ShaderMaterial.new()
	_p2_trail_mat.shader = PROJECTILE_SHADER
	_p2_trail_mat.set_shader_parameter(&"mode", 3.0)
	_p2_trail_mat.set_shader_parameter(&"color_edge", P2_BODY_COL)
	_p2_trail_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
	_p2_trail_mat.set_shader_parameter(&"alpha_mult", 1.28)
	_p2_trail_mat.set_shader_parameter(&"spin_speed", 16.0)

	for i: int in MAX_SPLIT_ORBS:
		var orb := HomingOrb.new()
		orb.trail_pts.resize(ORB_TRAIL_SAMPLES)
		orb.mesh = _make_mi("HomingOrb_%d" % i, sphere, _p1_orb_mat)
		orb.shell = _make_mi("HomingShell_%d" % i, shell_mesh, _p1_trail_mat)
		orb.trail_mesh = ImmediateMesh.new()
		orb.trail = _make_mi("HomingTrail_%d" % i, orb.trail_mesh, _p1_trail_mat)
		orb.trail.top_level = true
		orb.trail.global_transform = Transform3D.IDENTITY
		orb.trail.extra_cull_margin = 16.0
		_homing_orbs.append(orb)


func _build_mini_pop_pool() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var ribbon := AshwingWindMeshes.build_wind_ribbon_ring_mesh(3, 2.55, 0.42, 1.12, 0.22)
	for i: int in MINI_POP_POOL:
		var mp := MiniPop.new()
		mp.ring_mat = ShaderMaterial.new()
		mp.ring_mat.shader = RING_SHADER
		mp.ring_mat.set_shader_parameter(&"mode", 0.0)
		mp.ring_mat.set_shader_parameter(&"color_main", P2_BODY_COL)
		mp.ring_mat.set_shader_parameter(&"color_bright", P2_CORE_COL)
		mp.ribbon_mat = ShaderMaterial.new()
		mp.ribbon_mat.shader = PROJECTILE_SHADER
		mp.ribbon_mat.set_shader_parameter(&"mode", 2.0)
		mp.ribbon_mat.set_shader_parameter(&"color_edge", P2_OUTER_COL)
		mp.ribbon_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
		mp.ribbon_mat.set_shader_parameter(&"spin_speed", 12.0)
		mp.ring = _make_mi("P2OrbMiniRing_%d" % i, quad, mp.ring_mat)
		mp.ring.rotation.x = -PI * 0.5
		mp.ribbon = _make_mi("P2OrbMiniRibbon_%d" % i, ribbon, mp.ribbon_mat)
		_mini_pops.append(mp)


func _trigger_mini_pop(pos: Vector3, scale_val: float) -> void:
	for mp: MiniPop in _mini_pops:
		if not mp.active:
			mp.active = true
			mp.age = 0.0
			mp.scale_val = maxf(scale_val, 0.6)
			mp.pos = Vector3(pos.x, _field.arena_center.y + 0.16, pos.z)
			mp.ring.global_position = mp.pos
			mp.ring.scale = Vector3(mp.scale_val * 0.55, mp.scale_val * 0.55, 1.0)
			mp.ring.show()
			mp.ribbon.global_position = mp.pos + Vector3.UP * 0.24
			mp.ribbon.rotation.y = _spin * 2.5
			mp.ribbon.scale = Vector3(mp.scale_val * 0.55, 1.0, mp.scale_val * 0.55)
			mp.ribbon.show()
			mp.ring_mat.set_shader_parameter(&"alpha_mult", 1.15)
			mp.ribbon_mat.set_shader_parameter(&"alpha_mult", 1.25)
			return


func _step_mini_pop(mp: MiniPop, delta: float) -> void:
	mp.age += delta
	var u := clampf(mp.age / 0.34, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.2)
	var r := lerpf(mp.scale_val * 0.55, mp.scale_val * 1.85, ease_u)
	mp.ring.scale = Vector3(r, r, 1.0)
	mp.ribbon.scale = Vector3(r * 0.92, 1.0 + 0.25 * ease_u, r * 0.92)
	mp.ribbon.rotation.y += delta * 6.0
	var fade := 1.0 - smoothstep(0.32, 1.0, u)
	mp.ring_mat.set_shader_parameter(&"alpha_mult", fade * 1.15)
	mp.ribbon_mat.set_shader_parameter(&"alpha_mult", fade * 1.25)
	if u >= 1.0:
		mp.active = false
		mp.ring.hide()
		mp.ribbon.hide()


func _make_cone_mat(mode_val: float, edge_col: Color, core_col: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CONE_SHADER
	mat.set_shader_parameter(&"mode", mode_val)
	mat.set_shader_parameter(&"color_edge", edge_col)
	mat.set_shader_parameter(&"color_core", core_col)
	return mat


func _make_mi(mi_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mi_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.hide()
	add_child(mi)
	return mi
