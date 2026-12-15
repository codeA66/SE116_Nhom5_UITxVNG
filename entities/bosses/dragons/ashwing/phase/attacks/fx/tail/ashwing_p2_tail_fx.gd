class_name AshwingP2TailFx
extends Node3D
## Đòn Phase 2 P2-6:
## Đuôi uốn 360° tụ lực -> phóng micro-laser siêu nhanh (0 sát thương) tạo vết nứt đất & đá văng ->
## sau 1.0s cảnh báo cyclone surge lan rộng -> nổ vòng xoáy Rasenshuriken 3.0s gây sát thương nhiều nhịp kèm đẩy lùi ra ngoài.

const WEAPON_SHADER := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/shaders/ashwing_p2_spirit_weapon.gdshader")
const CIRCLE_SHADER := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/shaders/ashwing_p2_magic_circle.gdshader")
const BEAM_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_beam.gdshader")
const PROJ_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_projectile.gdshader")
const TORNADO_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_tornado.gdshader")
const SPIRIT_MESHES := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/spirit/ashwing_p2_spirit_meshes.gd")
const P2_DATA := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")
const P2_TAIL_RIG := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/tail/ashwing_p2_tail_rig.gd")

const P2_OUTER_COL := Color(0.08, 0.84, 0.92)
const P2_BODY_COL := Color(0.32, 0.96, 1.0)
const P2_CORE_COL := Color(0.98, 1.0, 1.0)

const MAX_SPOTS: int = 6
const ROCKS_PER_SPOT: int = 8

enum SpotStage { IDLE, AIM_WAIT, CHARGE, WARN, DOME }


class RockChunk:
	var age: float = -1.0
	var vel: Vector3 = Vector3.ZERO
	var mesh: MeshInstance3D


class ShurikenSpot:
	var stage: SpotStage = SpotStage.IDLE
	var age: float = 0.0
	var laser_age: float = -1.0
	var hit_cooldown: float = 0.0
	var hold_tail_after: bool = false
	var ground_pos: Vector3 = Vector3.ZERO
	var laser_origin: Vector3 = Vector3.ZERO
	var charge_dur: float = 0.65
	var warn_dur: float = 1.0
	var dome_dur: float = 3.0
	var dome_radius: float = 4.6
	var dome_dmg: int = DamageInfo.BASE_HIT
	var hit_tick: float = 0.55
	var knockback: float = 13.0
	var micro_laser: MeshInstance3D
	var crack_decal: MeshInstance3D
	var warn_ring: MeshInstance3D
	var warn_funnel: MeshInstance3D
	var dome_disc: MeshInstance3D
	var dome_shell: MeshInstance3D
	var dome_blades: MeshInstance3D
	var crack_mat: ShaderMaterial
	var warn_mat: ShaderMaterial
	var warn_funnel_mat: ShaderMaterial
	var dome_disc_mat: ShaderMaterial
	var dome_shell_mat: ShaderMaterial
	var dome_blades_mat: ShaderMaterial
	var rocks: Array[RockChunk] = []


var _field: AshwingWindField
var _tail_rig: P2_TAIL_RIG
var _p2: P2_DATA
var _rng := RandomNumberGenerator.new()
var _spin: float = 0.0
var _total_shots: int = 0
var _last_origin: Vector3 = Vector3.ZERO
var _last_target: Vector3 = Vector3.ZERO
var _sequence_hold: bool = false
var _return_hold_timer: float = -1.0

var _tip_orb: MeshInstance3D
var _tip_ring: MeshInstance3D
var _tip_mat: ShaderMaterial
var _charge_nodes: Array[MeshInstance3D] = []
var _charge_node_mats: Array[ShaderMaterial] = []
var _charge_rings: Array[MeshInstance3D] = []
var _charge_ring_mats: Array[ShaderMaterial] = []
var _spots: Array[ShurikenSpot] = []


func setup(wind_field: AshwingWindField, tail_rig: P2_TAIL_RIG, phase2_data: P2_DATA) -> void:
	_field = wind_field
	_tail_rig = tail_rig
	_p2 = phase2_data
	_rng.randomize()
	_build_tip_fx()
	_build_spot_pool()
	set_physics_process(false)


func fire_single_shot(phase2_data: P2_DATA = null, hold_tail_after: bool = false) -> void:
	if phase2_data != null:
		_p2 = phase2_data
	if not is_instance_valid(_field) or not is_instance_valid(_field.boss) or _p2 == null:
		return
	_field.ensure_arena_bounds()

	var spot := _acquire_spot()
	spot.stage = SpotStage.AIM_WAIT
	spot.age = 0.0
	spot.laser_age = -1.0
	spot.hit_cooldown = 0.0
	spot.hold_tail_after = hold_tail_after
	spot.charge_dur = maxf(_p2.p2_tail_charge_duration, 0.08)
	spot.warn_dur = maxf(_p2.p2_tail_warning_duration, 0.15)
	spot.dome_dur = maxf(_p2.p2_tail_dome_duration, 0.25)
	spot.dome_radius = _p2.p2_tail_dome_radius
	spot.dome_dmg = _p2.p2_tail_dome_damage
	spot.hit_tick = maxf(_p2.p2_tail_dome_hit_tick, 0.15)
	spot.knockback = _p2.p2_tail_dome_knockback
	_total_shots += 1
	_sequence_hold = _sequence_hold or hold_tail_after
	_return_hold_timer = -1.0

	if _tail_rig != null:
		_tail_rig.begin_aim(_player_foot_pos(), _p2)
	set_physics_process(true)


func end_sequence_and_return(hold_sec: float = -1.0) -> void:
	_sequence_hold = false
	if _tail_rig == null or _tail_rig.is_idle():
		_return_hold_timer = -1.0
		return
	var wait_hold := hold_sec if hold_sec >= 0.0 else (_p2.p2_tail_hold_after_last if _p2 != null else 0.8)
	if wait_hold <= 0.01:
		_return_hold_timer = -1.0
		_tail_rig.begin_return(_p2.p2_tail_return_duration if _p2 != null else 1.6)
	else:
		_return_hold_timer = wait_hold
	set_physics_process(true)


func clear() -> void:
	if is_instance_valid(_field) and is_instance_valid(_field.boss):
		_field.boss.stop_sfx(&"p2_tail_charge_zap")
		_field.boss.stop_sfx(&"p2_shuriken_warn")
		_field.boss.stop_sfx(&"p2_shuriken_dome")
	_tip_orb.hide()
	_tip_ring.hide()
	for node_mi: MeshInstance3D in _charge_nodes:
		node_mi.hide()
	for ring_mi: MeshInstance3D in _charge_rings:
		ring_mi.hide()
	_sequence_hold = false
	_return_hold_timer = -1.0
	if _tail_rig != null:
		_tail_rig.reset_immediately()
	for sp: ShurikenSpot in _spots:
		sp.stage = SpotStage.IDLE
		sp.laser_age = -1.0
		sp.hit_cooldown = 0.0
		sp.hold_tail_after = false
		sp.micro_laser.hide()
		sp.crack_decal.hide()
		sp.warn_ring.hide()
		sp.warn_funnel.hide()
		sp.dome_disc.hide()
		sp.dome_shell.hide()
		sp.dome_blades.hide()
		for rk: RockChunk in sp.rocks:
			rk.age = -1.0
			rk.mesh.hide()
	set_physics_process(false)


func reset_counters() -> void:
	_total_shots = 0


func is_busy() -> bool:
	for sp: ShurikenSpot in _spots:
		if sp.stage != SpotStage.IDLE:
			return true
	return false


func is_aiming_or_charging() -> bool:
	for sp: ShurikenSpot in _spots:
		if sp.stage == SpotStage.AIM_WAIT or sp.stage == SpotStage.CHARGE:
			return true
	return false


func is_charging() -> bool:
	return is_aiming_or_charging()


func is_tail_idle() -> bool:
	return _tail_rig == null or _tail_rig.is_idle()


func active_dome_count() -> int:
	var n := 0
	for sp: ShurikenSpot in _spots:
		if sp.stage == SpotStage.DOME:
			n += 1
	return n


func active_crack_count() -> int:
	var n := 0
	for sp: ShurikenSpot in _spots:
		if sp.crack_decal.visible:
			n += 1
	return n


func total_shots_fired() -> int:
	return _total_shots


func get_last_shot_origin() -> Vector3:
	return _last_origin


func get_last_shot_target() -> Vector3:
	return _last_target


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_field) or not is_instance_valid(_field.boss):
		clear()
		return
	_spin += delta
	var target_world := _player_foot_pos()
	if _tail_rig != null and _tail_rig.get_mode() == P2_TAIL_RIG.Mode.AIMING:
		_tail_rig.set_target_world(target_world)

	var any_busy := false
	var active_charge_u := -1.0
	var tip_pos := _tail_rig.get_tip_world_position() if _tail_rig != null else _field.boss.global_position + Vector3.UP * 3.5

	for sp: ShurikenSpot in _spots:
		if sp.stage == SpotStage.IDLE:
			continue
		any_busy = true
		sp.age += delta
		match sp.stage:
			SpotStage.AIM_WAIT:
				var tol := _p2.p2_tail_aim_tolerance_deg if _p2 != null else 10.0
				var wait_max := _p2.p2_tail_aim_wait_max if _p2 != null else 2.5
				var aligned := _tail_rig == null or _tail_rig.is_aim_aligned(tol) or sp.age >= wait_max
				if aligned:
					sp.stage = SpotStage.CHARGE
					sp.age = 0.0
					if is_instance_valid(_field.boss):
						_field.boss.play_sfx_at(&"p2_tail_charge_zap", tip_pos)
			SpotStage.CHARGE:
				var cu := clampf(sp.age / maxf(sp.charge_dur, 0.05), 0.0, 1.0)
				active_charge_u = maxf(active_charge_u, cu)
				if sp.age >= sp.charge_dur:
					_fire_micro_laser(sp, tip_pos, target_world)
			SpotStage.WARN:
				_step_warn(sp, delta)
			SpotStage.DOME:
				_step_dome(sp, delta)
		if sp.laser_age >= 0.0:
			_step_micro_laser(sp, delta)
		_step_rocks(sp, delta)

	_update_tail_charge_vfx(tip_pos, active_charge_u)

	if _return_hold_timer >= 0.0 and not is_aiming_or_charging():
		_return_hold_timer -= delta
		if _return_hold_timer <= 0.0:
			_return_hold_timer = -1.0
			if _tail_rig != null and not _tail_rig.is_idle():
				_tail_rig.begin_return(_p2.p2_tail_return_duration if _p2 != null else 1.6)

	var tail_still_moving := _tail_rig != null and not _tail_rig.is_idle()
	if not any_busy and _return_hold_timer < 0.0 and not tail_still_moving:
		set_physics_process(false)


func _fire_micro_laser(sp: ShurikenSpot, origin: Vector3, target_ground: Vector3) -> void:
	sp.stage = SpotStage.WARN
	sp.age = 0.0
	sp.laser_age = 0.0
	sp.laser_origin = origin
	sp.ground_pos = Vector3(target_ground.x, _field.arena_center.y, target_ground.z)
	_last_origin = origin
	_last_target = sp.ground_pos

	# Tia micro-laser siêu mảnh & siêu nhanh (0 sát thương) nối thẳng từ chóp đuôi xuống chân Player.
	var diff := sp.ground_pos - origin
	var dist := maxf(diff.length(), 0.5)
	sp.micro_laser.global_transform = _field.align_along_direction(diff.normalized(), (origin + sp.ground_pos) * 0.5, Vector3(0.065, dist, 0.065))
	sp.micro_laser.show()

	sp.crack_decal.global_position = sp.ground_pos + Vector3.UP * 0.06
	sp.crack_decal.rotation.y = _rng.randf_range(0.0, TAU)
	sp.crack_decal.scale = Vector3(1.65, 1.65, 1.0)
	sp.crack_mat.set_shader_parameter(&"alpha_mult", 1.18)
	sp.crack_decal.show()

	sp.warn_ring.global_position = sp.ground_pos + Vector3.UP * 0.10
	sp.warn_ring.scale = Vector3(0.5, 0.5, 1.0)
	sp.warn_ring.show()
	sp.warn_funnel.global_position = sp.ground_pos + Vector3.UP * 0.12
	sp.warn_funnel.scale = Vector3(0.45, 0.5, 0.45)
	sp.warn_funnel.show()

	for i: int in sp.rocks.size():
		var rk := sp.rocks[i]
		rk.age = 0.0
		var ang := (float(i) / float(sp.rocks.size())) * TAU + _rng.randf_range(-0.25, 0.25)
		var out_spd := _rng.randf_range(3.2, 6.2)
		rk.vel = Vector3(cos(ang) * out_spd, _rng.randf_range(5.5, 9.2), sin(ang) * out_spd)
		rk.mesh.global_position = sp.ground_pos + Vector3(cos(ang) * 0.25, 0.18, sin(ang) * 0.25)
		rk.mesh.scale = Vector3.ONE * _rng.randf_range(0.14, 0.28)
		rk.mesh.show()

	if not _sequence_hold and not sp.hold_tail_after and not is_aiming_or_charging():
		_return_hold_timer = _p2.p2_tail_auto_hold_after if _p2 != null else 0.45
	if _tail_rig != null:
		_tail_rig.trigger_fire_recoil()
	ScreenShake.add_trauma_at(0.22, origin, 8.0, 22.0)
	if is_instance_valid(_field.boss):
		_field.boss.play_sfx_at(&"p2_shuriken_warn", sp.ground_pos)


func _step_micro_laser(sp: ShurikenSpot, delta: float) -> void:
	sp.laser_age += delta
	if sp.laser_age >= 0.18:
		sp.laser_age = -1.0
		sp.micro_laser.hide()


func _step_warn(sp: ShurikenSpot, delta: float) -> void:
	var u := clampf(sp.age / sp.warn_dur, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 1.8)
	var r := lerpf(0.55, sp.dome_radius, ease_u)
	sp.warn_ring.scale = Vector3(r, r, 1.0)
	sp.warn_mat.set_shader_parameter(&"progress", u)
	sp.warn_mat.set_shader_parameter(&"alpha_mult", 1.15)
	sp.warn_funnel.scale = Vector3(r * 0.42, lerpf(0.4, 2.2, ease_u), r * 0.42)
	sp.warn_funnel.rotation.y += delta * 6.5
	sp.warn_funnel_mat.set_shader_parameter(&"alpha_mult", 0.42 * u)

	if u >= 1.0:
		_erupt_rasenshuriken(sp)


func _erupt_rasenshuriken(sp: ShurikenSpot) -> void:
	sp.stage = SpotStage.DOME
	sp.age = 0.0
	sp.hit_cooldown = 0.0
	sp.warn_ring.hide()
	sp.warn_funnel.hide()

	var r := sp.dome_radius
	sp.dome_disc.global_position = sp.ground_pos + Vector3.UP * 0.12
	sp.dome_disc.scale = Vector3(r * 1.18, r * 1.18, 1.0)
	sp.dome_disc.show()

	sp.dome_shell.global_position = sp.ground_pos + Vector3.UP * 0.06
	sp.dome_shell.scale = Vector3(r * 0.96, r * 0.56, r * 0.96)
	sp.dome_shell.show()

	sp.dome_blades.global_position = sp.ground_pos + Vector3.UP * 0.42
	sp.dome_blades.scale = Vector3(r * 1.06, 1.65, r * 1.06)
	sp.dome_blades.show()

	ScreenShake.add_trauma_at(0.42, sp.ground_pos, 10.0, 28.0)
	if is_instance_valid(_field.boss):
		_field.boss.play_sfx_at(&"p2_shuriken_dome", sp.ground_pos)
	if _apply_dome_hit(sp):
		sp.hit_cooldown = sp.hit_tick


func _step_dome(sp: ShurikenSpot, delta: float) -> void:
	var u := clampf(sp.age / sp.dome_dur, 0.0, 1.0)
	var fade := 1.0 - smoothstep(0.82, 1.0, u)
	var pulse := 1.0 + 0.06 * sin(_spin * 26.0)
	var r := sp.dome_radius * pulse
	sp.dome_disc.scale = Vector3(r * 1.18, r * 1.18, 1.0)
	sp.dome_shell.scale = Vector3(r * 0.96, r * 0.56, r * 0.96)
	sp.dome_blades.scale = Vector3(r * 1.06, 1.65, r * 1.06)
	sp.dome_blades.rotation.y += delta * 18.0

	sp.dome_disc_mat.set_shader_parameter(&"alpha_mult", fade * 1.25)
	sp.dome_shell_mat.set_shader_parameter(&"alpha_mult", fade * 0.92)
	sp.dome_blades_mat.set_shader_parameter(&"alpha_mult", fade * 1.28)
	sp.crack_mat.set_shader_parameter(&"alpha_mult", fade * 1.10)

	# Chỉ reset cooldown khi thực sự gây được sát thương để bước vào vòm hoặc hết i-frames trúng đòn ngay.
	sp.hit_cooldown = maxf(sp.hit_cooldown - delta, 0.0)
	if sp.hit_cooldown <= 0.0 and u < 0.92:
		if _apply_dome_hit(sp):
			sp.hit_cooldown = sp.hit_tick

	if u >= 1.0:
		sp.stage = SpotStage.IDLE
		sp.dome_disc.hide()
		sp.dome_shell.hide()
		sp.dome_blades.hide()
		sp.crack_decal.hide()


func _apply_dome_hit(sp: ShurikenSpot) -> bool:
	var p := _resolve_player()
	if p == null:
		return false
	var dx := p.global_position.x - sp.ground_pos.x
	var dz := p.global_position.z - sp.ground_pos.z
	var max_r := sp.dome_radius + 0.35
	var vertical_dist := maxf(p.global_position.y - sp.ground_pos.y, 0.0)
	if dx * dx + dz * dz > max_r * max_r or vertical_dist > sp.dome_radius * 0.72 + 1.2:
		return false
	var hb := p.get_node_or_null("HurtboxComponent") as HurtboxComponent
	if hb == null or not hb.is_alive():
		return false
	var offset_xz := Vector2(dx, dz)
	var facing_xz := _field.boss.get_facing_direction()
	var out_xz := offset_xz.normalized() if offset_xz.length_squared() > 0.0025 else Vector2(facing_xz.x, facing_xz.z)
	if out_xz.length_squared() < 0.001:
		out_xz = Vector2(1.0, 0.0)
	var out_3d := Vector3(out_xz.x, 0.0, out_xz.y).normalized()
	# Nếu đứng đúng tâm vòng xoáy hoặc nhảy chạm rìa, đẩy Player văng ra ngoài vùng xoáy.
	if _field.deal_wind_damage(hb, sp.dome_dmg, sp.ground_pos - out_3d * 0.5, sp.knockback, p.global_position):
		var char_body := p as Character
		if char_body != null and char_body.wind_receiver != null:
			char_body.wind_receiver.push(out_3d * sp.knockback)
		return true
	return false


func _resolve_player() -> Node3D:
	if is_instance_valid(_field.boss.target):
		return _field.boss.target as Node3D
	if is_inside_tree():
		return get_tree().get_first_node_in_group(&"player") as Node3D
	return null


func _step_rocks(sp: ShurikenSpot, delta: float) -> void:
	var floor_y := _field.arena_center.y + 0.12
	for rk: RockChunk in sp.rocks:
		if rk.age < 0.0:
			continue
		rk.age += delta
		rk.vel.y -= 24.0 * delta
		rk.mesh.global_position += rk.vel * delta
		rk.mesh.rotation += Vector3(6.0, 8.0, 4.0) * delta
		if rk.mesh.global_position.y < floor_y:
			rk.mesh.global_position.y = floor_y
			rk.vel.y = absf(rk.vel.y) * 0.35
			rk.vel.x *= 0.65
			rk.vel.z *= 0.65
		if rk.age >= 0.72:
			rk.age = -1.0
			rk.mesh.hide()


func _acquire_spot() -> ShurikenSpot:
	for sp: ShurikenSpot in _spots:
		if sp.stage == SpotStage.IDLE:
			return sp
	return _spots[0]


func _player_foot_pos() -> Vector3:
	if is_instance_valid(_field.boss.target):
		var p := _field.boss.target as Node3D
		if p != null:
			return _field.clamp_to_arena(p.global_position, 0.8)
	return _field.arena_center


func _update_tail_charge_vfx(tip_pos: Vector3, u: float) -> void:
	if u < 0.0:
		_tip_orb.hide()
		_tip_ring.hide()
		for node_mi: MeshInstance3D in _charge_nodes:
			node_mi.hide()
		for ring_mi: MeshInstance3D in _charge_rings:
			ring_mi.hide()
		return

	# Sóng tụ lực chạy rõ rệt từ gốc đuôi (tail_01) qua từng khớp tới chóp đuôi (tail_10) trước khi bắn.
	var wave_idx := clampf(u / 0.78, 0.0, 1.0) * 9.0
	var jpos := _tail_rig.get_joint_world_positions() if _tail_rig != null else PackedVector3Array()
	var jdirs := _tail_rig.get_joint_world_directions() if _tail_rig != null else []
	if jpos.size() == 10 and _charge_nodes.size() == 10:
		for i: int in 10:
			var front := exp(-pow((float(i) - wave_idx) / 1.35, 2.0))
			var gather := (0.28 + 0.72 * front) if (i >= 8 and u >= 0.65) else front
			var node_mi := _charge_nodes[i]
			if gather <= 0.04:
				node_mi.hide()
				continue
			var base_s := lerpf(0.26, 0.62, float(i) / 9.0) * (0.75 + 0.65 * gather)
			node_mi.global_position = jpos[i]
			node_mi.scale = Vector3.ONE * base_s
			_charge_node_mats[i].set_shader_parameter(&"alpha_mult", 1.38 * gather)
			node_mi.show()

		for r_i: int in _charge_rings.size():
			var r_u := clampf((u - float(r_i) * 0.14) / 0.68, 0.0, 1.0)
			var ring_mi := _charge_rings[r_i]
			if u < float(r_i) * 0.14 or r_u >= 1.0:
				ring_mi.hide()
				continue
			var f_idx := r_u * 9.0
			var i0 := mini(int(floor(f_idx)), 8)
			var frac := f_idx - float(i0)
			var pos_r := jpos[i0].lerp(jpos[i0 + 1], frac)
			var tan_r: Vector3 = (jdirs[i0] as Vector3).lerp(jdirs[i0 + 1] as Vector3, frac).normalized() if jdirs.size() == 10 else Vector3.UP
			var rad := lerpf(0.56, 0.92, r_u)
			var xf := _field.align_along_direction(tan_r, pos_r, Vector3(rad, 0.95, rad))
			xf.basis = xf.basis * Basis(Vector3.UP, _spin * (12.0 + float(r_i) * 3.0))
			ring_mi.global_transform = xf
			_charge_ring_mats[r_i].set_shader_parameter(&"alpha_mult", 1.28 * sin(r_u * PI))
			ring_mi.show()

	var tip_focus := smoothstep(0.42, 1.0, u)
	var pulse := (0.28 + 0.56 * tip_focus) + 0.10 * sin(_spin * 28.0)
	_tip_orb.global_position = tip_pos
	_tip_orb.scale = Vector3.ONE * pulse
	_tip_orb.show()
	_tip_ring.global_position = tip_pos
	_tip_ring.rotation = Vector3(PI * 0.4, _spin * 11.0, 0.2)
	_tip_ring.scale = Vector3.ONE * (pulse * 1.95)
	_tip_ring.show()
	_tip_mat.set_shader_parameter(&"alpha_mult", lerpf(0.45, 1.55, tip_focus))


func _build_tip_fx() -> void:
	var sp := SphereMesh.new()
	sp.radius = 0.45
	sp.height = 0.90
	sp.radial_segments = 10
	sp.rings = 5
	_tip_mat = ShaderMaterial.new()
	_tip_mat.shader = PROJ_SHADER
	_tip_mat.set_shader_parameter(&"mode", 0.0)
	_tip_mat.set_shader_parameter(&"color_edge", P2_BODY_COL)
	_tip_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
	_tip_mat.set_shader_parameter(&"spin_speed", 16.0)
	_tip_orb = _make_mi("P2TailTipOrb", sp, _tip_mat)

	var ring_m := AshwingWindMeshes.build_wind_ribbon_ring_mesh(2, 2.75, 0.42, 0.95, 0.14)
	_tip_ring = _make_mi("P2TailTipRing", ring_m, _tip_mat)

	for i: int in 10:
		var n_mat := ShaderMaterial.new()
		n_mat.shader = PROJ_SHADER
		n_mat.set_shader_parameter(&"mode", 0.0)
		n_mat.set_shader_parameter(&"color_edge", P2_BODY_COL)
		n_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
		n_mat.set_shader_parameter(&"spin_speed", 18.0)
		_charge_node_mats.append(n_mat)
		_charge_nodes.append(_make_mi("P2TailChargeNode_%d" % i, sp, n_mat))

	for r_i: int in 3:
		var r_mat := ShaderMaterial.new()
		r_mat.shader = PROJ_SHADER
		r_mat.set_shader_parameter(&"mode", 2.0)
		r_mat.set_shader_parameter(&"color_edge", P2_OUTER_COL)
		r_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
		r_mat.set_shader_parameter(&"spin_speed", 16.0)
		_charge_ring_mats.append(r_mat)
		_charge_rings.append(_make_mi("P2TailChargeRing_%d" % r_i, ring_m, r_mat))


func _build_spot_pool() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 1.0
	cyl.radial_segments = 8
	var funnel_mesh := AshwingWindMeshes.build_tornado_funnel_mesh()
	var dome_mesh := SphereMesh.new()
	dome_mesh.radius = 1.0
	dome_mesh.height = 2.0
	dome_mesh.radial_segments = 18
	dome_mesh.rings = 10
	var blades_mesh := SPIRIT_MESHES.build_rasenshuriken_blades_mesh()
	var rock_box := BoxMesh.new()
	rock_box.size = Vector3(1.0, 0.75, 0.9)
	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color(0.18, 0.24, 0.28)
	rock_mat.roughness = 0.9

	var laser_mat := ShaderMaterial.new()
	laser_mat.shader = BEAM_SHADER
	laser_mat.set_shader_parameter(&"mode", 1.0)
	laser_mat.set_shader_parameter(&"core_cyan", P2_BODY_COL)
	laser_mat.set_shader_parameter(&"rim_white", P2_CORE_COL)

	for i: int in MAX_SPOTS:
		var sp := ShurikenSpot.new()
		sp.micro_laser = _make_mi("P2TailLaser_%d" % i, cyl, laser_mat)

		sp.crack_mat = ShaderMaterial.new()
		sp.crack_mat.shader = WEAPON_SHADER
		sp.crack_mat.set_shader_parameter(&"mode", 1.0)
		sp.crack_mat.set_shader_parameter(&"color_outer", P2_OUTER_COL)
		sp.crack_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
		sp.crack_decal = _make_mi("P2TailCrack_%d" % i, quad, sp.crack_mat)
		sp.crack_decal.rotation.x = -PI * 0.5

		sp.warn_mat = ShaderMaterial.new()
		sp.warn_mat.shader = CIRCLE_SHADER
		sp.warn_mat.set_shader_parameter(&"mode", 1.0)
		sp.warn_mat.set_shader_parameter(&"color_outer", P2_OUTER_COL)
		sp.warn_mat.set_shader_parameter(&"color_body", P2_BODY_COL)
		sp.warn_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
		sp.warn_mat.set_shader_parameter(&"spin_speed", 3.2)
		sp.warn_ring = _make_mi("P2TailWarn_%d" % i, quad, sp.warn_mat)
		sp.warn_ring.rotation.x = -PI * 0.5

		sp.warn_funnel_mat = ShaderMaterial.new()
		sp.warn_funnel_mat.shader = TORNADO_SHADER
		sp.warn_funnel_mat.set_shader_parameter(&"mode", 0.0)
		sp.warn_funnel_mat.set_shader_parameter(&"color_outer", P2_OUTER_COL)
		sp.warn_funnel_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
		sp.warn_funnel_mat.set_shader_parameter(&"spin_speed", 12.0)
		sp.warn_funnel = _make_mi("P2TailWarnFunnel_%d" % i, funnel_mesh, sp.warn_funnel_mat)

		sp.dome_disc_mat = ShaderMaterial.new()
		sp.dome_disc_mat.shader = WEAPON_SHADER
		sp.dome_disc_mat.set_shader_parameter(&"mode", 2.0)
		sp.dome_disc_mat.set_shader_parameter(&"color_outer", P2_OUTER_COL)
		sp.dome_disc_mat.set_shader_parameter(&"color_body", P2_BODY_COL)
		sp.dome_disc_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
		sp.dome_disc_mat.set_shader_parameter(&"spin_speed", 14.0)
		sp.dome_disc = _make_mi("P2ShurikenDisc_%d" % i, quad, sp.dome_disc_mat)
		sp.dome_disc.rotation.x = -PI * 0.5

		sp.dome_shell_mat = ShaderMaterial.new()
		sp.dome_shell_mat.shader = PROJ_SHADER
		sp.dome_shell_mat.set_shader_parameter(&"mode", 0.0)
		sp.dome_shell_mat.set_shader_parameter(&"color_edge", P2_BODY_COL)
		sp.dome_shell_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
		sp.dome_shell_mat.set_shader_parameter(&"spin_speed", 16.0)
		sp.dome_shell = _make_mi("P2ShurikenDome_%d" % i, dome_mesh, sp.dome_shell_mat)

		sp.dome_blades_mat = ShaderMaterial.new()
		sp.dome_blades_mat.shader = PROJ_SHADER
		sp.dome_blades_mat.set_shader_parameter(&"mode", 2.0)
		sp.dome_blades_mat.set_shader_parameter(&"color_edge", P2_BODY_COL)
		sp.dome_blades_mat.set_shader_parameter(&"color_core", P2_CORE_COL)
		sp.dome_blades_mat.set_shader_parameter(&"spin_speed", 16.0)
		sp.dome_blades = _make_mi("P2ShurikenBlades_%d" % i, blades_mesh, sp.dome_blades_mat)

		for r_idx: int in ROCKS_PER_SPOT:
			var rk := RockChunk.new()
			rk.mesh = _make_mi("P2TailRock_%d_%d" % [i, r_idx], rock_box, rock_mat)
			sp.rocks.append(rk)
		_spots.append(sp)


func _make_mi(mi_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mi_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.hide()
	add_child(mi)
	return mi
