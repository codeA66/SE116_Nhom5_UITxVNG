class_name AshwingP2TriLaserFx
extends Node3D
## Đòn Phase 2 P2-4:
## - Tụ gió năng lượng cyan-mint dọc cả 2 cánh -> phóng 1 tia laser gió nảy tường 3 lần quanh arena.
## - Cả 3 lần chạm tường đều gây vụ nổ gió, sau lần 1 & 2 tia chớp nhẹ rồi bật thẳng về vị trí hiện tại của Player; lần chạm tường thứ 3 tách ra 3 vệt gió.

const PROJECTILE_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_projectile.gdshader")
const BEAM_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_beam.gdshader")
const RING_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_ring.gdshader")
const CONE_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_cone.gdshader")
const TORNADO_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_tornado.gdshader")
const CIRCLE_SHADER := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/shaders/ashwing_p2_magic_circle.gdshader")
const P2_DATA := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")

const P2_OUTER_COL := Color(0.08, 0.84, 0.92)
const P2_BODY_COL := Color(0.282, 0.949, 0.902)
const P2_CORE_COL := Color(0.92, 1.0, 0.99)

const MAX_LASERS: int = 5
const MAX_REBOUND_BLADES: int = 12


class LaserSlot:
	var active: bool = false
	var origin: Vector3 = Vector3.ZERO
	var pos: Vector3 = Vector3.ZERO
	var dir: Vector3 = Vector3.FORWARD
	var traveled: float = 0.0
	var speed: float = 34.0
	var radius: float = 0.34
	var length: float = 11.2
	var damage: int = DamageInfo.BASE_HIT
	var wall_dist: float = 16.0
	var wall_pos: Vector3 = Vector3.ZERO
	var wall_normal: Vector3 = Vector3.FORWARD
	var hit_done: bool = false
	var launch_age: float = -1.0
	var bounces_left: int = 0
	var pause_left: float = -1.0
	var bounce_origin: Vector3 = Vector3.ZERO
	var bounce_normal: Vector3 = Vector3.FORWARD
	var core: MeshInstance3D
	var fins: MeshInstance3D
	var rings: Array[MeshInstance3D] = []
	var launch_ring: MeshInstance3D
	var launch_flash: MeshInstance3D
	var launch_mat: ShaderMaterial
	var launch_flash_mat: ShaderMaterial


class WallBlastSlot:
	var age: float = -1.0
	var center: Vector3 = Vector3.ZERO
	var radius: float = 4.6
	var ring_low: MeshInstance3D
	var ring_mid: MeshInstance3D
	var ring_high: MeshInstance3D
	var ring_crown: MeshInstance3D
	var vortex: MeshInstance3D
	var coils: MeshInstance3D
	var ring_ground: MeshInstance3D
	var ribbon_mat: ShaderMaterial
	var ring_mat: ShaderMaterial
	var vortex_mat: ShaderMaterial
	var coils_mat: ShaderMaterial


class ReboundSlot:
	var active: bool = false
	var shattering: bool = false
	var shatter_age: float = 0.0
	var traveled: float = 0.0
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
	var shatter_mat: ShaderMaterial


var _field: AshwingWindField
var _p2: P2_DATA
var _spin: float = 0.0
var _rng := RandomNumberGenerator.new()

var _shroud_meshes: Array[MeshInstance3D] = []
var _shroud_mat: ShaderMaterial
var _lasers: Array[LaserSlot] = []
var _blasts: Array[WallBlastSlot] = []
var _rebounds: Array[ReboundSlot] = []
var _wall_blast_positions: Array[Vector3] = []
var _bounce_dirs: Array[Vector3] = []
var _spawned_rebound_total: int = 0


func setup(wind_field: AshwingWindField, phase2_data: P2_DATA) -> void:
	_field = wind_field
	_p2 = phase2_data
	_rng.randomize()
	_build_shrouds()
	_build_lasers()
	_build_wall_blasts()
	_build_rebounds()
	set_physics_process(false)


func update_dual_wing_shroud(sh_l: Vector3, hand_l: Vector3, tip_l: Vector3, sh_r: Vector3, hand_r: Vector3, tip_r: Vector3, peel_progress: float, alpha: float) -> void:
	if alpha <= 0.01:
		hide_wing_shroud()
		return
	var peel := clampf(peel_progress, 0.0, 1.0)
	_shroud_mat.set_shader_parameter(&"alpha_mult", alpha * (1.12 - peel * 0.65))
	var pairs := [[sh_l, hand_l, tip_l], [sh_r, hand_r, tip_r]]
	var idx := 0
	for wing: Array in pairs:
		var s: Vector3 = wing[0]
		var w: Vector3 = wing[1]
		var t: Vector3 = wing[2]
		var fwd := (t - w).normalized()
		if fwd.is_zero_approx():
			fwd = Vector3.FORWARD
		var pts := [
			s.lerp(w, 0.55 + peel * 0.35),
			w.lerp(t, 0.45 + peel * 0.45),
			t + fwd * (0.35 + peel * 1.4),
			s.lerp(t, 0.48 + peel * 0.45),
		]
		var dirs := [(w - s).normalized(), fwd, fwd, (t - s).normalized()]
		for k: int in 4:
			var mi := _shroud_meshes[idx]
			var width_val := 1.24 - peel * 0.32 if k < 3 else 0.90
			var len_val := 1.62 if k < 3 else 2.15
			var d_vec: Vector3 = dirs[k] if not dirs[k].is_zero_approx() else Vector3.FORWARD
			mi.global_transform = _field.align_along_direction(d_vec, pts[k], Vector3(width_val, len_val, width_val))
			mi.show()
			idx += 1


func hide_wing_shroud() -> void:
	for mi: MeshInstance3D in _shroud_meshes:
		mi.hide()


func fire_tri_lasers(origin: Vector3, center_dir: Vector3, phase2_data: P2_DATA = null) -> void:
	fire_bouncing_laser(origin, center_dir, phase2_data)


func fire_bouncing_laser(origin: Vector3, center_dir: Vector3, phase2_data: P2_DATA = null) -> void:
	if phase2_data != null:
		_p2 = phase2_data
	hide_wing_shroud()
	_field.ensure_arena_bounds()
	_wall_blast_positions.clear()
	_bounce_dirs.clear()
	_spawned_rebound_total = 0

	var dir := center_dir.slide(Vector3.UP).normalized()
	if dir.is_zero_approx():
		dir = _field.boss.get_facing_direction()
	var safe_origin := _field.clamp_origin_inside_arena(Vector3(origin.x, _field.arena_center.y + 0.85, origin.z), 0.85)
	var wall_hits := maxi(_p2.p2_tri_laser_wall_hits, 1)
	var slot := _lasers[0]
	slot.bounces_left = wall_hits - 1
	slot.pause_left = -1.0
	_start_laser_segment(slot, safe_origin, dir)
	_bounce_dirs.append(dir)
	ScreenShake.add_trauma_at(0.32, safe_origin, 9.0, 26.0)
	if is_instance_valid(_field.boss):
		_field.boss.stop_sfx(&"wing_charge")
		_field.boss.play_sfx_at(&"wing_bolt_fire_v2", safe_origin)
	set_physics_process(true)


func clear() -> void:
	hide_wing_shroud()
	_wall_blast_positions.clear()
	_bounce_dirs.clear()
	_spawned_rebound_total = 0
	for slot: LaserSlot in _lasers:
		slot.active = false
		slot.bounces_left = 0
		slot.pause_left = -1.0
		slot.launch_age = -1.0
		slot.core.hide()
		slot.fins.hide()
		slot.launch_ring.hide()
		slot.launch_flash.hide()
		for r_mi: MeshInstance3D in slot.rings:
			r_mi.hide()
	for bl: WallBlastSlot in _blasts:
		bl.age = -1.0
		bl.ring_low.hide()
		bl.ring_mid.hide()
		bl.ring_high.hide()
		bl.ring_crown.hide()
		bl.vortex.hide()
		bl.coils.hide()
		bl.ring_ground.hide()
	for rb: ReboundSlot in _rebounds:
		rb.active = false
		rb.shattering = false
		rb.mesh_outer.hide()
		rb.mesh_core.hide()
		rb.mesh_wake.hide()
		rb.shatter_low.hide()
		rb.shatter_mid.hide()
		rb.shatter_high.hide()
	set_physics_process(false)


func active_laser_count() -> int:
	var n := 0
	for s: LaserSlot in _lasers:
		if s.active:
			n += 1
	return n


func active_wall_blast_count() -> int:
	var n := 0
	for bl: WallBlastSlot in _blasts:
		if bl.age >= 0.0:
			n += 1
	return n


func get_wall_blast_positions() -> Array[Vector3]:
	return _wall_blast_positions.duplicate()


func get_bounce_directions() -> Array[Vector3]:
	return _bounce_dirs.duplicate()


func spawned_rebound_count() -> int:
	return _spawned_rebound_total


func active_rebound_count() -> int:
	var n := 0
	for rb: ReboundSlot in _rebounds:
		if rb.active or rb.shattering:
			n += 1
	return n


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_field) or not is_instance_valid(_field.boss) or _p2 == null:
		clear()
		return
	_spin += delta
	var any_busy := false

	for slot: LaserSlot in _lasers:
		if slot.launch_age >= 0.0:
			any_busy = true
			_step_laser_launch(slot, delta)
		if slot.active:
			any_busy = true
			_step_laser(slot, delta)

	for bl: WallBlastSlot in _blasts:
		if bl.age >= 0.0:
			any_busy = true
			_step_wall_blast(bl, delta)

	for rb: ReboundSlot in _rebounds:
		if rb.active or rb.shattering:
			any_busy = true
			_step_rebound(rb, delta)

	if not any_busy:
		set_physics_process(false)


func _step_laser_launch(slot: LaserSlot, delta: float) -> void:
	slot.launch_age += delta
	var u := clampf(slot.launch_age / 0.26, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.0)
	slot.launch_ring.scale = Vector3(1.4 + ease_u * 1.6, 1.1 + ease_u * 0.8, 1.4 + ease_u * 1.6)
	var flash_xf := _field.align_along_direction(slot.dir, slot.origin, Vector3(1.3 + ease_u * 1.7, 1.1 + ease_u * 0.4, 1.3 + ease_u * 1.7))
	flash_xf.basis = flash_xf.basis * Basis(Vector3.UP, slot.launch_age * 7.2)
	slot.launch_flash.global_transform = flash_xf
	var fade := 1.0 - smoothstep(0.25, 1.0, u)
	slot.launch_mat.set_shader_parameter(&"alpha_mult", fade * 1.22)
	slot.launch_flash_mat.set_shader_parameter(&"alpha_mult", fade * 1.28)
	if u >= 1.0:
		slot.launch_age = -1.0
		slot.launch_ring.hide()
		slot.launch_flash.hide()


func _sync_laser_meshes(slot: LaserSlot) -> void:
	var vis_len := clampf(slot.traveled + 1.4, 1.5, slot.length)
	var r := slot.radius
	slot.core.global_transform = _field.align_along_direction(slot.dir, slot.pos, Vector3(r, vis_len, r))
	var fin_xf := _field.align_along_direction(slot.dir, slot.pos, Vector3(r * 1.18, vis_len, r * 1.18))
	fin_xf.basis = fin_xf.basis * Basis(Vector3.UP, _spin * 16.0)
	slot.fins.global_transform = fin_xf
	var ring_offsets := [-0.18, -0.46, -0.74]
	var ring_scales := [1.55, 1.85, 1.35]
	for i: int in slot.rings.size():
		var c := slot.pos + slot.dir * (vis_len * float(ring_offsets[i]))
		var rs := r * float(ring_scales[i])
		slot.rings[i].global_transform = _field.align_along_direction(slot.dir, c, Vector3(rs, 0.72, rs))


func _start_laser_segment(slot: LaserSlot, safe_origin: Vector3, dir: Vector3) -> void:
	var wall_info := _field.probe_forward_wall(safe_origin, dir, 48.0, 1.0)
	slot.active = true
	slot.dir = dir
	slot.origin = safe_origin
	slot.pos = safe_origin
	slot.traveled = 0.0
	slot.speed = _p2.p2_tri_laser_speed
	slot.radius = _p2.p2_tri_laser_radius
	slot.length = _p2.p2_tri_laser_length
	slot.damage = _p2.p2_tri_laser_damage
	slot.wall_dist = maxf(float(wall_info.dist), 2.5)
	slot.wall_pos = Vector3(wall_info.pos.x, _field.arena_center.y + 0.40, wall_info.pos.z)
	slot.wall_normal = wall_info.inward
	slot.hit_done = false
	slot.launch_age = 0.0

	slot.launch_ring.global_transform = _field.align_along_direction(dir, safe_origin + dir * 0.38, Vector3(1.4, 1.2, 1.4))
	slot.launch_flash.global_transform = _field.align_along_direction(dir, safe_origin, Vector3(1.3, 1.2, 1.3))
	slot.launch_ring.show()
	slot.launch_flash.show()
	slot.launch_mat.set_shader_parameter(&"alpha_mult", 1.22)
	slot.launch_flash_mat.set_shader_parameter(&"alpha_mult", 1.28)
	_sync_laser_meshes(slot)
	slot.core.show()
	slot.fins.show()
	for r_mi: MeshInstance3D in slot.rings:
		r_mi.show()


func _step_laser(slot: LaserSlot, delta: float) -> void:
	if slot.pause_left >= 0.0:
		slot.pause_left -= delta
		if slot.pause_left <= 0.0:
			slot.pause_left = -1.0
			_launch_bounce_segment(slot)
		return

	var prev := slot.pos
	slot.traveled = minf(slot.wall_dist, slot.traveled + slot.speed * delta)
	slot.pos = slot.origin + slot.dir * slot.traveled

	# Tia laser xuyên qua Player nếu trúng (gây tối đa 1 hit mỗi chặng), CHỈ nổ khi đâm vào tường đá đối diện.
	if not slot.hit_done and _check_laser_player_hit(slot, prev, slot.pos, slot.radius + 0.45):
		slot.hit_done = true

	if slot.traveled >= slot.wall_dist - 0.05:
		_detonate_laser_wall(slot)
		return

	_sync_laser_meshes(slot)


func _launch_bounce_segment(slot: LaserSlot) -> void:
	var target_node: Node3D = null
	if is_instance_valid(_field.boss) and is_instance_valid(_field.boss.target):
		target_node = _field.boss.target as Node3D
	elif is_inside_tree():
		target_node = get_tree().get_first_node_in_group(&"player") as Node3D

	var inward := slot.bounce_normal.slide(Vector3.UP).normalized()
	if inward.is_zero_approx():
		inward = (_field.arena_center - slot.bounce_origin).slide(Vector3.UP).normalized()
	if inward.is_zero_approx():
		inward = Vector3.BACK

	var next_dir := inward
	if is_instance_valid(target_node):
		var to_p := (target_node.global_position - slot.bounce_origin).slide(Vector3.UP)
		if to_p.length_squared() > 0.04:
			var cand := to_p.normalized()
			if cand.dot(inward) >= 0.18:
				next_dir = cand
			else:
				# Nếu Player đứng sát mặt tường vừa nổ, bẻ chệch góc an toàn vào lòng sân để tia không kẹt ngay tại chỗ.
				next_dir = (cand - inward * cand.dot(inward) + inward * 0.35).normalized()

	_bounce_dirs.append(next_dir)
	_start_laser_segment(slot, slot.bounce_origin, next_dir)
	ScreenShake.add_trauma_at(0.24, slot.bounce_origin, 8.0, 24.0)
	if is_instance_valid(_field.boss):
		_field.boss.play_sfx_at(&"p2_laser_ricochet", slot.bounce_origin, 0.0, float(_bounce_dirs.size() - 1) * 0.06)


func _check_laser_player_hit(slot: LaserSlot, seg_a: Vector3, seg_b: Vector3, hit_r: float) -> bool:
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
			var sample_pt := Vector3(closest2.x, slot.origin.y, closest2.y)
			if _field.damage_sphere(sample_pt, hit_r, slot.damage, 8.5, slot.origin) > 0:
				return true
	var mid := (seg_a + seg_b) * 0.5
	return _field.damage_sphere(mid, hit_r, slot.damage, 8.5, slot.origin) > 0


func _detonate_laser_wall(slot: LaserSlot) -> void:
	slot.core.hide()
	slot.fins.hide()
	for r_mi: MeshInstance3D in slot.rings:
		r_mi.hide()

	var blast_pos := slot.wall_pos
	_wall_blast_positions.append(blast_pos)
	var bl := _acquire_wall_blast()
	if bl != null:
		bl.age = 0.0
		bl.center = blast_pos
		bl.radius = _p2.p2_tri_laser_wall_blast_radius
		var floor_y := _field.arena_center.y
		var rot_0 := _rng.randf_range(0.0, TAU)
		bl.ring_low.global_position = Vector3(blast_pos.x, floor_y + 0.18, blast_pos.z)
		bl.ring_low.rotation.y = rot_0
		bl.ring_low.scale = Vector3.ONE
		bl.ring_low.show()
		bl.ring_mid.global_position = Vector3(blast_pos.x, floor_y + 1.15, blast_pos.z)
		bl.ring_mid.rotation.y = rot_0 + 1.05
		bl.ring_mid.scale = Vector3(0.92, 1.0, 0.92)
		bl.ring_mid.show()
		bl.ring_high.global_position = Vector3(blast_pos.x, floor_y + 2.45, blast_pos.z)
		bl.ring_high.rotation.y = rot_0 + 2.10
		bl.ring_high.scale = Vector3(0.84, 1.0, 0.84)
		bl.ring_high.show()
		bl.ring_crown.global_position = Vector3(blast_pos.x, floor_y + 3.95, blast_pos.z)
		bl.ring_crown.rotation.y = rot_0 + 3.15
		bl.ring_crown.scale = Vector3(0.76, 1.0, 0.76)
		bl.ring_crown.show()
		bl.vortex.global_position = Vector3(blast_pos.x, floor_y + 0.12, blast_pos.z)
		bl.vortex.show()
		bl.coils.global_position = Vector3(blast_pos.x, floor_y + 0.12, blast_pos.z)
		bl.coils.show()
		bl.ring_ground.global_position = Vector3(blast_pos.x, floor_y + 0.14, blast_pos.z)
		bl.ring_ground.scale = Vector3.ONE
		bl.ring_ground.show()

	_field.damage_sphere(blast_pos, _p2.p2_tri_laser_wall_blast_radius, _p2.p2_tri_laser_wall_blast_damage, _field.data.wing_wall_blast_knockback, blast_pos)
	ScreenShake.add_trauma_at(0.45, blast_pos, 12.0, 30.0)
	if is_instance_valid(_field.boss):
		_field.boss.play_sfx_at(&"wall_wind_blast", blast_pos)

	if slot.bounces_left > 0:
		slot.bounces_left -= 1
		slot.bounce_origin = _field.clamp_origin_inside_arena(Vector3(blast_pos.x, _field.arena_center.y + 0.85, blast_pos.z) + slot.wall_normal * 0.70, 0.85)
		slot.bounce_normal = slot.wall_normal
		if _p2.p2_tri_laser_bounce_pause > 0.005:
			slot.pause_left = _p2.p2_tri_laser_bounce_pause
			slot.launch_age = 0.0
			slot.launch_ring.global_transform = _field.align_along_direction(slot.wall_normal, slot.bounce_origin, Vector3(1.5, 1.2, 1.5))
			slot.launch_flash.global_transform = _field.align_along_direction(slot.wall_normal, slot.bounce_origin, Vector3(1.4, 1.2, 1.4))
			slot.launch_ring.show()
			slot.launch_flash.show()
			slot.launch_mat.set_shader_parameter(&"alpha_mult", 1.25)
			slot.launch_flash_mat.set_shader_parameter(&"alpha_mult", 1.32)
		else:
			_launch_bounce_segment(slot)
	else:
		slot.active = false
		# Đã bỏ 3 vệt gió trượt sàn ở lần chạm tường thứ 3 Phase 2.


func _step_wall_blast(bl: WallBlastSlot, delta: float) -> void:
	bl.age += delta
	var u := clampf(bl.age / 0.82, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.2)
	var r := lerpf(1.1, bl.radius, ease_u)
	var floor_y := _field.arena_center.y

	bl.ring_low.global_position.y = floor_y + lerpf(0.18, 0.95, ease_u)
	bl.ring_low.scale = Vector3(r * 1.08, 1.0 + 0.30 * ease_u, r * 1.08)
	bl.ring_low.rotation.y += delta * 4.5
	bl.ring_mid.global_position.y = floor_y + lerpf(1.15, 3.55, ease_u)
	bl.ring_mid.scale = Vector3(r * 0.94, 1.0 + 0.50 * ease_u, r * 0.94)
	bl.ring_mid.rotation.y += delta * 5.8
	bl.ring_high.global_position.y = floor_y + lerpf(2.45, 6.40, ease_u)
	bl.ring_high.scale = Vector3(r * 0.82, 1.0 + 0.65 * ease_u, r * 0.82)
	bl.ring_high.rotation.y += delta * 7.0
	bl.ring_crown.global_position.y = floor_y + lerpf(3.95, 9.50, ease_u)
	bl.ring_crown.scale = Vector3(r * 0.72, 1.0 + 0.75 * ease_u, r * 0.72)
	bl.ring_crown.rotation.y += delta * 8.2

	bl.vortex.scale = Vector3(r * 0.68, lerpf(2.4, 9.8, ease_u), r * 0.68)
	bl.coils.scale = Vector3(r * 0.70, lerpf(2.6, 10.1, ease_u), r * 0.70)
	bl.ring_ground.scale = Vector3(r * 1.35, r * 1.35, 1.0)

	var fade := 1.0 - smoothstep(0.36, 1.0, u)
	bl.ribbon_mat.set_shader_parameter(&"alpha_mult", fade * 1.28)
	bl.ring_mat.set_shader_parameter(&"alpha_mult", fade * 1.15)
	bl.vortex_mat.set_shader_parameter(&"alpha_mult", fade * 0.94)
	bl.coils_mat.set_shader_parameter(&"alpha_mult", fade * 1.18)
	if u >= 1.0:
		bl.age = -1.0
		bl.ring_low.hide()
		bl.ring_mid.hide()
		bl.ring_high.hide()
		bl.ring_crown.hide()
		bl.vortex.hide()
		bl.coils.hide()
		bl.ring_ground.hide()


func _spawn_rebound_blades(origin: Vector3, center_dir: Vector3, blade_count: int) -> void:
	var count := mini(maxi(blade_count, 0), MAX_REBOUND_BLADES)
	if count <= 0:
		return
	var safe_origin := _field.clamp_origin_inside_arena(Vector3(origin.x, _field.arena_center.y + 0.14, origin.z), 0.85)
	var spread := deg_to_rad(_p2.p2_tri_laser_rebound_spread_deg)
	for i: int in count:
		var rb := _acquire_rebound()
		if rb == null:
			return
		_spawned_rebound_total += 1
		var offset_ang := 0.0 if count == 1 else lerpf(-spread, spread, float(i) / float(count - 1))
		rb.dir = center_dir.rotated(Vector3.UP, offset_ang).normalized()
		rb.pos = Vector3(safe_origin.x, _field.arena_center.y + 0.14, safe_origin.z)
		rb.traveled = 0.0
		var opp := _field.probe_forward_wall(rb.pos, rb.dir, _field.data.wing_rebound_range, 1.0)
		rb.wall_dist = minf(_field.data.wing_rebound_range, maxf(float(opp.dist), 3.0))
		rb.wall_pos = Vector3(opp.pos.x, _field.arena_center.y + 0.14, opp.pos.z)
		rb.shatter_pos = rb.wall_pos
		rb.hit_done = false
		rb.active = true
		rb.shattering = false
		var yaw := atan2(rb.dir.x, rb.dir.z)
		rb.mesh_outer.global_position = rb.pos
		rb.mesh_outer.rotation.y = yaw
		rb.mesh_core.global_position = rb.pos + rb.dir * 0.18 + Vector3.UP * 0.04
		rb.mesh_core.rotation.y = yaw
		rb.mesh_wake.global_position = rb.pos
		rb.mesh_wake.rotation = Vector3(0.0, yaw, 0.0)
		rb.mesh_outer.show()
		rb.mesh_core.show()
		rb.mesh_wake.show()
		rb.shatter_low.hide()
		rb.shatter_mid.hide()
		rb.shatter_high.hide()


func _step_rebound(rb: ReboundSlot, delta: float) -> void:
	if rb.shattering:
		rb.shatter_age += delta
		var u := clampf(rb.shatter_age / 0.44, 0.0, 1.0)
		var ease_u := 1.0 - pow(1.0 - u, 2.1)
		var r := lerpf(1.2, 3.6, ease_u)
		rb.shatter_low.global_position.y = rb.shatter_pos.y + lerpf(0.12, 0.50, ease_u)
		rb.shatter_low.scale = Vector3(r, 1.0 + 0.15 * ease_u, r)
		rb.shatter_low.rotation.y += delta * 4.8
		rb.shatter_mid.global_position.y = rb.shatter_pos.y + lerpf(0.42, 1.35, ease_u)
		rb.shatter_mid.scale = Vector3(r * 0.88, 1.0 + 0.25 * ease_u, r * 0.88)
		rb.shatter_mid.rotation.y += delta * 6.0
		rb.shatter_high.global_position.y = rb.shatter_pos.y + lerpf(0.82, 2.30, ease_u)
		rb.shatter_high.scale = Vector3(r * 0.76, 1.0 + 0.35 * ease_u, r * 0.76)
		rb.shatter_high.rotation.y += delta * 7.2
		rb.shatter_mat.set_shader_parameter(&"alpha_mult", (1.0 - smoothstep(0.32, 1.0, u)) * 1.28)
		if u >= 1.0:
			rb.shattering = false
			rb.shatter_low.hide()
			rb.shatter_mid.hide()
			rb.shatter_high.hide()
		return

	var d := _field.data
	var step := minf(d.wing_rebound_speed * delta, maxf(rb.wall_dist - rb.traveled, 0.0))
	var next_pos := rb.pos + rb.dir * step
	rb.traveled += step

	if not rb.hit_done:
		if _field.damage_sphere(next_pos + Vector3.UP * 0.5, 1.55, d.wing_rebound_damage, 7.5, rb.pos) > 0:
			rb.hit_done = true

	if rb.traveled >= rb.wall_dist - 0.15:
		rb.active = false
		rb.shattering = true
		rb.shatter_age = 0.0
		rb.shatter_pos = rb.wall_pos
		rb.mesh_outer.hide()
		rb.mesh_core.hide()
		rb.mesh_wake.hide()
		var rot_0 := atan2(rb.dir.x, rb.dir.z)
		rb.shatter_low.global_position = rb.shatter_pos + Vector3.UP * 0.12
		rb.shatter_low.rotation.y = rot_0
		rb.shatter_low.scale = Vector3(1.2, 1.0, 1.2)
		rb.shatter_mid.global_position = rb.shatter_pos + Vector3.UP * 0.42
		rb.shatter_mid.rotation.y = rot_0 + 1.05
		rb.shatter_mid.scale = Vector3(1.05, 1.0, 1.05)
		rb.shatter_high.global_position = rb.shatter_pos + Vector3.UP * 0.82
		rb.shatter_high.rotation.y = rot_0 + 2.15
		rb.shatter_high.scale = Vector3(0.90, 1.0, 0.90)
		rb.shatter_low.show()
		rb.shatter_mid.show()
		rb.shatter_high.show()
		rb.shatter_mat.set_shader_parameter(&"alpha_mult", 1.28)
		return

	rb.pos = next_pos
	rb.mesh_outer.global_position = rb.pos
	rb.mesh_core.global_position = rb.pos + rb.dir * 0.18 + Vector3.UP * 0.04
	rb.mesh_wake.global_position = rb.pos


func _acquire_wall_blast() -> WallBlastSlot:
	for bl: WallBlastSlot in _blasts:
		if bl.age < 0.0:
			return bl
	return null


func _acquire_rebound() -> ReboundSlot:
	for rb: ReboundSlot in _rebounds:
		if not rb.active and not rb.shattering:
			return rb
	return null


func _build_shrouds() -> void:
	_shroud_mat = ShaderMaterial.new()
	_shroud_mat.shader = PROJECTILE_SHADER
	_shroud_mat.set_shader_parameter(&"mode", 3.0)
	_shroud_mat.set_shader_parameter(&"color_edge", P2_BODY_COL)
	_shroud_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
	_shroud_mat.set_shader_parameter(&"spin_speed", 16.0)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.28
	cyl.bottom_radius = 0.68
	cyl.height = 1.25
	cyl.radial_segments = 10
	cyl.cap_top = false
	cyl.cap_bottom = false
	for i: int in 8:
		_shroud_meshes.append(_make_mi("P2WingShroud_%d" % i, cyl, _shroud_mat))


func _build_lasers() -> void:
	var core_mat := ShaderMaterial.new()
	core_mat.shader = BEAM_SHADER
	core_mat.set_shader_parameter(&"mode", 1.0)
	core_mat.set_shader_parameter(&"core_cyan", P2_BODY_COL)
	core_mat.set_shader_parameter(&"rim_white", P2_CORE_COL)

	var helix_mat := ShaderMaterial.new()
	helix_mat.shader = BEAM_SHADER
	helix_mat.set_shader_parameter(&"mode", 2.0)
	helix_mat.set_shader_parameter(&"core_cyan", P2_OUTER_COL)
	helix_mat.set_shader_parameter(&"rim_white", P2_CORE_COL)

	var lance_mesh := AshwingWindMeshes.build_lance_mesh()
	var helix_mesh := AshwingWindMeshes.build_lance_helix_mesh()
	var sonic_cyl := CylinderMesh.new()
	sonic_cyl.top_radius = 1.35
	sonic_cyl.bottom_radius = 0.92
	sonic_cyl.height = 0.34
	sonic_cyl.radial_segments = 14
	sonic_cyl.cap_top = false
	sonic_cyl.cap_bottom = false
	var launch_cyl := CylinderMesh.new()
	launch_cyl.top_radius = 1.2
	launch_cyl.bottom_radius = 0.5
	launch_cyl.height = 0.85
	launch_cyl.radial_segments = 16
	launch_cyl.cap_top = false
	launch_cyl.cap_bottom = false
	var launch_ribbon := AshwingWindMeshes.build_wind_ribbon_ring_mesh(3, 2.5, 0.55, 1.15, 0.14)

	var sonic_mat := ShaderMaterial.new()
	sonic_mat.shader = RING_SHADER
	sonic_mat.set_shader_parameter(&"mode", 1.0)
	sonic_mat.set_shader_parameter(&"progress", 1.0)

	for i: int in MAX_LASERS:
		var slot := LaserSlot.new()
		slot.launch_mat = ShaderMaterial.new()
		slot.launch_mat.shader = RING_SHADER
		slot.launch_mat.set_shader_parameter(&"mode", 1.0)
		slot.launch_mat.set_shader_parameter(&"progress", 1.0)
		slot.launch_flash_mat = ShaderMaterial.new()
		slot.launch_flash_mat.shader = PROJECTILE_SHADER
		slot.launch_flash_mat.set_shader_parameter(&"mode", 2.0)
		slot.launch_flash_mat.set_shader_parameter(&"color_edge", P2_OUTER_COL)
		slot.launch_flash_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
		slot.launch_flash_mat.set_shader_parameter(&"spin_speed", 15.0)
		slot.launch_ring = _make_mi("P2LaserLaunchRing_%d" % i, launch_cyl, slot.launch_mat)
		slot.launch_flash = _make_mi("P2LaserLaunchFlash_%d" % i, launch_ribbon, slot.launch_flash_mat)
		slot.core = _make_mi("P2LaserCore_%d" % i, lance_mesh, core_mat)
		slot.fins = _make_mi("P2LaserHelix_%d" % i, helix_mesh, helix_mat)
		for k: int in 3:
			slot.rings.append(_make_mi("P2LaserSonic_%d_%d" % [i, k], sonic_cyl, sonic_mat))
		_lasers.append(slot)


func _build_wall_blasts() -> void:
	var blast_ribbon := AshwingWindMeshes.build_wind_ribbon_ring_mesh(4, 2.55, 0.52, 1.20, 0.24)
	var funnel := AshwingWindMeshes.build_tornado_funnel_mesh()
	var coils := AshwingWindMeshes.build_tornado_coils_mesh()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)

	for i: int in MAX_LASERS:
		var bl := WallBlastSlot.new()
		bl.ribbon_mat = ShaderMaterial.new()
		bl.ribbon_mat.shader = PROJECTILE_SHADER
		bl.ribbon_mat.set_shader_parameter(&"mode", 2.0)
		bl.ribbon_mat.set_shader_parameter(&"color_edge", P2_BODY_COL)
		bl.ribbon_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
		bl.ribbon_mat.set_shader_parameter(&"spin_speed", 13.0)

		bl.ring_mat = ShaderMaterial.new()
		bl.ring_mat.shader = CIRCLE_SHADER
		bl.ring_mat.set_shader_parameter(&"mode", 1.0)
		bl.ring_mat.set_shader_parameter(&"color_outer", P2_OUTER_COL)
		bl.ring_mat.set_shader_parameter(&"color_body", P2_BODY_COL)
		bl.ring_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
		bl.ring_mat.set_shader_parameter(&"progress", 1.0)

		bl.vortex_mat = ShaderMaterial.new()
		bl.vortex_mat.shader = TORNADO_SHADER
		bl.vortex_mat.set_shader_parameter(&"mode", 0.0)
		bl.vortex_mat.set_shader_parameter(&"color_outer", P2_OUTER_COL)
		bl.vortex_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
		bl.vortex_mat.set_shader_parameter(&"spin_speed", 12.5)

		bl.coils_mat = ShaderMaterial.new()
		bl.coils_mat.shader = TORNADO_SHADER
		bl.coils_mat.set_shader_parameter(&"mode", 1.0)
		bl.coils_mat.set_shader_parameter(&"color_outer", P2_BODY_COL)
		bl.coils_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
		bl.coils_mat.set_shader_parameter(&"spin_speed", 14.0)

		bl.ring_low = _make_mi("P2WallRibbonLow_%d" % i, blast_ribbon, bl.ribbon_mat)
		bl.ring_mid = _make_mi("P2WallRibbonMid_%d" % i, blast_ribbon, bl.ribbon_mat)
		bl.ring_high = _make_mi("P2WallRibbonHigh_%d" % i, blast_ribbon, bl.ribbon_mat)
		bl.ring_crown = _make_mi("P2WallRibbonCrown_%d" % i, blast_ribbon, bl.ribbon_mat)
		bl.vortex = _make_mi("P2WallVortex_%d" % i, funnel, bl.vortex_mat)
		bl.coils = _make_mi("P2WallCoils_%d" % i, coils, bl.coils_mat)
		bl.ring_ground = _make_mi("P2WallRingGround_%d" % i, quad, bl.ring_mat)
		bl.ring_ground.rotation.x = -PI * 0.5
		_blasts.append(bl)


func _build_rebounds() -> void:
	var outer_mesh := AshwingWindMeshes.build_rebound_blade_mesh(1.06, 1.05)
	var core_mesh := AshwingWindMeshes.build_rebound_blade_mesh(0.84, 0.86)
	var wake_mesh := AshwingWindMeshes.build_blade_slipstream_wake_mesh(1.02)
	var shatter_ribbon := AshwingWindMeshes.build_wind_ribbon_ring_mesh(3, 2.75, 0.52, 1.18, 0.20)

	var outer_mat := _make_cone_mat(3.0, P2_OUTER_COL, P2_CORE_COL, 1.18)
	var core_mat := _make_cone_mat(3.0, P2_BODY_COL, P2_CORE_COL, 1.22)
	var wake_mat := _make_cone_mat(4.0, P2_OUTER_COL, P2_CORE_COL, 0.68)

	for i: int in MAX_REBOUND_BLADES:
		var rb := ReboundSlot.new()
		rb.shatter_mat = ShaderMaterial.new()
		rb.shatter_mat.shader = PROJECTILE_SHADER
		rb.shatter_mat.set_shader_parameter(&"mode", 2.0)
		rb.shatter_mat.set_shader_parameter(&"color_edge", P2_BODY_COL)
		rb.shatter_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
		rb.shatter_mat.set_shader_parameter(&"spin_speed", 12.5)
		rb.mesh_outer = _make_mi("P2ReboundOuter_%d" % i, outer_mesh, outer_mat)
		rb.mesh_core = _make_mi("P2ReboundCore_%d" % i, core_mesh, core_mat)
		rb.mesh_wake = _make_mi("P2ReboundWake_%d" % i, wake_mesh, wake_mat)
		rb.shatter_low = _make_mi("P2ReboundShatterLow_%d" % i, shatter_ribbon, rb.shatter_mat)
		rb.shatter_mid = _make_mi("P2ReboundShatterMid_%d" % i, shatter_ribbon, rb.shatter_mat)
		rb.shatter_high = _make_mi("P2ReboundShatterHigh_%d" % i, shatter_ribbon, rb.shatter_mat)
		_rebounds.append(rb)


func _make_cone_mat(mode_val: float, edge_col: Color, core_col: Color, alpha_val: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CONE_SHADER
	mat.set_shader_parameter(&"mode", mode_val)
	mat.set_shader_parameter(&"arena_radius", 0.0)
	mat.set_shader_parameter(&"color_edge", edge_col)
	mat.set_shader_parameter(&"color_core", core_col)
	mat.set_shader_parameter(&"alpha_mult", alpha_val)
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
