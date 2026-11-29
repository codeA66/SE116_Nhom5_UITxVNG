class_name AshwingP2TornadoFx
extends Node3D
## Đòn Phase 2 nâng cấp P2-1:
## 4 lốc xoáy (1.2x, luôn có 1 cái tại chân Player) di chuyển chậm 4s -> trượt hợp đôi thành 2 lốc lớn (1.44x, hút mạnh hơn) di chuyển 2s ->
## trượt hợp nhất thành 1 lốc đỉnh đứng yên 2s (1.728x, hút mạnh hơn nữa) -> tan vỡ bắn 8 wind blades ra 8 hướng nhanh hơn Player.

const RING_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_ring.gdshader")
const TORNADO_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_tornado.gdshader")
const PROJ_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_projectile.gdshader")
const CONE_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_cone.gdshader")
const P2_DATA := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")

const MAX_TORNADOES: int = 4
const MAX_BLADES: int = 12
const MAX_PAIRS: int = 2

enum Stage {
	IDLE,
	WARNING,
	STAGE_FOUR,
	MERGE_PAIRS,
	STAGE_TWO,
	MERGE_FINAL,
	STAGE_APEX,
	BLADE_BURST,
}


class TornadoSlot:
	var active: bool = false
	var pos: Vector3 = Vector3.ZERO
	var vel_dir: Vector3 = Vector3.FORWARD
	var drift_angle: float = 0.0
	var drift_timer: float = 0.0
	var merge_start: Vector3 = Vector3.ZERO
	var merge_target: Vector3 = Vector3.ZERO
	var start_scale: float = 1.0
	var target_scale: float = 1.0
	var cur_scale: float = 1.0
	var tick_timers: Dictionary = {}
	var ring: MeshInstance3D
	var skirt: MeshInstance3D
	var funnel: MeshInstance3D
	var coils: MeshInstance3D
	var apex_shell: MeshInstance3D
	var base_swirl: MeshInstance3D
	var ring_mat: ShaderMaterial
	var skirt_mat: ShaderMaterial
	var funnel_mat: ShaderMaterial
	var coils_mat: ShaderMaterial
	var apex_mat: ShaderMaterial
	var base_mat: ShaderMaterial


class RadialBlade:
	var active: bool = false
	var shattering: bool = false
	var pos: Vector3 = Vector3.ZERO
	var dir: Vector3 = Vector3.FORWARD
	var speed: float = 16.5
	var max_dist: float = 16.0
	var traveled: float = 0.0
	var shatter_age: float = 0.0
	var hit_ids: Dictionary = {}
	var mesh: MeshInstance3D
	var wake: MeshInstance3D
	var shatter_ring: MeshInstance3D
	var blade_mat: ShaderMaterial
	var wake_mat: ShaderMaterial
	var shatter_mat: ShaderMaterial


var _field: AshwingWindField
var _p2: P2_DATA
var _rng := RandomNumberGenerator.new()

var _stage: Stage = Stage.IDLE
var _stage_age: float = 0.0
var _spawned_blade_count: int = 0
var _active_scale_mult: float = 1.2
var _active_pull_radius: float = 3.2
var _active_pull_speed: float = 2.4

var _slots: Array[TornadoSlot] = []
var _blades: Array[RadialBlade] = []
var _tethers: Array[MeshInstance3D] = []
var _tether_mats: Array[ShaderMaterial] = []
var _diss_low: MeshInstance3D
var _diss_mid: MeshInstance3D
var _diss_high: MeshInstance3D
var _diss_mat: ShaderMaterial
var _diss_age: float = -1.0
var _diss_origin: Vector3 = Vector3.ZERO
var _diss_radius: float = 2.2
var _pair_indices := PackedInt32Array([0, 1, 2, 3])


func setup(wind_field: AshwingWindField, phase2_data: P2_DATA) -> void:
	_field = wind_field
	_p2 = phase2_data
	_rng.randomize()
	_build_tornado_pool()
	_build_merge_tethers()
	_build_dissipation_rings()
	_build_blade_pool()
	set_physics_process(false)


func spawn_merging_wave(phase2_data: P2_DATA = null) -> void:
	if phase2_data != null:
		_p2 = phase2_data
	clear()
	if not is_instance_valid(_field) or not is_instance_valid(_field.boss) or _p2 == null:
		return
	_field.ensure_arena_bounds()

	var count := mini(maxi(_p2.p2_tornado_count, 2), MAX_TORNADOES)
	if count % 2 != 0:
		count -= 1
	var points := _pick_four_positions(count)
	_active_scale_mult = _p2.p2_tornado_tier1_scale
	_active_pull_radius = _p2.p2_tornado_stage1_pull_radius
	_active_pull_speed = _p2.p2_tornado_stage1_pull_speed
	var r1 := _field.data.tornado_radius * _active_scale_mult

	for i: int in points.size():
		var slot := _slots[i]
		slot.active = true
		slot.pos = points[i]
		slot.drift_angle = _rng.randf_range(0.0, TAU)
		slot.vel_dir = Vector3(cos(slot.drift_angle), 0.0, sin(slot.drift_angle))
		slot.drift_timer = _rng.randf_range(0.55, 1.15)
		slot.cur_scale = _active_scale_mult
		slot.start_scale = _active_scale_mult
		slot.target_scale = _active_scale_mult
		slot.tick_timers.clear()
		slot.ring.global_position = slot.pos + Vector3.UP * 0.06
		slot.ring.scale = Vector3(r1, r1, 1.0)
		slot.skirt.global_position = slot.pos + Vector3.UP * 0.36
		slot.skirt.scale = Vector3(r1, 1.0, r1)
		slot.ring.show()
		slot.skirt.show()
		_hide_slot_body(slot)

	_stage = Stage.WARNING
	_stage_age = 0.0
	_spawned_blade_count = 0
	set_physics_process(true)


func clear() -> void:
	_stage = Stage.IDLE
	_stage_age = 0.0
	_diss_age = -1.0
	_spawned_blade_count = 0
	for slot: TornadoSlot in _slots:
		slot.active = false
		slot.tick_timers.clear()
		slot.ring.hide()
		slot.skirt.hide()
		_hide_slot_body(slot)
	for tether: MeshInstance3D in _tethers:
		tether.hide()
	if _diss_low != null:
		_diss_low.hide()
		_diss_mid.hide()
		_diss_high.hide()
	for b: RadialBlade in _blades:
		b.active = false
		b.shattering = false
		b.hit_ids.clear()
		b.mesh.hide()
		b.wake.hide()
		b.shatter_ring.hide()
	set_physics_process(false)


func get_stage() -> int:
	return int(_stage)


func active_tornado_count() -> int:
	var n := 0
	for slot: TornadoSlot in _slots:
		if slot.active:
			n += 1
	return n


func get_active_radius() -> float:
	if _field == null or _field.data == null:
		return 0.0
	return _field.data.tornado_radius * _active_scale_mult


func get_current_pull_speed() -> float:
	return _active_pull_speed


func active_blade_count() -> int:
	var n := 0
	for b: RadialBlade in _blades:
		if b.active or b.shattering:
			n += 1
	return n


func get_spawned_blade_count() -> int:
	return _spawned_blade_count


func is_busy() -> bool:
	return _stage != Stage.IDLE or active_blade_count() > 0 or _diss_age >= 0.0


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_field) or not is_instance_valid(_field.boss) or _p2 == null:
		clear()
		return

	_stage_age += delta
	match _stage:
		Stage.WARNING:
			_step_warning(delta)
		Stage.STAGE_FOUR:
			_step_stage_four(delta)
		Stage.MERGE_PAIRS:
			_step_merge_pairs(delta)
		Stage.STAGE_TWO:
			_step_stage_two(delta)
		Stage.MERGE_FINAL:
			_step_merge_final(delta)
		Stage.STAGE_APEX:
			_step_stage_apex(delta)
		Stage.BLADE_BURST:
			pass

	if _diss_age >= 0.0:
		_step_dissipation(delta)

	_step_blades(delta)

	if _stage == Stage.BLADE_BURST and active_blade_count() == 0 and _diss_age < 0.0:
		_stage = Stage.IDLE
		set_physics_process(false)
	elif _stage == Stage.IDLE and active_blade_count() == 0 and _diss_age < 0.0:
		set_physics_process(false)


func _step_warning(delta: float) -> void:
	var u := clampf(_stage_age / maxf(_p2.p2_tornado_warning_time, 0.05), 0.0, 1.0)
	for slot: TornadoSlot in _slots:
		if not slot.active:
			continue
		slot.ring_mat.set_shader_parameter(&"alpha_mult", 1.12)
		slot.ring_mat.set_shader_parameter(&"progress", u)
		slot.skirt_mat.set_shader_parameter(&"alpha_mult", 1.12)
		slot.skirt_mat.set_shader_parameter(&"progress", u)
		_field.steer_player_wind(slot.pos, _active_pull_radius, _active_pull_speed, delta)

	if _stage_age >= _p2.p2_tornado_warning_time:
		_stage = Stage.STAGE_FOUR
		_stage_age = 0.0
		for slot: TornadoSlot in _slots:
			if not slot.active:
				continue
			slot.ring.hide()
			slot.skirt.hide()
			_show_slot_body(slot, 1.0, false)
			_apply_tornado_contact(slot, _field.data.tornado_radius * slot.cur_scale, _p2.p2_tornado_damage, 8.0)


func _step_stage_four(delta: float) -> void:
	var rise := 1.0 - pow(1.0 - clampf(_stage_age / 0.18, 0.0, 1.0), 2.4)
	for slot: TornadoSlot in _slots:
		if not slot.active:
			continue
		_wander_slot(slot, _p2.p2_tornado_stage1_speed, delta)
		_sync_slot_visuals(slot, rise, 1.0, false, delta)
		_apply_tornado_contact(slot, _field.data.tornado_radius * slot.cur_scale, _p2.p2_tornado_damage, 7.5, delta)
		_field.steer_player_wind(slot.pos, _active_pull_radius, _active_pull_speed, delta)

	if _stage_age >= _p2.p2_tornado_stage1_duration:
		_begin_merge_pairs()


func _begin_merge_pairs() -> void:
	_stage = Stage.MERGE_PAIRS
	_stage_age = 0.0
	var active_ids := _active_slot_indices()
	if active_ids.size() <= 2:
		_begin_stage_two(active_ids)
		return

	# Ghép 2 cặp gần nhau nhất trên sân để đường trượt hợp thể tự nhiên, không cắt chéo loạn.
	var best_pair := [0, 1, 2, 3]
	var best_sum := INF
	var pairings := [
		[0, 1, 2, 3],
		[0, 2, 1, 3],
		[0, 3, 1, 2],
	]
	for p: Array in pairings:
		if p[0] >= active_ids.size() or p[1] >= active_ids.size() or p[2] >= active_ids.size() or p[3] >= active_ids.size():
			continue
		var d_sum := _slots[active_ids[p[0]]].pos.distance_to(_slots[active_ids[p[1]]].pos) + _slots[active_ids[p[2]]].pos.distance_to(_slots[active_ids[p[3]]].pos)
		if d_sum < best_sum:
			best_sum = d_sum
			best_pair = p

	_pair_indices = PackedInt32Array([
		active_ids[best_pair[0]],
		active_ids[best_pair[1]],
		active_ids[best_pair[2]],
		active_ids[best_pair[3]],
	])
	for pair_idx: int in MAX_PAIRS:
		var a := _slots[_pair_indices[pair_idx * 2]]
		var b := _slots[_pair_indices[pair_idx * 2 + 1]]
		var mid := (a.pos + b.pos) * 0.5
		mid.y = _field.arena_center.y
		a.merge_start = a.pos
		b.merge_start = b.pos
		a.merge_target = mid
		b.merge_target = mid


func _step_merge_pairs(delta: float) -> void:
	var u := clampf(_stage_age / maxf(_p2.p2_tornado_merge_duration, 0.05), 0.0, 1.0)
	var ease_u := u * u * (3.0 - 2.0 * u)
	for pair_idx: int in MAX_PAIRS:
		var a := _slots[_pair_indices[pair_idx * 2]]
		var b := _slots[_pair_indices[pair_idx * 2 + 1]]
		if not a.active or not b.active:
			continue
		a.pos = a.merge_start.lerp(a.merge_target, ease_u)
		b.pos = b.merge_start.lerp(b.merge_target, ease_u)
		_sync_slot_visuals(a, 1.0, 1.08, false, delta)
		_sync_slot_visuals(b, 1.0, 1.08, false, delta)
		_sync_tether(pair_idx, a.pos + Vector3.UP * 1.4, b.pos + Vector3.UP * 1.4, 1.0 - smoothstep(0.75, 1.0, u))
		_apply_tornado_contact(a, _field.data.tornado_radius * a.cur_scale, _p2.p2_tornado_damage, 7.5, delta)
		_apply_tornado_contact(b, _field.data.tornado_radius * b.cur_scale, _p2.p2_tornado_damage, 7.5, delta)
		_field.steer_player_wind(a.pos, _active_pull_radius, _active_pull_speed, delta)
		_field.steer_player_wind(b.pos, _active_pull_radius, _active_pull_speed, delta)

	if u >= 1.0:
		for tether: MeshInstance3D in _tethers:
			tether.hide()
		# Hợp thể từng cặp: giữ slot chẵn (0, 2), tắt slot lẻ (1, 3).
		var survivors: Array[int] = []
		for pair_idx: int in MAX_PAIRS:
			var keeper := _slots[_pair_indices[pair_idx * 2]]
			var absorbed := _slots[_pair_indices[pair_idx * 2 + 1]]
			keeper.pos = keeper.merge_target
			absorbed.active = false
			absorbed.tick_timers.clear()
			_hide_slot_body(absorbed)
			survivors.append(_pair_indices[pair_idx * 2])
		_begin_stage_two(survivors)


func _begin_stage_two(survivors: Array[int]) -> void:
	_stage = Stage.STAGE_TWO
	_stage_age = 0.0
	_active_scale_mult = _p2.p2_tornado_tier1_scale * _p2.p2_tornado_tier2_scale_mult
	_active_pull_radius = _p2.p2_tornado_stage2_pull_radius
	_active_pull_speed = _p2.p2_tornado_stage2_pull_speed
	for idx: int in survivors:
		var slot := _slots[idx]
		slot.cur_scale = _active_scale_mult
		slot.drift_angle = _rng.randf_range(0.0, TAU)
		slot.vel_dir = Vector3(cos(slot.drift_angle), 0.0, sin(slot.drift_angle))
		slot.drift_timer = _rng.randf_range(0.5, 0.95)
		_show_slot_body(slot, 1.05, false)


func _step_stage_two(delta: float) -> void:
	for slot: TornadoSlot in _slots:
		if not slot.active:
			continue
		_wander_slot(slot, _p2.p2_tornado_stage2_speed, delta)
		_sync_slot_visuals(slot, 1.0, 1.06, false, delta)
		_apply_tornado_contact(slot, _field.data.tornado_radius * slot.cur_scale, _p2.p2_tornado_damage, 8.2, delta)
		_field.steer_player_wind(slot.pos, _active_pull_radius, _active_pull_speed, delta)

	if _stage_age >= _p2.p2_tornado_stage2_duration:
		_begin_merge_final()


func _begin_merge_final() -> void:
	_stage = Stage.MERGE_FINAL
	_stage_age = 0.0
	var active_ids := _active_slot_indices()
	if active_ids.size() <= 1:
		_begin_stage_apex(active_ids[0] if not active_ids.is_empty() else 0)
		return
	var a := _slots[active_ids[0]]
	var b := _slots[active_ids[1]]
	var mid := (a.pos + b.pos) * 0.5
	mid.y = _field.arena_center.y
	a.merge_start = a.pos
	b.merge_start = b.pos
	a.merge_target = mid
	b.merge_target = mid
	_pair_indices[0] = active_ids[0]
	_pair_indices[1] = active_ids[1]


func _step_merge_final(delta: float) -> void:
	var u := clampf(_stage_age / maxf(_p2.p2_tornado_merge_duration, 0.05), 0.0, 1.0)
	var ease_u := u * u * (3.0 - 2.0 * u)
	var a := _slots[_pair_indices[0]]
	var b := _slots[_pair_indices[1]]
	if a.active and b.active:
		a.pos = a.merge_start.lerp(a.merge_target, ease_u)
		b.pos = b.merge_start.lerp(b.merge_target, ease_u)
		_sync_slot_visuals(a, 1.0, 1.12, false, delta)
		_sync_slot_visuals(b, 1.0, 1.12, false, delta)
		_sync_tether(0, a.pos + Vector3.UP * 1.9, b.pos + Vector3.UP * 1.9, 1.0 - smoothstep(0.75, 1.0, u))
		_apply_tornado_contact(a, _field.data.tornado_radius * a.cur_scale, _p2.p2_tornado_damage, 8.2, delta)
		_apply_tornado_contact(b, _field.data.tornado_radius * b.cur_scale, _p2.p2_tornado_damage, 8.2, delta)
		_field.steer_player_wind(a.pos, _active_pull_radius, _active_pull_speed, delta)
		_field.steer_player_wind(b.pos, _active_pull_radius, _active_pull_speed, delta)

	if u >= 1.0:
		for tether: MeshInstance3D in _tethers:
			tether.hide()
		b.active = false
		b.tick_timers.clear()
		_hide_slot_body(b)
		a.pos = a.merge_target
		_begin_stage_apex(_pair_indices[0])


func _begin_stage_apex(keeper_idx: int) -> void:
	_stage = Stage.STAGE_APEX
	_stage_age = 0.0
	_active_scale_mult = _p2.p2_tornado_tier1_scale * _p2.p2_tornado_tier2_scale_mult * _p2.p2_tornado_tier3_scale_mult
	_active_pull_radius = _p2.p2_tornado_stage3_pull_radius
	_active_pull_speed = _p2.p2_tornado_stage3_pull_speed
	var keeper := _slots[keeper_idx]
	keeper.cur_scale = _active_scale_mult
	_show_slot_body(keeper, 1.18, true)


func _step_stage_apex(delta: float) -> void:
	var keeper: TornadoSlot = null
	for slot: TornadoSlot in _slots:
		if slot.active:
			keeper = slot
			break
	if keeper == null:
		clear()
		return

	var u := clampf(_stage_age / maxf(_p2.p2_tornado_stage3_duration, 0.1), 0.0, 1.0)
	var fade := 1.0 - smoothstep(0.86, 1.0, u)
	# Lốc đỉnh đứng yên tại chỗ hợp nhất cuối cùng nhưng lực hút mạnh hơn để kéo Player trước khi nổ 8 lưỡi gió.
	_sync_slot_visuals(keeper, 1.0, fade * 1.18, true, delta)
	_apply_tornado_contact(keeper, _field.data.tornado_radius * keeper.cur_scale, _p2.p2_tornado_damage, 9.2, delta)
	_field.steer_player_wind(keeper.pos, _active_pull_radius, _active_pull_speed, delta)

	if _stage_age >= _p2.p2_tornado_stage3_duration:
		_erupt_8_wind_blades(keeper.pos, keeper.cur_scale)
		keeper.active = false
		keeper.tick_timers.clear()
		_hide_slot_body(keeper)
		_stage = Stage.BLADE_BURST
		_stage_age = 0.0


func _erupt_8_wind_blades(origin: Vector3, final_scale: float) -> void:
	_diss_origin = origin
	_diss_radius = _field.data.tornado_radius * final_scale
	_diss_age = 0.0
	var rot_0 := _rng.randf_range(0.0, TAU)
	_diss_low.global_position = origin + Vector3.UP * 0.25
	_diss_low.rotation.y = rot_0
	_diss_low.scale = Vector3(_diss_radius, 1.0, _diss_radius)
	_diss_low.show()
	_diss_mid.global_position = origin + Vector3.UP * 1.9
	_diss_mid.rotation.y = rot_0 + 1.1
	_diss_mid.scale = Vector3(_diss_radius * 1.08, 1.0, _diss_radius * 1.08)
	_diss_mid.show()
	_diss_high.global_position = origin + Vector3.UP * 3.9
	_diss_high.rotation.y = rot_0 + 2.2
	_diss_high.scale = Vector3(_diss_radius * 1.16, 1.0, _diss_radius * 1.16)
	_diss_high.show()
	_diss_mat.set_shader_parameter(&"alpha_mult", 1.25)

	var count := mini(maxi(_p2.p2_tornado_blade_count, 4), MAX_BLADES)
	_spawned_blade_count = count
	var b_scale := _p2.p2_tornado_blade_scale
	for i: int in count:
		var ang := (float(i) / float(count)) * TAU
		var dir := Vector3(cos(ang), 0.0, sin(ang)).normalized()
		var wall := _field.probe_forward_wall(origin, dir, 48.0, 1.0)
		var b := _blades[i]
		b.active = true
		b.shattering = false
		b.pos = Vector3(origin.x, _field.arena_center.y + 0.06, origin.z)
		b.dir = dir
		b.speed = _p2.p2_tornado_blade_speed
		b.max_dist = maxf(float(wall.dist), 2.5)
		b.traveled = 0.0
		b.shatter_age = 0.0
		b.hit_ids.clear()
		var yaw := atan2(dir.x, dir.z)
		b.mesh.global_position = b.pos
		b.mesh.rotation.y = yaw
		b.mesh.scale = Vector3(b_scale, 1.0, b_scale)
		b.mesh.show()
		b.wake.global_position = b.pos
		b.wake.rotation.y = yaw
		b.wake.scale = Vector3(b_scale, 1.0, b_scale)
		b.wake.show()
		b.blade_mat.set_shader_parameter(&"alpha_mult", 1.28)
		b.wake_mat.set_shader_parameter(&"alpha_mult", 1.05)


func _step_dissipation(delta: float) -> void:
	_diss_age += delta
	var u := clampf(_diss_age / 0.62, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.2)
	var s := lerpf(_diss_radius, _diss_radius * 2.35, ease_u)
	_diss_low.global_position.y = _diss_origin.y + lerpf(0.25, 0.9, ease_u)
	_diss_low.scale = Vector3(s * 0.95, 1.0 + 0.25 * ease_u, s * 0.95)
	_diss_low.rotation.y += delta * 5.0
	_diss_mid.global_position.y = _diss_origin.y + lerpf(1.9, 3.6, ease_u)
	_diss_mid.scale = Vector3(s * 1.08, 1.0 + 0.30 * ease_u, s * 1.08)
	_diss_mid.rotation.y += delta * 6.5
	_diss_high.global_position.y = _diss_origin.y + lerpf(3.9, 6.2, ease_u)
	_diss_high.scale = Vector3(s * 1.18, 1.0 + 0.35 * ease_u, s * 1.18)
	_diss_high.rotation.y += delta * 8.0
	_diss_mat.set_shader_parameter(&"alpha_mult", (1.0 - smoothstep(0.32, 1.0, u)) * 1.25)
	if u >= 1.0:
		_diss_age = -1.0
		_diss_low.hide()
		_diss_mid.hide()
		_diss_high.hide()


func _step_blades(delta: float) -> void:
	var dmg := _p2.p2_tornado_blade_damage
	var hit_r := 1.45 * _p2.p2_tornado_blade_scale
	for b: RadialBlade in _blades:
		if b.shattering:
			b.shatter_age += delta
			var su := clampf(b.shatter_age / 0.26, 0.0, 1.0)
			var ease_u := 1.0 - pow(1.0 - su, 2.2)
			b.shatter_ring.scale = Vector3.ONE * lerpf(1.2, 3.4, ease_u)
			b.shatter_ring.rotation.y += delta * 6.0
			b.shatter_mat.set_shader_parameter(&"alpha_mult", (1.0 - smoothstep(0.25, 1.0, su)) * 1.22)
			if su >= 1.0:
				b.shattering = false
				b.shatter_ring.hide()
			continue
		if not b.active:
			continue

		var step_dist := b.speed * delta
		b.pos += b.dir * step_dist
		b.traveled += step_dist
		b.mesh.global_position = b.pos
		b.wake.global_position = b.pos
		_field.damage_sphere(b.pos + Vector3.UP * 0.45, hit_r, dmg, 9.5, b.pos - b.dir * 0.5, b.hit_ids)

		if b.traveled >= b.max_dist:
			b.active = false
			b.shattering = true
			b.shatter_age = 0.0
			b.mesh.hide()
			b.wake.hide()
			b.shatter_ring.global_position = b.pos + Vector3.UP * 0.22
			b.shatter_ring.scale = Vector3(1.2, 1.0, 1.2)
			b.shatter_ring.show()


func _wander_slot(slot: TornadoSlot, move_speed: float, delta: float) -> void:
	slot.drift_timer -= delta
	if slot.drift_timer <= 0.0:
		slot.drift_timer = _rng.randf_range(0.55, 1.25)
		slot.drift_angle += _rng.randf_range(-1.35, 1.35)
		slot.vel_dir = Vector3(cos(slot.drift_angle), 0.0, sin(slot.drift_angle)).normalized()

	slot.pos += slot.vel_dir * move_speed * delta
	var margin := _field.data.tornado_radius * slot.cur_scale + 0.9
	var max_r := maxf(_field.wall_radius - margin, 2.5)
	var off := Vector2(slot.pos.x - _field.arena_center.x, slot.pos.z - _field.arena_center.z)
	if off.length() > max_r:
		var n := off.normalized()
		off = n * max_r
		slot.pos.x = _field.arena_center.x + off.x
		slot.pos.z = _field.arena_center.z + off.y
		slot.vel_dir = (slot.vel_dir - Vector3(n.x, 0.0, n.y) * 1.8 * slot.vel_dir.dot(Vector3(n.x, 0.0, n.y))).normalized()
		slot.drift_angle = atan2(slot.vel_dir.z, slot.vel_dir.x)


func _apply_tornado_contact(slot: TornadoSlot, hit_r: float, dmg: int, kb: float, delta: float = 0.0) -> void:
	if delta > 0.0:
		var keys := slot.tick_timers.keys()
		for key: Variant in keys:
			var left := float(slot.tick_timers[key]) - delta
			if left <= 0.0:
				slot.tick_timers.erase(key)
			else:
				slot.tick_timers[key] = left
	var new_hits := slot.tick_timers.duplicate()
	_field.damage_sphere(slot.pos + Vector3.UP * 0.9, hit_r, dmg, kb, slot.pos, new_hits)
	for key: Variant in new_hits:
		if not slot.tick_timers.has(key):
			slot.tick_timers[key] = _p2.p2_tornado_contact_tick


func _sync_slot_visuals(slot: TornadoSlot, rise: float, alpha: float, is_apex: bool, delta: float) -> void:
	var w := _field.data.tornado_radius * slot.cur_scale * (0.85 + 0.15 * rise)
	var h := _field.data.tornado_height * (0.76 + 0.24 * slot.cur_scale) * rise
	slot.funnel.global_position = slot.pos
	slot.funnel.scale = Vector3(w, maxf(h, 0.1), w)
	slot.coils.global_position = slot.pos
	slot.coils.scale = Vector3(w, maxf(h, 0.1), w)
	slot.base_swirl.global_position = slot.pos + Vector3.UP * 0.08
	slot.base_swirl.scale = Vector3(w * 1.42, w * 1.42, 1.0)
	slot.base_swirl.rotation.y += delta * (7.2 if is_apex else 5.5)
	slot.funnel_mat.set_shader_parameter(&"alpha_mult", alpha * 0.78)
	slot.coils_mat.set_shader_parameter(&"alpha_mult", alpha * 1.08)
	slot.base_mat.set_shader_parameter(&"alpha_mult", alpha * 0.98)
	if is_apex:
		slot.apex_shell.global_position = slot.pos
		slot.apex_shell.scale = Vector3(w * 1.24, maxf(h * 1.05, 0.1), w * 1.24)
		slot.apex_shell.show()
		slot.apex_mat.set_shader_parameter(&"alpha_mult", alpha * 0.52)
	else:
		slot.apex_shell.hide()


func _sync_tether(pair_idx: int, a: Vector3, b: Vector3, alpha: float) -> void:
	if pair_idx >= _tethers.size():
		return
	var t := _tethers[pair_idx]
	var diff := b - a
	var dist := diff.length()
	if dist < 0.05 or alpha <= 0.02:
		t.hide()
		return
	t.global_transform = _field.align_along_direction(diff.normalized(), (a + b) * 0.5, Vector3(0.32, dist, 0.32))
	t.show()
	_tether_mats[pair_idx].set_shader_parameter(&"alpha_mult", alpha * 1.25)


func _show_slot_body(slot: TornadoSlot, alpha: float, is_apex: bool) -> void:
	slot.funnel.show()
	slot.coils.show()
	slot.base_swirl.show()
	if is_apex:
		slot.apex_shell.show()
	else:
		slot.apex_shell.hide()
	_sync_slot_visuals(slot, 1.0, alpha, is_apex, 0.0)


func _hide_slot_body(slot: TornadoSlot) -> void:
	slot.funnel.hide()
	slot.coils.hide()
	slot.apex_shell.hide()
	slot.base_swirl.hide()


func _active_slot_indices() -> Array[int]:
	var ids: Array[int] = []
	for i: int in _slots.size():
		if _slots[i].active:
			ids.append(i)
	return ids


func _pick_four_positions(count: int) -> Array[Vector3]:
	var points: Array[Vector3] = []
	var boss_pos := _field.boss.global_position
	var y_floor := _field.arena_center.y
	var r1 := _field.data.tornado_radius * _p2.p2_tornado_tier1_scale
	var max_r := maxf(minf(_field.data.arena_radius, _field.wall_radius - r1 - 0.6), 4.5)

	if _p2.p2_tornado_track_player_feet and is_instance_valid(_field.boss.target):
		var p_pos := (_field.boss.target as Node3D).global_position
		var clamped := _field.clamp_origin_inside_arena(Vector3(p_pos.x, y_floor, p_pos.z), r1 + 0.6)
		points.append(clamped)

	var base_rot := _rng.randf_range(0.0, TAU)
	var attempt := 0
	while points.size() < count and attempt < 48:
		attempt += 1
		var ang := base_rot + float(points.size()) * (TAU / float(count)) + _rng.randf_range(-0.32, 0.32)
		var rad := _rng.randf_range(max_r * 0.35, max_r * 0.88)
		var cand := Vector3(_field.arena_center.x + cos(ang) * rad, y_floor, _field.arena_center.z + sin(ang) * rad)
		if Vector2(cand.x - boss_pos.x, cand.z - boss_pos.z).length() < 3.0:
			continue
		var too_close := false
		for existing: Vector3 in points:
			if existing.distance_to(cand) < 4.5:
				too_close = true
				break
		if not too_close:
			points.append(cand)
	while points.size() < count:
		var ang := base_rot + float(points.size()) * (TAU / float(count))
		points.append(Vector3(_field.arena_center.x + cos(ang) * (max_r * 0.65), y_floor, _field.arena_center.z + sin(ang) * (max_r * 0.65)))
	return points


func _build_tornado_pool() -> void:
	var funnel_mesh := AshwingWindMeshes.build_tornado_funnel_mesh()
	var coils_mesh := AshwingWindMeshes.build_tornado_coils_mesh()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)

	for i: int in MAX_TORNADOES:
		var slot := TornadoSlot.new()
		slot.ring_mat = _make_shader_mat(RING_SHADER, 0.0)
		slot.skirt_mat = _make_shader_mat(RING_SHADER, 1.0)
		slot.funnel_mat = _make_tornado_mat(0.0, 8.8, float(i) * 1.7)
		slot.coils_mat = _make_tornado_mat(1.0, 11.4, float(i) * 1.7)
		slot.apex_mat = _make_tornado_mat(0.0, -7.2, float(i) * 2.1)
		slot.base_mat = _make_tornado_mat(2.0, 12.0, float(i) * 1.7)

		slot.ring = _make_mi("P2TornRing_%d" % i, quad, slot.ring_mat)
		slot.ring.rotation.x = -PI * 0.5
		slot.skirt = _make_mi("P2TornSkirt_%d" % i, funnel_mesh, slot.skirt_mat)
		slot.funnel = _make_mi("P2TornFunnel_%d" % i, funnel_mesh, slot.funnel_mat)
		slot.coils = _make_mi("P2TornCoils_%d" % i, coils_mesh, slot.coils_mat)
		slot.apex_shell = _make_mi("P2TornApexShell_%d" % i, funnel_mesh, slot.apex_mat)
		slot.base_swirl = _make_mi("P2TornBase_%d" % i, quad, slot.base_mat)
		slot.base_swirl.rotation.x = -PI * 0.5
		_slots.append(slot)


func _build_merge_tethers() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 1.0
	cyl.radial_segments = 12
	cyl.cap_top = false
	cyl.cap_bottom = false
	for i: int in MAX_PAIRS:
		var mat := ShaderMaterial.new()
		mat.shader = PROJ_SHADER
		mat.set_shader_parameter(&"mode", 3.0)
		mat.set_shader_parameter(&"color_edge", Color(0.12, 0.88, 0.96))
		mat.set_shader_parameter(&"color_core", Color(0.92, 1.0, 0.99))
		mat.set_shader_parameter(&"spin_speed", 16.0)
		_tether_mats.append(mat)
		_tethers.append(_make_mi("P2MergeTether_%d" % i, cyl, mat))


func _build_dissipation_rings() -> void:
	var ribbon := AshwingWindMeshes.build_wind_ribbon_ring_mesh(4, 2.75, 0.54, 1.24, 0.28)
	_diss_mat = _make_proj_mat(2.0, Color(0.28, 0.95, 0.90), Color(0.94, 1.0, 1.0), 12.5)
	_diss_low = _make_mi("P2TornDissLow", ribbon, _diss_mat)
	_diss_mid = _make_mi("P2TornDissMid", ribbon, _diss_mat)
	_diss_high = _make_mi("P2TornDissHigh", ribbon, _diss_mat)


func _build_blade_pool() -> void:
	var blade_mesh := AshwingWindMeshes.build_rebound_blade_mesh(1.18, 1.15)
	var wake_mesh := AshwingWindMeshes.build_blade_slipstream_wake_mesh(1.32)
	var shatter_ribbon := AshwingWindMeshes.build_wind_ribbon_ring_mesh(3, 2.55, 0.45, 1.15, 0.22)
	for i: int in MAX_BLADES:
		var b := RadialBlade.new()
		b.blade_mat = _make_cone_mat(3.0, Color(0.18, 0.90, 0.98), Color(0.96, 1.0, 1.0))
		b.wake_mat = _make_cone_mat(4.0, Color(0.24, 0.92, 0.95), Color(0.92, 1.0, 0.99))
		b.shatter_mat = _make_proj_mat(2.0, Color(0.32, 0.95, 0.94), Color(1.0, 1.0, 1.0), 11.5)
		b.mesh = _make_mi("P2RadialBlade_%d" % i, blade_mesh, b.blade_mat)
		b.wake = _make_mi("P2RadialBladeWake_%d" % i, wake_mesh, b.wake_mat)
		b.shatter_ring = _make_mi("P2RadialBladeShatter_%d" % i, shatter_ribbon, b.shatter_mat)
		_blades.append(b)


func _make_tornado_mat(mode_val: float, spin: float, seed_val: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TORNADO_SHADER
	mat.set_shader_parameter(&"mode", mode_val)
	mat.set_shader_parameter(&"color_outer", Color(0.14, 0.86, 0.94))
	mat.set_shader_parameter(&"color_core", Color(0.92, 1.0, 0.99))
	mat.set_shader_parameter(&"spin_speed", spin)
	mat.set_shader_parameter(&"phase_seed", seed_val)
	return mat


func _make_shader_mat(shader: Shader, mode_val: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter(&"mode", mode_val)
	mat.set_shader_parameter(&"color_main", Color(0.36, 0.96, 0.98))
	mat.set_shader_parameter(&"color_bright", Color(0.96, 1.0, 1.0))
	return mat


func _make_proj_mat(mode_val: float, edge_col: Color, core_col: Color, spin: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = PROJ_SHADER
	mat.set_shader_parameter(&"mode", mode_val)
	mat.set_shader_parameter(&"color_edge", edge_col)
	mat.set_shader_parameter(&"color_core", core_col)
	mat.set_shader_parameter(&"spin_speed", spin)
	return mat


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
