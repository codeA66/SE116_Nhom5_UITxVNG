class_name AshwingP2PrisonFx
extends Node3D
## Đòn Phase 2 P2-3:
## - Cổng trời màu ribbon Phase 2, bán kính cảnh báo & nổ orb 1.2x.
## - 6 orb ngẫu nhiên sống sót sau khi chạm đất & gây sát thương, lơ lửng chờ hết mưa rồi vây quanh + xoay 1 vòng quanh Player.
## - Dừng bám Player, xếp thành lục giác đều 6 cạnh bằng nhau và nối vách năng lượng (thoát được lúc đang nối; khóa xong chỉ phá bằng E).
## - Rồng luôn roar bất kể trạng thái Player, dựng Magic Circles nhiều tầng độ cao/kích thước -> sau 1.0s phóng cột beam khổng lồ gây 1 máu rồi thu nhỏ tan biến.

signal prison_locked
signal sequence_finished

const CIRCLE_SHADER := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/shaders/ashwing_p2_magic_circle.gdshader")
const BEAM_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_beam.gdshader")
const PROJ_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_projectile.gdshader")
const RING_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_ring.gdshader")
const P2_DATA := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")

const P2_OUTER_COL := Color(0.08, 0.84, 0.92)
const P2_BODY_COL := Color(0.282, 0.949, 0.902)
const P2_CORE_COL := Color(0.92, 1.0, 0.99)

const LAYER_WIND_RECEIVER: int = 128
const LAYER_PLAYER_BLOCKER: int = 256
const MAX_RAIN_ORBS: int = 16
const MAX_ANCHORS: int = 6
const MAGIC_CIRCLE_COUNT: int = 6
const SHARD_COUNT: int = 24
const TRAIL_SAMPLES: int = 10

enum PrisonStage {
	IDLE,
	RAIN,
	HOVER_WAIT,
	ORBIT_APPROACH,
	ORBIT_PLAYER,
	BUILD_LINKS,
	PRISON_LOCKED,
	PILLAR_ACTIVE,
	PILLAR_SHRINK,
}


class RainOrbSlot:
	var active: bool = false
	var becomes_anchor: bool = false
	var age: float = 0.0
	var flight_time: float = 0.9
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
	var ring_mat: ShaderMaterial
	var skirt_mat: ShaderMaterial
	var burst_mat: ShaderMaterial
	var splash_mat: ShaderMaterial


class HexAnchorSlot:
	var active: bool = false
	var bob_phase: float = 0.0
	var base_pos: Vector3 = Vector3.ZERO
	var approach_start: Vector3 = Vector3.ZERO
	var pos: Vector3 = Vector3.ZERO
	var pts := PackedVector3Array()
	var orb: MeshInstance3D
	var shell: MeshInstance3D
	var floor_ring: MeshInstance3D
	var pillar: MeshInstance3D
	var trail: MeshInstance3D
	var trail_mesh: ImmediateMesh


class HexEdgeSlot:
	var broken: bool = false
	var blocker: StaticBody3D
	var blocker_shape: CollisionShape3D
	var receiver: WindReceiverComponent
	var receiver_shape: CollisionShape3D
	var curtain: MeshInstance3D
	var curtain_mat: ShaderMaterial
	var rail_top: MeshInstance3D
	var rail_bot: MeshInstance3D
	var shatter_age: float = -1.0
	var shatter_pos: Vector3 = Vector3.ZERO
	var shatter_ring: MeshInstance3D
	var shatter_mat: ShaderMaterial


class MagicCircleSlot:
	var base_y: float = 0.2
	var radius_scale: float = 1.0
	var mesh: MeshInstance3D
	var mat: ShaderMaterial


class WindShardSlot:
	var start_pos: Vector3 = Vector3.ZERO
	var vel: Vector3 = Vector3.ZERO
	var mesh: MeshInstance3D


var _field: AshwingWindField
var _p2: P2_DATA
var _rng := RandomNumberGenerator.new()

var _stage: PrisonStage = PrisonStage.IDLE
var _stage_age: float = 0.0
var _spin_t: float = 0.0

var _portal_open: bool = false
var _volley_active: bool = false
var _portal_alpha: float = 0.0
var _rain_elapsed: float = 0.0
var _next_shot_at: float = 0.0
var _shot_count: int = 0
var _anchor_target_count: int = MAX_ANCHORS
var _selected_shots: Array[int] = []
var _sector_bag: Array[int] = []
var _last_land: Vector3 = Vector3.INF
var _anchor_pos: Vector3 = Vector3.ZERO

var _portal_mesh: MeshInstance3D
var _portal_outer: MeshInstance3D
var _portal_collar: MeshInstance3D
var _portal_mat: ShaderMaterial
var _portal_outer_mat: ShaderMaterial
var _portal_collar_mat: ShaderMaterial

var _rain_orbs: Array[RainOrbSlot] = []
var _anchors: Array[HexAnchorSlot] = []
var _edges: Array[HexEdgeSlot] = []
var _magic_circles: Array[MagicCircleSlot] = []
var _shards: Array[WindShardSlot] = []

var _orbit_center: Vector3 = Vector3.ZERO
var _orbit_base_angle: float = 0.0
var _orbit_spin_angle: float = 0.0
var _hex_center: Vector3 = Vector3.ZERO
var _hex_verts: Array[Vector3] = []
var _broken_edges: int = 0

var _pillar_outer: MeshInstance3D
var _pillar_core: MeshInstance3D
var _pillar_helix: MeshInstance3D
var _pillar_base_ring: MeshInstance3D
var _pillar_outer_mat: ShaderMaterial
var _pillar_core_mat: ShaderMaterial
var _pillar_helix_mat: ShaderMaterial
var _pillar_base_mat: ShaderMaterial
var _pillar_cur_radius: float = 0.0
var _pillar_hit_done: bool = false
var _rail_mat: ShaderMaterial
var _shard_mat: ShaderMaterial


func setup(wind_field: AshwingWindField, phase2_data: P2_DATA) -> void:
	_field = wind_field
	_p2 = phase2_data
	top_level = true
	global_transform = Transform3D.IDENTITY
	_rng.randomize()
	_hex_verts.resize(MAX_ANCHORS)
	_build_portal_meshes()
	_build_rain_pool()
	_build_anchor_pool()
	_build_hex_edges()
	_build_magic_circles()
	_build_pillar_and_shards()
	set_physics_process(false)


func open_portal(phase2_data: P2_DATA = null) -> void:
	if phase2_data != null:
		_p2 = phase2_data
	clear()
	if not is_instance_valid(_field) or not is_instance_valid(_field.boss) or _p2 == null:
		return
	_field.ensure_arena_bounds()
	_portal_open = true
	_stage = PrisonStage.RAIN
	_stage_age = 0.0
	_anchor_pos = _current_portal_pos()
	_sync_portal_visuals()
	_portal_mesh.show()
	_portal_outer.show()
	_portal_collar.show()
	if is_instance_valid(_field.boss):
		_field.boss.play_sfx_at(&"portal_open", _anchor_pos)
	set_physics_process(true)


func begin_volley(phase2_data: P2_DATA = null) -> void:
	if phase2_data != null:
		_p2 = phase2_data
	if not is_instance_valid(_field) or not is_instance_valid(_field.boss) or _p2 == null:
		return
	if not _portal_open:
		open_portal()
	_volley_active = true
	_stage = PrisonStage.RAIN
	_rain_elapsed = 0.0
	_next_shot_at = 0.0
	_shot_count = 0
	_anchor_target_count = clampi(_p2.p2_prison_orb_count, 3, MAX_ANCHORS)
	_pick_selected_anchor_shots()
	_refill_sectors()
	set_physics_process(true)


func clear() -> void:
	if is_instance_valid(_field) and is_instance_valid(_field.boss):
		_field.boss.stop_sfx(&"p2_hex_orbit_lock")
		_field.boss.stop_sfx(&"p2_sky_pillar_charge")
	_stage = PrisonStage.IDLE
	_stage_age = 0.0
	_portal_open = false
	_volley_active = false
	_portal_alpha = 0.0
	_rain_elapsed = 0.0
	_shot_count = 0
	_broken_edges = 0
	_pillar_cur_radius = 0.0
	_pillar_hit_done = false
	if _portal_mesh != null:
		_portal_mesh.hide()
		_portal_outer.hide()
		_portal_collar.hide()
	for slot: RainOrbSlot in _rain_orbs:
		slot.active = false
		slot.becomes_anchor = false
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
	for a: HexAnchorSlot in _anchors:
		a.active = false
		a.orb.hide()
		a.shell.hide()
		a.floor_ring.hide()
		a.pillar.hide()
		a.trail.hide()
	for e: HexEdgeSlot in _edges:
		e.broken = false
		e.shatter_age = -1.0
		e.blocker_shape.disabled = true
		e.receiver.enabled = false
		e.receiver_shape.disabled = true
		e.curtain.hide()
		e.rail_top.hide()
		e.rail_bot.hide()
		e.shatter_ring.hide()
	for mc: MagicCircleSlot in _magic_circles:
		mc.mesh.hide()
	for sh: WindShardSlot in _shards:
		sh.mesh.hide()
	if _pillar_outer != null:
		_pillar_outer.hide()
		_pillar_core.hide()
		_pillar_helix.hide()
		_pillar_base_ring.hide()
	set_physics_process(false)


func get_stage() -> int:
	return int(_stage)


func is_busy() -> bool:
	return _stage != PrisonStage.IDLE


func get_active_blast_radius() -> float:
	if _field == null or _field.data == null or _p2 == null:
		return 0.0
	return _field.data.portal_orb_blast_radius * _p2.p2_portal_radius_mult


func hovering_anchor_count() -> int:
	var n := 0
	for a: HexAnchorSlot in _anchors:
		if a.active:
			n += 1
	return n


func get_hex_center() -> Vector3:
	if _stage == PrisonStage.ORBIT_APPROACH or _stage == PrisonStage.ORBIT_PLAYER:
		return _orbit_center
	return _hex_center


func get_hex_vertices() -> Array[Vector3]:
	return _hex_verts.duplicate()


func is_edge_broken(idx: int) -> bool:
	if idx < 0 or idx >= _edges.size():
		return false
	return _edges[idx].broken


func broken_edge_count() -> int:
	return _broken_edges


func active_collider_count() -> int:
	var n := 0
	for e: HexEdgeSlot in _edges:
		if not e.blocker_shape.disabled:
			n += 1
	return n


func active_magic_circle_count() -> int:
	var n := 0
	for mc: MagicCircleSlot in _magic_circles:
		if mc.mesh.visible:
			n += 1
	return n


func get_pillar_current_radius() -> float:
	return _pillar_cur_radius


func has_pillar_hit_player() -> bool:
	return _pillar_hit_done


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_field) or not is_instance_valid(_field.boss) or _p2 == null:
		clear()
		return

	_spin_t += delta
	_stage_age += delta
	_step_portal_visuals(delta)

	var cam := get_viewport().get_camera_3d()
	var eye_pos := cam.global_position if cam != null else _field.arena_center + Vector3(0.0, 16.0, 14.0)

	if _volley_active:
		_rain_elapsed += delta
		while _rain_elapsed >= _next_shot_at and _rain_elapsed <= _p2.p2_portal_rain_duration:
			_spawn_rain_orb()
			_next_shot_at += maxf(_p2.p2_portal_orb_interval, 0.05)
		if _rain_elapsed >= _p2.p2_portal_rain_duration:
			_volley_active = false
			_portal_open = false
			if is_instance_valid(_field.boss):
				_field.boss.play_sfx_at(&"portal_close", _anchor_pos)
			_ensure_missing_anchors_promoted()
			if _stage == PrisonStage.RAIN:
				_stage = PrisonStage.HOVER_WAIT
				_stage_age = 0.0

	for slot: RainOrbSlot in _rain_orbs:
		if slot.active:
			_step_rain_orb(slot, delta, eye_pos)
		elif slot.burst_age >= 0.0:
			_step_rain_burst(slot, delta)

	for e: HexEdgeSlot in _edges:
		if e.shatter_age >= 0.0:
			_step_edge_shatter(e, delta)

	match _stage:
		PrisonStage.RAIN, PrisonStage.HOVER_WAIT:
			_step_hover_anchors(delta)
			if not _volley_active and hovering_anchor_count() >= _anchor_target_count and _active_anchor_in_flight_count() == 0:
				_begin_orbit_approach()
		PrisonStage.ORBIT_APPROACH:
			_step_orbit_approach(delta, eye_pos)
		PrisonStage.ORBIT_PLAYER:
			_step_orbit_player(delta, eye_pos)
		PrisonStage.BUILD_LINKS:
			_step_build_links(delta)
		PrisonStage.PRISON_LOCKED:
			_step_prison_locked(delta)
		PrisonStage.PILLAR_ACTIVE:
			_step_pillar_active(delta)
		PrisonStage.PILLAR_SHRINK:
			_step_pillar_shrink(delta)


func _step_portal_visuals(delta: float) -> void:
	if _portal_open:
		_sync_portal_visuals()
	var target_alpha := 1.0 if _portal_open else 0.0
	_portal_alpha = move_toward(_portal_alpha, target_alpha, delta * 3.6)
	var show_portal := _portal_alpha > 0.01
	_portal_mesh.visible = show_portal
	_portal_outer.visible = show_portal
	_portal_collar.visible = show_portal
	if show_portal:
		_portal_mat.set_shader_parameter(&"alpha_mult", _portal_alpha * 1.15)
		_portal_outer_mat.set_shader_parameter(&"alpha_mult", _portal_alpha * 0.95)
		_portal_collar_mat.set_shader_parameter(&"alpha_mult", _portal_alpha * 0.90)


func _sync_portal_visuals() -> void:
	var r := _field.data.portal_radius * 1.12
	_portal_mesh.global_position = _anchor_pos
	_portal_mesh.scale = Vector3(r, r, 1.0)
	_portal_outer.global_position = _anchor_pos + Vector3.UP * 0.04
	_portal_outer.rotation.z = _spin_t * 2.1
	_portal_outer.scale = Vector3(r * 1.48, r * 1.48, 1.0)
	_portal_collar.global_position = _anchor_pos + Vector3.UP * 0.35
	_portal_collar.rotation.y = -_spin_t * 2.6
	_portal_collar.scale = Vector3(r * 1.12, 1.15, r * 1.12)


func _current_portal_pos() -> Vector3:
	var boss_pos := _field.boss.global_position
	return Vector3(boss_pos.x, _field.arena_center.y + _field.data.portal_height, boss_pos.z)


func _pick_selected_anchor_shots() -> void:
	_selected_shots.clear()
	var total_est := maxi(int(floor(_p2.p2_portal_rain_duration / maxf(_p2.p2_portal_orb_interval, 0.05))) + 1, _anchor_target_count)
	var pool: Array[int] = []
	for idx: int in total_est:
		pool.append(idx)
	for i: int in range(pool.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	for k: int in mini(_anchor_target_count, pool.size()):
		_selected_shots.append(pool[k])


func _spawn_rain_orb() -> void:
	var slot := _acquire_rain_slot()
	if slot == null:
		return
	var landing := _pick_landing_point()
	var jitter := Vector3(_rng.randf_range(-0.9, 0.9), 0.0, _rng.randf_range(-0.9, 0.9))
	slot.start_pos = _anchor_pos + jitter
	slot.end_pos = landing
	slot.age = 0.0
	slot.flight_time = maxf(_p2.p2_portal_orb_flight_time, 0.20)
	slot.burst_age = -1.0
	slot.becomes_anchor = (_shot_count in _selected_shots) and (hovering_anchor_count() + _active_anchor_in_flight_count() < _anchor_target_count)
	slot.active = true

	var rad := get_active_blast_radius()
	slot.ring.global_position = landing + Vector3.UP * 0.06
	slot.ring.scale = Vector3(rad, rad, 1.0)
	slot.ring.show()
	slot.skirt.global_position = landing + Vector3.UP * 0.38
	slot.skirt.scale = Vector3(rad, 1.15, rad)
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
	_shot_count += 1


func _step_rain_orb(slot: RainOrbSlot, delta: float, eye_pos: Vector3) -> void:
	slot.age += delta
	var arc_h := _field.data.portal_orb_arc_height
	var u := clampf(slot.age / slot.flight_time, 0.0, 1.0)
	var pos := _parabolic_point(slot.start_pos, slot.end_pos, arc_h, u)
	slot.orb.global_position = pos
	slot.shell.global_position = pos
	slot.shell.rotation = Vector3(_spin_t * 7.0, _spin_t * 10.0, 0.0)

	var u_tail := maxf(0.0, u - 0.34)
	for i: int in TRAIL_SAMPLES:
		var uu := lerpf(u_tail, u, float(i) / float(TRAIL_SAMPLES - 1))
		slot.pts[i] = _parabolic_point(slot.start_pos, slot.end_pos, arc_h, uu)
	_rebuild_curved_trail(slot.trail_mesh, slot.pts, eye_pos, 0.42)
	slot.ring_mat.set_shader_parameter(&"progress", u)
	slot.skirt_mat.set_shader_parameter(&"progress", u)

	if u >= 1.0:
		_detonate_rain_orb(slot)


func _detonate_rain_orb(slot: RainOrbSlot) -> void:
	slot.active = false
	slot.burst_age = 0.0
	slot.orb.hide()
	slot.shell.hide()
	slot.trail.hide()
	slot.ring.hide()
	slot.skirt.hide()

	var rot_0 := _rng.randf_range(0.0, TAU)
	slot.burst_ring.global_position = slot.end_pos + Vector3.UP * 0.06
	slot.burst_ring.scale = Vector3(0.6, 0.6, 1.0)
	slot.burst_ring.show()
	slot.burst_low.global_position = slot.end_pos + Vector3.UP * 0.08
	slot.burst_low.rotation.y = rot_0
	slot.burst_low.scale = Vector3(0.65, 1.0, 0.65)
	slot.burst_low.show()
	slot.burst_mid.global_position = slot.end_pos + Vector3.UP * 0.28
	slot.burst_mid.rotation.y = rot_0 + 1.05
	slot.burst_mid.scale = Vector3(0.50, 1.0, 0.50)
	slot.burst_mid.show()
	slot.burst_high.global_position = slot.end_pos + Vector3.UP * 0.54
	slot.burst_high.rotation.y = rot_0 + 2.10
	slot.burst_high.scale = Vector3(0.40, 1.0, 0.40)
	slot.burst_high.show()

	var blast_r := get_active_blast_radius()
	_field.damage_sphere(slot.end_pos + Vector3.UP * 0.7, blast_r, _p2.p2_portal_orb_damage, _field.data.portal_orb_knockback, slot.end_pos)
	if is_instance_valid(_field.boss):
		_field.boss.play_sfx_at(&"orb_drop_blast", slot.end_pos, 0.0, 0.0, 0.14)

	if slot.becomes_anchor and hovering_anchor_count() < _anchor_target_count:
		slot.becomes_anchor = false
		_activate_hover_anchor(slot.end_pos)


func _step_rain_burst(slot: RainOrbSlot, delta: float) -> void:
	slot.burst_age += delta
	var u := clampf(slot.burst_age / 0.44, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.2)
	var blast_r := get_active_blast_radius()
	var s_ring := lerpf(0.6, blast_r * 1.32, ease_u)
	slot.burst_ring.scale = Vector3(s_ring, s_ring, 1.0)
	var s_low := lerpf(0.65, blast_r * 1.32, ease_u)
	slot.burst_low.scale = Vector3(s_low, 1.0 + 0.16 * ease_u, s_low)
	slot.burst_low.rotation.y += delta * 4.5
	var s_mid := lerpf(0.50, blast_r * 1.10, ease_u)
	slot.burst_mid.global_position.y = slot.end_pos.y + lerpf(0.28, 0.94, ease_u)
	slot.burst_mid.scale = Vector3(s_mid, 1.0 + 0.25 * ease_u, s_mid)
	slot.burst_mid.rotation.y += delta * 5.8
	var s_high := lerpf(0.40, blast_r * 0.88, ease_u)
	slot.burst_high.global_position.y = slot.end_pos.y + lerpf(0.54, 1.58, ease_u)
	slot.burst_high.scale = Vector3(s_high, 1.0 + 0.35 * ease_u, s_high)
	slot.burst_high.rotation.y += delta * 7.2
	var fade := 1.0 - smoothstep(0.34, 1.0, u)
	slot.burst_mat.set_shader_parameter(&"alpha_mult", fade * 1.05)
	slot.splash_mat.set_shader_parameter(&"alpha_mult", fade * 1.28)
	if u >= 1.0:
		slot.burst_age = -1.0
		slot.burst_ring.hide()
		slot.burst_low.hide()
		slot.burst_mid.hide()
		slot.burst_high.hide()


func _ensure_missing_anchors_promoted() -> void:
	var missing := _anchor_target_count - (hovering_anchor_count() + _active_anchor_in_flight_count())
	if missing <= 0:
		return
	for slot: RainOrbSlot in _rain_orbs:
		if slot.active and not slot.becomes_anchor and missing > 0:
			slot.becomes_anchor = true
			missing -= 1
	while hovering_anchor_count() + _active_anchor_in_flight_count() < _anchor_target_count:
		_activate_hover_anchor(_pick_landing_point())


func _active_anchor_in_flight_count() -> int:
	var n := 0
	for slot: RainOrbSlot in _rain_orbs:
		if slot.active and slot.becomes_anchor:
			n += 1
	return n


func _activate_hover_anchor(land_pos: Vector3) -> void:
	for i: int in MAX_ANCHORS:
		var a := _anchors[i]
		if a.active:
			continue
		a.active = true
		a.bob_phase = float(i) * 1.05
		a.base_pos = Vector3(land_pos.x, _field.arena_center.y + 1.05, land_pos.z)
		a.pos = a.base_pos
		a.approach_start = a.base_pos
		for k: int in TRAIL_SAMPLES:
			a.pts[k] = a.pos
		a.orb.global_position = a.pos
		a.orb.scale = Vector3.ONE * 0.52
		a.orb.show()
		a.shell.global_position = a.pos
		a.shell.scale = Vector3.ONE * 0.62
		a.shell.show()
		a.floor_ring.global_position = Vector3(land_pos.x, _field.arena_center.y + 0.08, land_pos.z)
		a.floor_ring.scale = Vector3(1.15, 1.15, 1.0)
		a.floor_ring.show()
		a.pillar.hide()
		a.trail.hide()
		return


func _step_hover_anchors(_delta: float) -> void:
	var floor_y := _field.arena_center.y
	for a: HexAnchorSlot in _anchors:
		if not a.active:
			continue
		a.pos = Vector3(a.base_pos.x, floor_y + 1.05 + 0.24 * sin(_spin_t * 3.8 + a.bob_phase), a.base_pos.z)
		a.orb.global_position = a.pos
		a.shell.global_position = a.pos
		a.shell.rotation = Vector3(_spin_t * 5.0, _spin_t * 7.5 + a.bob_phase, 0.0)


func _begin_orbit_approach() -> void:
	_stage = PrisonStage.ORBIT_APPROACH
	_stage_age = 0.0
	_orbit_base_angle = _rng.randf_range(0.0, TAU)
	_orbit_spin_angle = 0.0
	_orbit_center = _current_player_orbit_center()
	if is_instance_valid(_field.boss):
		_field.boss.play_sfx_at(&"p2_hex_orbit_lock", _orbit_center)
	for i: int in _anchor_target_count:
		var a := _anchors[i]
		a.approach_start = a.pos
		a.floor_ring.hide()
		for k: int in TRAIL_SAMPLES:
			a.pts[k] = a.pos
		a.trail_mesh.clear_surfaces()
		a.trail.show()


func _step_orbit_approach(_delta: float, eye_pos: Vector3) -> void:
	_orbit_center = _current_player_orbit_center()
	var dur := maxf(_p2.p2_prison_approach_duration, 0.05)
	var u := clampf(_stage_age / dur, 0.0, 1.0)
	var ease_u := u * u * (3.0 - 2.0 * u)
	var r := _p2.p2_prison_orbit_radius
	var floor_y := _field.arena_center.y

	for i: int in _anchor_target_count:
		var a := _anchors[i]
		var ang := _orbit_base_angle + float(i) * (TAU / float(_anchor_target_count))
		var dst := Vector3(_orbit_center.x + cos(ang) * r, floor_y + 1.05, _orbit_center.z + sin(ang) * r)
		a.pos = a.approach_start.lerp(dst, ease_u) + Vector3.UP * (1.25 * sin(ease_u * PI))
		a.orb.global_position = a.pos
		a.shell.global_position = a.pos
		a.shell.rotation = Vector3(_spin_t * 6.0, _spin_t * 9.0, 0.0)
		_push_trail_sample(a, eye_pos)

	if u >= 1.0:
		_stage = PrisonStage.ORBIT_PLAYER
		_stage_age = 0.0


func _step_orbit_player(_delta: float, eye_pos: Vector3) -> void:
	_orbit_center = _current_player_orbit_center()
	var dur := maxf(_p2.p2_prison_orbit_duration, 0.10)
	var u := clampf(_stage_age / dur, 0.0, 1.0)
	# Xoay đủ đúng 1 vòng tròn (TAU) bám theo vị trí Player trước khi ngừng bám và dựng lục giác.
	_orbit_spin_angle = u * TAU
	var r := _p2.p2_prison_orbit_radius
	var floor_y := _field.arena_center.y

	for i: int in _anchor_target_count:
		var a := _anchors[i]
		var ang := _orbit_base_angle + _orbit_spin_angle + float(i) * (TAU / float(_anchor_target_count))
		a.pos = Vector3(_orbit_center.x + cos(ang) * r, floor_y + 1.05 + 0.14 * sin(_spin_t * 4.5 + float(i)), _orbit_center.z + sin(ang) * r)
		a.orb.global_position = a.pos
		a.shell.global_position = a.pos
		a.shell.rotation = Vector3(_spin_t * 7.2, _spin_t * 10.5, 0.0)
		_push_trail_sample(a, eye_pos)

	if u >= 1.0:
		_begin_build_links()


func _begin_build_links() -> void:
	_stage = PrisonStage.BUILD_LINKS
	_stage_age = 0.0
	_broken_edges = 0
	var hex_r := _p2.p2_prison_hex_radius
	# Dừng fix theo Player; kẹp nhẹ tâm lục giác để không vượt ra ngoài tường đá.
	_hex_center = _field.clamp_to_arena(_orbit_center, hex_r * 0.42)
	var floor_y := _field.arena_center.y
	var end_base_ang := _orbit_base_angle + _orbit_spin_angle

	for i: int in MAX_ANCHORS:
		var ang := end_base_ang + float(i) * (TAU / float(MAX_ANCHORS))
		var v := Vector3(_hex_center.x + cos(ang) * hex_r, floor_y + 1.05, _hex_center.z + sin(ang) * hex_r)
		_hex_verts[i] = v
		var a := _anchors[i]
		a.approach_start = a.pos if i < _anchor_target_count else v
		a.active = true
		a.base_pos = v
		a.pos = a.approach_start
		a.orb.global_position = a.pos
		a.orb.show()
		a.shell.global_position = a.pos
		a.shell.show()
		a.trail.hide()
		a.pillar.global_position = Vector3(a.pos.x, floor_y + 1.15, a.pos.z)
		a.pillar.scale = Vector3(0.14, 2.30, 0.14)
		a.pillar.show()

	for i: int in MAX_ANCHORS:
		var e := _edges[i]
		e.broken = false
		e.shatter_age = -1.0
		e.blocker_shape.disabled = true
		e.receiver.enabled = false
		e.receiver_shape.disabled = true
		var va := _hex_verts[i]
		var vb := _hex_verts[(i + 1) % MAX_ANCHORS]
		var mid := (va + vb) * 0.5
		var edge_vec := Vector3(vb.x - va.x, 0.0, vb.z - va.z)
		var edge_len := maxf(edge_vec.length(), 0.2)
		var edge_dir := edge_vec / edge_len
		var outward := Vector3(mid.x - _hex_center.x, 0.0, mid.z - _hex_center.z).normalized()
		if outward.is_zero_approx():
			outward = Vector3.FORWARD
		var edge_yaw := atan2(edge_dir.x, edge_dir.z)

		# Mặt phẳng rào năng lượng + 2 thanh viền trên/dưới nối thẳng hai đỉnh kề nhau.
		e.curtain.global_position = Vector3(mid.x, floor_y + 1.15, mid.z)
		e.curtain.rotation = Vector3(0.0, edge_yaw + PI * 0.5, 0.0)
		e.curtain.scale = Vector3(edge_len, 2.25, 1.0)
		e.curtain.show()
		e.curtain_mat.set_shader_parameter(&"progress", 0.02)
		e.curtain_mat.set_shader_parameter(&"alpha_mult", 1.10)

		e.rail_top.global_transform = _field.align_along_direction(edge_dir, Vector3(mid.x, floor_y + 2.20, mid.z), Vector3(0.10, edge_len, 0.10))
		e.rail_bot.global_transform = _field.align_along_direction(edge_dir, Vector3(mid.x, floor_y + 0.18, mid.z), Vector3(0.10, edge_len, 0.10))
		e.rail_top.hide()
		e.rail_bot.hide()
		_rail_mat.set_shader_parameter(&"alpha_mult", 1.25)

		var wall_basis := Basis(edge_dir, Vector3.UP, outward).orthonormalized()
		e.blocker.global_transform = Transform3D(wall_basis, Vector3(mid.x, floor_y + 3.0, mid.z))
		(e.blocker_shape.shape as BoxShape3D).size = Vector3(edge_len + 0.48, 6.0, 0.72)
		e.receiver.global_transform = Transform3D(wall_basis, Vector3(mid.x, floor_y + 1.1, mid.z))
		(e.receiver_shape.shape as BoxShape3D).size = Vector3(edge_len * 0.96, 2.4, 1.15)


func _step_build_links(_delta: float) -> void:
	var dur := maxf(_p2.p2_prison_link_build_duration, 0.05)
	var u := clampf(_stage_age / dur, 0.0, 1.0)
	var arrival := smoothstep(0.0, 0.36, u)
	var links := smoothstep(0.36, 1.0, u)
	for i: int in MAX_ANCHORS:
		var a := _anchors[i]
		a.pos = a.approach_start.lerp(_hex_verts[i], arrival)
		a.orb.global_position = a.pos
		a.shell.global_position = a.pos
		a.shell.rotation = Vector3(_spin_t * 7.0, _spin_t * 9.5, 0.0)
		a.pillar.global_position = Vector3(a.pos.x, _field.arena_center.y + 1.15, a.pos.z)
		var e := _edges[i]
		e.curtain.visible = links > 0.0
		e.curtain_mat.set_shader_parameter(&"progress", links)
		e.rail_top.visible = links > 0.0
		e.rail_bot.visible = e.rail_top.visible
		e.rail_top.scale.y = maxf(_hex_verts[i].distance_to(_hex_verts[(i + 1) % MAX_ANCHORS]) * links, 0.05)
		e.rail_bot.scale.y = e.rail_top.scale.y

	if u >= 1.0:
		_lock_hex_prison()


func _lock_hex_prison() -> void:
	_stage = PrisonStage.PRISON_LOCKED
	_stage_age = 0.0
	_pillar_cur_radius = 0.0
	_pillar_hit_done = false

	for e: HexEdgeSlot in _edges:
		e.curtain_mat.set_shader_parameter(&"progress", 1.0)
		e.blocker_shape.disabled = false
		e.receiver.enabled = true
		e.receiver_shape.disabled = false

	# Triệu hồi các vòng Magic Circle nhiều kích thước ở các tầng độ cao đa dạng trong lồng giam.
	var hex_r := _p2.p2_prison_hex_radius
	var floor_y := _field.arena_center.y
	for i: int in MAGIC_CIRCLE_COUNT:
		var mc := _magic_circles[i]
		var r_world := hex_r * mc.radius_scale
		mc.mesh.global_position = Vector3(_hex_center.x, floor_y + mc.base_y, _hex_center.z)
		mc.mesh.scale = Vector3(r_world, r_world, 1.0)
		mc.mat.set_shader_parameter(&"alpha_mult", 0.0)
		mc.mesh.show()

	if is_instance_valid(_field.boss):
		_field.boss.stop_sfx(&"p2_hex_orbit_lock")
		_field.boss.play_sfx_at(&"p2_sky_pillar_charge", _hex_center)
	prison_locked.emit()


func _step_prison_locked(_delta: float) -> void:
	var delay := maxf(_p2.p2_prison_pillar_delay, 0.10)
	var fade_in := clampf(_stage_age / minf(0.28, delay * 0.5), 0.0, 1.0)
	for i: int in MAGIC_CIRCLE_COUNT:
		var mc := _magic_circles[i]
		mc.mat.set_shader_parameter(&"alpha_mult", fade_in * (1.28 - float(i) * 0.06))

	var pilot_lead := clampf(_p2.p2_prison_pillar_pilot_lead, 0.05, delay * 0.7)
	var pilot_start := delay - pilot_lead
	if _stage_age >= pilot_start:
		# Tia beam dọc mảnh xuất hiện tại tâm các Magic Circle trước khi bùng thành cột khổng lồ.
		_pillar_cur_radius = 0.16
		var h := _p2.p2_prison_pillar_height
		var center_y := _field.arena_center.y + h * 0.5
		_pillar_core.global_position = Vector3(_hex_center.x, center_y, _hex_center.z)
		_pillar_core.scale = Vector3(_pillar_cur_radius, h, _pillar_cur_radius)
		_pillar_core_mat.set_shader_parameter(&"alpha_mult", 1.35)
		_pillar_core.show()

	if _stage_age >= delay:
		_activate_giant_pillar()


func _activate_giant_pillar() -> void:
	_stage = PrisonStage.PILLAR_ACTIVE
	_stage_age = 0.0
	_pillar_cur_radius = _p2.p2_prison_pillar_radius
	var h := _p2.p2_prison_pillar_height
	var center_y := _field.arena_center.y + h * 0.5
	var center_3d := Vector3(_hex_center.x, center_y, _hex_center.z)
	var vis_r := _pillar_cur_radius * 0.30

	_pillar_outer.global_position = center_3d
	_pillar_outer.scale = Vector3(vis_r * 1.28, h, vis_r * 1.28)
	_pillar_outer_mat.set_shader_parameter(&"alpha_mult", 0.48)
	_pillar_outer.show()

	_pillar_core.global_position = center_3d
	_pillar_core.scale = Vector3(vis_r * 0.62, h, vis_r * 0.62)
	_pillar_core_mat.set_shader_parameter(&"alpha_mult", 1.05)
	_pillar_core.show()

	_pillar_helix.global_position = center_3d
	_pillar_helix.scale = Vector3(vis_r * 1.42, h, vis_r * 1.42)
	_pillar_helix_mat.set_shader_parameter(&"alpha_mult", 0.95)
	_pillar_helix.show()

	_pillar_base_ring.global_position = Vector3(_hex_center.x, _field.arena_center.y + 0.14, _hex_center.z)
	_pillar_base_ring.scale = Vector3(_pillar_cur_radius * 1.20, _pillar_cur_radius * 1.20, 1.0)
	_pillar_base_mat.set_shader_parameter(&"alpha_mult", 1.15)
	_pillar_base_ring.show()

	ScreenShake.add_trauma_at(0.75, _hex_center, 14.0, 34.0)
	if is_instance_valid(_field.boss):
		_field.boss.stop_sfx(&"p2_sky_pillar_charge")
		_field.boss.play_sfx_at(&"p2_sky_pillar_blast", _hex_center)
	_try_deal_pillar_damage()


func _step_pillar_active(delta: float) -> void:
	_pillar_helix.rotation.y += delta * 10.5
	var pulse := 1.0 + 0.04 * sin(_spin_t * 32.0)
	_pillar_cur_radius = _p2.p2_prison_pillar_radius * pulse
	var h := _p2.p2_prison_pillar_height
	var vis_r := _pillar_cur_radius * 0.30
	_pillar_outer.scale = Vector3(vis_r * 1.28, h, vis_r * 1.28)
	_pillar_core.scale = Vector3(vis_r * 0.62, h, vis_r * 0.62)
	_pillar_helix.scale = Vector3(vis_r * 1.42, h, vis_r * 1.42)
	_try_deal_pillar_damage()

	if _stage_age >= maxf(_p2.p2_prison_pillar_active_duration, 0.10):
		_begin_pillar_shrink()


func _try_deal_pillar_damage() -> void:
	if _pillar_hit_done or not is_instance_valid(_field.boss.target):
		return
	var p := _field.boss.target as Node3D
	if p == null:
		return
	var flat_dist := Vector2(p.global_position.x - _hex_center.x, p.global_position.z - _hex_center.z).length()
	if flat_dist > _p2.p2_prison_pillar_radius:
		return
	var hb := p.get_node_or_null("HurtboxComponent") as HurtboxComponent
	if hb == null or not hb.is_alive():
		return
	if _field.deal_wind_damage(hb, _p2.p2_prison_pillar_damage, _hex_center, 11.0, p.global_position):
		_pillar_hit_done = true


func _begin_pillar_shrink() -> void:
	_stage = PrisonStage.PILLAR_SHRINK
	_stage_age = 0.0
	if is_instance_valid(_field.boss):
		_field.boss.play_sfx_at(&"portal_close", _hex_center, -1.5)
	for e: HexEdgeSlot in _edges:
		e.blocker_shape.disabled = true
		e.receiver.enabled = false
		e.receiver_shape.disabled = true

	var floor_y := _field.arena_center.y
	var hex_r := _p2.p2_prison_hex_radius
	for i: int in SHARD_COUNT:
		var sh := _shards[i]
		var ang := (float(i) / float(SHARD_COUNT)) * TAU + _rng.randf_range(-0.14, 0.14)
		var y_lvl := floor_y + _rng.randf_range(0.45, 7.8)
		var rad0 := _rng.randf_range(hex_r * 0.25, hex_r * 0.72)
		sh.start_pos = Vector3(_hex_center.x + cos(ang) * rad0, y_lvl, _hex_center.z + sin(ang) * rad0)
		var dir := Vector3(cos(ang), _rng.randf_range(-0.18, 0.42), sin(ang)).normalized()
		sh.vel = dir * _rng.randf_range(9.5, 16.5)
		sh.mesh.global_transform = _field.align_along_direction(dir, sh.start_pos, Vector3(0.09, 1.45, 0.09))
		sh.mesh.show()
	_shard_mat.set_shader_parameter(&"alpha_mult", 1.28)


func _step_pillar_shrink(delta: float) -> void:
	var dur := maxf(_p2.p2_prison_pillar_shrink_duration, 0.12)
	var u := clampf(_stage_age / dur, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.2)
	_pillar_cur_radius = lerpf(_p2.p2_prison_pillar_radius, 0.04, ease_u)
	var vis_r := _pillar_cur_radius * 0.30
	var h := _p2.p2_prison_pillar_height
	var fade := 1.0 - smoothstep(0.28, 1.0, u)

	_pillar_outer.scale = Vector3(vis_r * 1.28, h, vis_r * 1.28)
	_pillar_core.scale = Vector3(maxf(vis_r * 0.62, 0.03), h, maxf(vis_r * 0.62, 0.03))
	_pillar_helix.scale = Vector3(vis_r * 1.42, h, vis_r * 1.42)
	_pillar_helix.rotation.y += delta * 14.0
	_pillar_outer_mat.set_shader_parameter(&"alpha_mult", fade * 0.48)
	_pillar_core_mat.set_shader_parameter(&"alpha_mult", fade * 1.05)
	_pillar_helix_mat.set_shader_parameter(&"alpha_mult", fade * 0.90)
	_pillar_base_mat.set_shader_parameter(&"alpha_mult", fade * 1.15)
	_pillar_base_ring.scale = Vector3.ONE * lerpf(_p2.p2_prison_pillar_radius * 1.35, _p2.p2_prison_pillar_radius * 2.1, u)
	_pillar_base_ring.scale.z = 1.0

	for i: int in MAGIC_CIRCLE_COUNT:
		var mc := _magic_circles[i]
		mc.mat.set_shader_parameter(&"alpha_mult", fade * (1.28 - float(i) * 0.06))
	for e: HexEdgeSlot in _edges:
		if not e.broken:
			e.curtain_mat.set_shader_parameter(&"alpha_mult", fade * 1.10)
	_rail_mat.set_shader_parameter(&"alpha_mult", fade * 1.25)

	for sh: WindShardSlot in _shards:
		sh.mesh.global_position += sh.vel * delta
	_shard_mat.set_shader_parameter(&"alpha_mult", fade * 1.28)

	if u >= 1.0:
		clear()
		sequence_finished.emit()


func _on_edge_wind_pushed(_impulse: Vector3, idx: int) -> void:
	if _stage != PrisonStage.PRISON_LOCKED or idx < 0 or idx >= _edges.size():
		return
	var e := _edges[idx]
	if e.broken:
		return
	e.broken = true
	_broken_edges += 1
	e.blocker_shape.set_deferred(&"disabled", true)
	e.receiver.enabled = false
	e.receiver_shape.set_deferred(&"disabled", true)
	e.curtain.hide()
	e.rail_top.hide()
	e.rail_bot.hide()
	e.shatter_age = 0.0
	e.shatter_pos = (_hex_verts[idx] + _hex_verts[(idx + 1) % MAX_ANCHORS]) * 0.5
	e.shatter_ring.global_position = e.shatter_pos
	e.shatter_ring.scale = Vector3(1.1, 1.1, 1.1)
	e.shatter_ring.show()
	e.shatter_mat.set_shader_parameter(&"alpha_mult", 1.35)
	if is_instance_valid(_field.boss):
		_field.boss.play_sfx_at(&"p2_hex_wall_shatter", e.shatter_pos)


func _step_edge_shatter(e: HexEdgeSlot, delta: float) -> void:
	e.shatter_age += delta
	var u := clampf(e.shatter_age / 0.34, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.2)
	var s := lerpf(1.1, 3.2, ease_u)
	e.shatter_ring.scale = Vector3(s, 1.0 + 0.35 * ease_u, s)
	e.shatter_ring.rotation.y += delta * 7.5
	e.shatter_mat.set_shader_parameter(&"alpha_mult", (1.0 - smoothstep(0.28, 1.0, u)) * 1.35)
	if u >= 1.0:
		e.shatter_age = -1.0
		e.shatter_ring.hide()


func _current_player_orbit_center() -> Vector3:
	if is_instance_valid(_field.boss.target):
		var p := _field.boss.target as Node3D
		if p != null:
			return Vector3(p.global_position.x, _field.arena_center.y, p.global_position.z)
	return _field.arena_center


func _push_trail_sample(a: HexAnchorSlot, eye_pos: Vector3) -> void:
	for k: int in TRAIL_SAMPLES - 1:
		a.pts[k] = a.pts[k + 1]
	a.pts[TRAIL_SAMPLES - 1] = a.pos
	_rebuild_curved_trail(a.trail_mesh, a.pts, eye_pos, 0.28)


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
		var tang := pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		if tang.length_squared() < 0.00001:
			tang = Vector3.UP
		var view := (eye_pos - p).normalized()
		var side := tang.normalized().cross(view)
		side = Vector3.RIGHT if side.length_squared() < 0.001 else side.normalized()
		var half_w := lerpf(0.02, head_width, pow(frac, 1.25))
		var uv_u := lerpf(0.96, 0.22, frac)
		mesh.surface_set_uv(Vector2(uv_u, 0.0))
		mesh.surface_add_vertex(p - side * half_w)
		mesh.surface_set_uv(Vector2(uv_u, 1.0))
		mesh.surface_add_vertex(p + side * half_w)
	mesh.surface_end()


func _pick_landing_point() -> Vector3:
	var d := _field.data
	var blast_r := get_active_blast_radius()
	var lead_n := d.portal_lead_every_n
	if lead_n > 0 and (_shot_count % lead_n) == lead_n - 1 and is_instance_valid(_field.boss.target):
		var target_body := _field.boss.target as CharacterBody3D
		var vel := target_body.velocity if target_body != null else Vector3.ZERO
		vel.y = 0.0
		var candidate := _field.clamp_to_arena(_field.boss.target.global_position + vel * d.portal_lead_time, blast_r * 0.30)
		if not _field.boss.body_colliders.is_point_inside_body(candidate, d.portal_body_padding):
			_last_land = candidate
			return candidate

	var max_r := maxf(_field.effective_radius - blast_r * 0.28, 2.0)
	for attempt: int in 18:
		if _sector_bag.is_empty():
			_refill_sectors()
		var sector: int = _sector_bag.pop_back()
		var a0 := float(sector) / 8.0 * TAU
		var angle := a0 + _rng.randf_range(0.0, TAU / 8.0)
		var r := sqrt(_rng.randf()) * max_r
		var pt := Vector3(_field.arena_center.x + cos(angle) * r, _field.arena_center.y, _field.arena_center.z + sin(angle) * r)
		if _field.boss.body_colliders.is_point_inside_body(pt, d.portal_body_padding):
			continue
		if attempt < 10 and _last_land != Vector3.INF and pt.distance_to(_last_land) < 2.6:
			continue
		_last_land = pt
		return pt

	return _field.clamp_to_arena(_field.arena_center + Vector3(max_r * 0.65, 0.0, 0.0), 1.0)


func _refill_sectors() -> void:
	_sector_bag.clear()
	for i: int in 8:
		_sector_bag.append(i)
	for i: int in range(7, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := _sector_bag[i]
		_sector_bag[i] = _sector_bag[j]
		_sector_bag[j] = tmp


func _acquire_rain_slot() -> RainOrbSlot:
	for slot: RainOrbSlot in _rain_orbs:
		if not slot.active and slot.burst_age < 0.0:
			return slot
	return null


func _build_portal_meshes() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_portal_mat = _make_p2_shader_mat(2.0, 1.6, 0.0)
	_portal_mesh = _make_mi("P2SkyPortal", quad, _portal_mat)
	_portal_mesh.rotation.x = -PI * 0.5

	_portal_outer_mat = _make_p2_shader_mat(1.0, 2.2, 0.5)
	_portal_outer = _make_mi("P2SkyPortalOuter", quad, _portal_outer_mat)
	_portal_outer.rotation.x = -PI * 0.5

	var collar := CylinderMesh.new()
	collar.top_radius = 1.15
	collar.bottom_radius = 0.78
	collar.height = 0.88
	collar.radial_segments = 20
	collar.cap_top = false
	collar.cap_bottom = false
	_portal_collar_mat = ShaderMaterial.new()
	_portal_collar_mat.shader = RING_SHADER
	_portal_collar_mat.set_shader_parameter(&"mode", 1.0)
	_portal_collar_mat.set_shader_parameter(&"progress", 1.0)
	_portal_collar = _make_mi("P2SkyPortalCollar", collar, _portal_collar_mat)


func _build_rain_pool() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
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
	var ribbon_mesh := AshwingWindMeshes.build_wind_ribbon_ring_mesh(3, 2.70, 0.52, 1.15, 0.18)

	var orb_mat := _make_proj_mat(0.0, P2_OUTER_COL, P2_CORE_COL, 13.0)
	var trail_mat := _make_proj_mat(3.0, P2_BODY_COL, P2_CORE_COL, 15.0)

	for i: int in MAX_RAIN_ORBS:
		var s := RainOrbSlot.new()
		s.pts.resize(TRAIL_SAMPLES)
		s.ring_mat = _make_p2_shader_mat(1.0, 2.0, float(i))
		s.skirt_mat = ShaderMaterial.new()
		s.skirt_mat.shader = RING_SHADER
		s.skirt_mat.set_shader_parameter(&"mode", 1.0)
		s.burst_mat = _make_p2_shader_mat(1.0, 2.4, float(i))
		s.splash_mat = _make_proj_mat(2.0, P2_OUTER_COL, P2_CORE_COL, 12.0)

		s.ring = _make_mi("P2RainRing_%d" % i, quad, s.ring_mat)
		s.ring.rotation.x = -PI * 0.5
		s.skirt = _make_mi("P2RainSkirt_%d" % i, skirt_cyl, s.skirt_mat)
		s.orb = _make_mi("P2RainOrb_%d" % i, orb_sphere, orb_mat)
		s.shell = _make_mi("P2RainShell_%d" % i, shell_mesh, trail_mat)
		s.shell.scale = Vector3.ONE * 0.54
		s.trail_mesh = ImmediateMesh.new()
		s.trail = _make_mi("P2RainTrail_%d" % i, s.trail_mesh, trail_mat)
		s.burst_ring = _make_mi("P2RainBurstRing_%d" % i, quad, s.burst_mat)
		s.burst_ring.rotation.x = -PI * 0.5
		s.burst_low = _make_mi("P2RainBurstLow_%d" % i, ribbon_mesh, s.splash_mat)
		s.burst_mid = _make_mi("P2RainBurstMid_%d" % i, ribbon_mesh, s.splash_mat)
		s.burst_high = _make_mi("P2RainBurstHigh_%d" % i, ribbon_mesh, s.splash_mat)
		_rain_orbs.append(s)


func _build_anchor_pool() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.50
	sphere.height = 1.00
	sphere.radial_segments = 10
	sphere.rings = 6
	var shell_mesh := AshwingWindMeshes.build_orb_shell_mesh()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var corner_cyl := CylinderMesh.new()
	corner_cyl.top_radius = 0.5
	corner_cyl.bottom_radius = 0.5
	corner_cyl.height = 1.0
	corner_cyl.radial_segments = 10

	var orb_mat := _make_proj_mat(0.0, P2_BODY_COL, P2_CORE_COL, 14.0)
	var trail_mat := _make_proj_mat(3.0, P2_OUTER_COL, P2_CORE_COL, 16.0)
	var ring_mat := _make_p2_shader_mat(1.0, 2.5, 0.0)
	_rail_mat = _make_proj_mat(3.0, P2_BODY_COL, P2_CORE_COL, 14.0)

	for i: int in MAX_ANCHORS:
		var a := HexAnchorSlot.new()
		a.pts.resize(TRAIL_SAMPLES)
		a.orb = _make_mi("P2AnchorOrb_%d" % i, sphere, orb_mat)
		a.shell = _make_mi("P2AnchorShell_%d" % i, shell_mesh, trail_mat)
		a.floor_ring = _make_mi("P2AnchorRing_%d" % i, quad, ring_mat)
		a.floor_ring.rotation.x = -PI * 0.5
		a.pillar = _make_mi("P2HexCorner_%d" % i, corner_cyl, _rail_mat)
		a.trail_mesh = ImmediateMesh.new()
		a.trail = _make_mi("P2AnchorTrail_%d" % i, a.trail_mesh, trail_mat)
		_anchors.append(a)


func _build_hex_edges() -> void:
	var curtain_quad := QuadMesh.new()
	curtain_quad.size = Vector2(1.0, 1.0)
	var rail_cyl := CylinderMesh.new()
	rail_cyl.top_radius = 0.5
	rail_cyl.bottom_radius = 0.5
	rail_cyl.height = 1.0
	rail_cyl.radial_segments = 8
	var shatter_ribbon := AshwingWindMeshes.build_wind_ribbon_ring_mesh(3, 2.75, 0.45, 1.18, 0.22)

	for i: int in MAX_ANCHORS:
		var e := HexEdgeSlot.new()
		e.blocker = StaticBody3D.new()
		e.blocker.name = &"HexWallBlocker_%d" % i
		e.blocker.collision_layer = LAYER_PLAYER_BLOCKER
		e.blocker.collision_mask = 0
		e.blocker_shape = CollisionShape3D.new()
		e.blocker_shape.shape = BoxShape3D.new()
		e.blocker_shape.disabled = true
		e.blocker.add_child(e.blocker_shape)
		add_child(e.blocker)
		_field.boss.add_collision_exception_with(e.blocker)

		e.receiver = WindReceiverComponent.new()
		e.receiver.name = &"HexWallWindReceiver_%d" % i
		e.receiver.collision_layer = LAYER_WIND_RECEIVER
		e.receiver.collision_mask = 0
		e.receiver.monitoring = false
		e.receiver.monitorable = true
		e.receiver.enabled = false
		e.receiver_shape = CollisionShape3D.new()
		e.receiver_shape.shape = BoxShape3D.new()
		e.receiver_shape.disabled = true
		e.receiver.add_child(e.receiver_shape)
		e.receiver.pushed.connect(_on_edge_wind_pushed.bind(i))
		add_child(e.receiver)

		e.curtain_mat = _make_p2_shader_mat(3.0, 1.5, float(i))
		e.curtain = _make_mi("P2HexCurtain_%d" % i, curtain_quad, e.curtain_mat)
		e.rail_top = _make_mi("P2HexRailTop_%d" % i, rail_cyl, _rail_mat)
		e.rail_bot = _make_mi("P2HexRailBot_%d" % i, rail_cyl, _rail_mat)
		e.shatter_mat = _make_proj_mat(2.0, P2_OUTER_COL, P2_CORE_COL, 13.0)
		e.shatter_ring = _make_mi("P2HexShatter_%d" % i, shatter_ribbon, e.shatter_mat)
		_edges.append(e)


func _build_magic_circles() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var heights := [0.16, 1.05, 2.05, 3.15, 4.45, 5.85]
	var radii := [1.14, 0.86, 1.06, 0.74, 0.96, 0.64]
	var spins := [1.25, -1.70, 1.45, -1.95, 1.15, -1.55]
	for i: int in MAGIC_CIRCLE_COUNT:
		var mc := MagicCircleSlot.new()
		mc.base_y = float(heights[i])
		mc.radius_scale = float(radii[i])
		mc.mat = _make_p2_shader_mat(0.0, float(spins[i]), float(i))
		mc.mesh = _make_mi("P2MagicCircle_%d" % i, quad, mc.mat)
		mc.mesh.rotation.x = -PI * 0.5
		_magic_circles.append(mc)


func _build_pillar_and_shards() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.94
	cyl.bottom_radius = 1.02
	cyl.height = 1.0
	cyl.radial_segments = 24
	cyl.cap_top = false
	cyl.cap_bottom = false

	_pillar_outer_mat = ShaderMaterial.new()
	_pillar_outer_mat.shader = BEAM_SHADER
	_pillar_outer_mat.set_shader_parameter(&"mode", 0.0)
	_pillar_outer_mat.set_shader_parameter(&"core_cyan", P2_BODY_COL)
	_pillar_outer_mat.set_shader_parameter(&"rim_white", P2_CORE_COL)
	_pillar_outer = _make_mi("P2SkyPillarOuter", cyl, _pillar_outer_mat)

	_pillar_core_mat = ShaderMaterial.new()
	_pillar_core_mat.shader = BEAM_SHADER
	_pillar_core_mat.set_shader_parameter(&"mode", 1.0)
	_pillar_core_mat.set_shader_parameter(&"core_cyan", P2_BODY_COL)
	_pillar_core_mat.set_shader_parameter(&"rim_white", P2_CORE_COL)
	_pillar_core = _make_mi("P2SkyPillarCore", cyl, _pillar_core_mat)

	_pillar_helix_mat = ShaderMaterial.new()
	_pillar_helix_mat.shader = BEAM_SHADER
	_pillar_helix_mat.set_shader_parameter(&"mode", 2.0)
	_pillar_helix_mat.set_shader_parameter(&"core_cyan", P2_OUTER_COL)
	_pillar_helix_mat.set_shader_parameter(&"rim_white", P2_CORE_COL)
	_pillar_helix = _make_mi("P2SkyPillarHelix", _build_pillar_helix_mesh(), _pillar_helix_mat)

	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_pillar_base_mat = _make_p2_shader_mat(1.0, 3.0, 2.0)
	_pillar_base_ring = _make_mi("P2SkyPillarBaseRing", quad, _pillar_base_mat)
	_pillar_base_ring.rotation.x = -PI * 0.5

	var shard_mesh := AshwingWindMeshes.build_lance_mesh()
	_shard_mat = _make_proj_mat(3.0, P2_BODY_COL, P2_CORE_COL, 18.0)
	for i: int in SHARD_COUNT:
		var sh := WindShardSlot.new()
		sh.mesh = _make_mi("P2PillarShard_%d" % i, shard_mesh, _shard_mat)
		_shards.append(sh)


## Dải xoắn mảnh mượt riêng cho cột beam cao 24m để không bị kéo dãn dày cục như helix ngang.
func _build_pillar_helix_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 72
	var turns := 5.5
	var r := 1.18
	var w := 0.0095
	for strand: int in 2:
		var base_ang := float(strand) * PI
		for i: int in steps:
			var t0 := float(i) / steps
			var t1 := float(i + 1) / steps
			var y0 := lerpf(-0.5, 0.5, t0)
			var y1 := lerpf(-0.5, 0.5, t1)
			var a0 := base_ang + t0 * turns * TAU
			var a1 := base_ang + t1 * turns * TAU
			var b0 := Vector3(cos(a0) * r, y0 - w, sin(a0) * r)
			var tp0 := Vector3(cos(a0) * r, y0 + w, sin(a0) * r)
			var b1 := Vector3(cos(a1) * r, y1 - w, sin(a1) * r)
			var tp1 := Vector3(cos(a1) * r, y1 + w, sin(a1) * r)
			st.set_uv(Vector2(0.0, t0))
			st.add_vertex(b0)
			st.set_uv(Vector2(0.0, t1))
			st.add_vertex(b1)
			st.set_uv(Vector2(1.0, t1))
			st.add_vertex(tp1)
			st.set_uv(Vector2(0.0, t0))
			st.add_vertex(b0)
			st.set_uv(Vector2(1.0, t1))
			st.add_vertex(tp1)
			st.set_uv(Vector2(1.0, t0))
			st.add_vertex(tp0)
	return st.commit()


func _make_p2_shader_mat(mode_val: float, spin: float, seed_val: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CIRCLE_SHADER
	mat.set_shader_parameter(&"mode", mode_val)
	mat.set_shader_parameter(&"color_outer", P2_OUTER_COL)
	mat.set_shader_parameter(&"color_body", P2_BODY_COL)
	mat.set_shader_parameter(&"color_core", P2_CORE_COL)
	mat.set_shader_parameter(&"spin_speed", spin)
	mat.set_shader_parameter(&"ring_seed", seed_val)
	mat.set_shader_parameter(&"progress", 1.0)
	mat.set_shader_parameter(&"alpha_mult", 1.0)
	return mat


func _make_proj_mat(mode_val: float, edge_col: Color, core_col: Color, spin: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = PROJ_SHADER
	mat.set_shader_parameter(&"mode", mode_val)
	mat.set_shader_parameter(&"color_edge", edge_col)
	mat.set_shader_parameter(&"color_core", core_col)
	mat.set_shader_parameter(&"spin_speed", spin)
	mat.set_shader_parameter(&"alpha_mult", 1.2)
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
