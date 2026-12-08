class_name AshwingWindTornadoes
extends Node3D
## Đòn Cast 1B: đặt 15 vòng cảnh báo trắng rỗng lõi khắp sân đấu (luôn có 1 vòng ngay dưới chân Player),
## sau 0.4s trồi lên 15 cột lốc xoáy 3D đắp dải xoắn dày, tồn tại 2.0s rồi tách lớp 3 tầng dải gió tan rã.

const RING_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_ring.gdshader")
const TORNADO_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_tornado.gdshader")
const PROJ_SHADER := preload("res://entities/bosses/dragons/ashwing/wind/fx/shaders/ashwing_wind_projectile.gdshader")

const POOL_SIZE: int = 20


class TornadoSlot:
	var active: bool = false
	var erupting: bool = false
	var dissipating: bool = false
	var age: float = 0.0
	var dissipate_age: float = 0.0
	var warn_duration: float = 0.40
	var pos: Vector3 = Vector3.ZERO
	var tick_timers: Dictionary = {}
	var ring: MeshInstance3D
	var skirt: MeshInstance3D
	var funnel: MeshInstance3D
	var coils: MeshInstance3D
	var base_swirl: MeshInstance3D
	var diss_low: MeshInstance3D
	var diss_mid: MeshInstance3D
	var diss_high: MeshInstance3D
	var ring_mat: ShaderMaterial
	var skirt_mat: ShaderMaterial
	var funnel_mat: ShaderMaterial
	var coils_mat: ShaderMaterial
	var base_mat: ShaderMaterial
	var diss_mat: ShaderMaterial


var _field: AshwingWindField
var _rng := RandomNumberGenerator.new()
var _slots: Array[TornadoSlot] = []
var _cast_age: float = -1.0
var _erupt_sfx_played: bool = false
var _dissipate_sfx_played: bool = false
var _cast_origin: Vector3 = Vector3.ZERO
var _cast_low: MeshInstance3D
var _cast_high: MeshInstance3D
var _cast_mat: ShaderMaterial


func setup(wind_field: AshwingWindField) -> void:
	_field = wind_field
	_rng.randomize()
	_build_cast_pulse()
	_build_pool()
	set_physics_process(false)


func trigger_cast_pulse() -> void:
	if not is_instance_valid(_field) or not is_instance_valid(_field.boss):
		return
	_field.ensure_arena_bounds()
	_cast_origin = Vector3(_field.boss.global_position.x, _field.arena_center.y + 0.10, _field.boss.global_position.z)
	_cast_age = 0.0
	_cast_low.global_position = _cast_origin
	_cast_low.rotation.y = _rng.randf_range(0.0, TAU)
	_cast_low.scale = Vector3(1.5, 1.0, 1.5)
	_cast_low.show()
	_cast_high.global_position = _cast_origin + Vector3.UP * 0.42
	_cast_high.rotation.y = _cast_low.rotation.y + 1.2
	_cast_high.scale = Vector3(1.2, 1.0, 1.2)
	_cast_high.show()
	set_physics_process(true)


func spawn_wave() -> void:
	clear()
	_field.ensure_arena_bounds()
	var d := _field.data
	var points := _pick_positions(mini(d.tornado_count, POOL_SIZE))
	for i: int in points.size():
		var slot := _slots[i]
		slot.pos = points[i]
		slot.active = true
		slot.erupting = false
		slot.dissipating = false
		slot.age = -float(i) * d.tornado_stagger
		slot.dissipate_age = 0.0
		slot.warn_duration = d.tornado_warning_time
		slot.tick_timers.clear()
		slot.ring.global_position = slot.pos + Vector3.UP * 0.06
		slot.ring.scale = Vector3(d.tornado_radius, d.tornado_radius, 1.0)
		slot.skirt.global_position = slot.pos + Vector3.UP * 0.36
		slot.skirt.scale = Vector3(d.tornado_radius, 1.0, d.tornado_radius)
		slot.ring.show()
		slot.skirt.show()
		slot.funnel.hide()
		slot.coils.hide()
		slot.base_swirl.hide()
		slot.diss_low.hide()
		slot.diss_mid.hide()
		slot.diss_high.hide()
	set_physics_process(true)
	_erupt_sfx_played = false
	_dissipate_sfx_played = false
	if is_instance_valid(_field.boss):
		_field.boss.play_sfx(&"tornado_warn")


func clear() -> void:
	_cast_age = -1.0
	_erupt_sfx_played = false
	_dissipate_sfx_played = false
	if is_instance_valid(_field) and is_instance_valid(_field.boss):
		_field.boss.stop_sfx(&"tornado_warn")
		_field.boss.stop_sfx(&"tornado_erupt")
		_field.boss.stop_sfx(&"tornado_dissipate")
	if _cast_low != null:
		_cast_low.hide()
		_cast_high.hide()
	for slot: TornadoSlot in _slots:
		slot.active = false
		slot.erupting = false
		slot.dissipating = false
		slot.tick_timers.clear()
		slot.ring.hide()
		slot.skirt.hide()
		slot.funnel.hide()
		slot.coils.hide()
		slot.base_swirl.hide()
		slot.diss_low.hide()
		slot.diss_mid.hide()
		slot.diss_high.hide()
	set_physics_process(false)


func active_count() -> int:
	var n := 0
	for slot: TornadoSlot in _slots:
		if slot.active:
			n += 1
	return n


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_field) or not is_instance_valid(_field.boss):
		clear()
		return
	var d := _field.data
	var any_active := false

	if _cast_age >= 0.0:
		any_active = true
		_step_cast_pulse(delta)

	for slot: TornadoSlot in _slots:
		if not slot.active:
			continue
		any_active = true
		if slot.dissipating:
			_step_dissipation(slot, delta)
			continue
		slot.age += delta
		if slot.age < 0.0:
			slot.ring_mat.set_shader_parameter(&"alpha_mult", 0.65)
			slot.skirt_mat.set_shader_parameter(&"alpha_mult", 0.65)
			continue
		if not slot.erupting:
			var u := clampf(slot.age / maxf(slot.warn_duration, 0.05), 0.0, 1.0)
			slot.ring_mat.set_shader_parameter(&"alpha_mult", 1.08)
			slot.ring_mat.set_shader_parameter(&"progress", u)
			slot.skirt_mat.set_shader_parameter(&"alpha_mult", 1.08)
			slot.skirt_mat.set_shader_parameter(&"progress", u)
			_field.steer_player_wind(slot.pos, d.tornado_pull_radius, d.tornado_pull_speed, delta)
			if slot.age >= slot.warn_duration:
				slot.erupting = true
				slot.age = 0.0
				slot.ring.hide()
				slot.skirt.hide()
				slot.funnel.show()
				slot.coils.show()
				slot.base_swirl.global_position = slot.pos + Vector3.UP * 0.08
				slot.base_swirl.scale = Vector3(d.tornado_radius * 1.35, d.tornado_radius * 1.35, 1.0)
				slot.base_swirl.show()
				if not _erupt_sfx_played and is_instance_valid(_field.boss):
					_erupt_sfx_played = true
					_field.boss.stop_sfx(&"tornado_warn")
					_field.boss.play_sfx(&"tornado_erupt")
				_field.damage_sphere(slot.pos + Vector3.UP * 0.9, d.tornado_radius, d.tornado_damage, 9.5, slot.pos, slot.tick_timers)
				for key: int in slot.tick_timers:
					slot.tick_timers[key] = d.tornado_contact_tick
		else:
			_tick_timers(slot.tick_timers, delta)
			var u := clampf(slot.age / maxf(d.tornado_duration, 0.1), 0.0, 1.0)
			var rise := 1.0 - pow(1.0 - clampf(slot.age / 0.18, 0.0, 1.0), 2.4)
			var fade := 1.0 - smoothstep(0.84, 1.0, u)
			var w := d.tornado_radius * (0.85 + 0.15 * rise)
			var h := d.tornado_height * rise
			slot.funnel.global_position = slot.pos
			slot.funnel.scale = Vector3(w, maxf(h, 0.1), w)
			slot.coils.global_position = slot.pos
			slot.coils.scale = Vector3(w, maxf(h, 0.1), w)
			slot.base_swirl.rotation.y += delta * 5.2
			slot.funnel_mat.set_shader_parameter(&"alpha_mult", fade * 0.72)
			slot.coils_mat.set_shader_parameter(&"alpha_mult", fade * 0.98)
			slot.base_mat.set_shader_parameter(&"alpha_mult", fade * 0.92)
			_field.steer_player_wind(slot.pos, d.tornado_pull_radius, d.tornado_pull_speed * 0.75, delta)
			var new_hits: Dictionary = {}
			for key: int in slot.tick_timers:
				new_hits[key] = slot.tick_timers[key]
			_field.damage_sphere(slot.pos + Vector3.UP * 0.9, d.tornado_radius, d.tornado_damage, 7.5, slot.pos, new_hits)
			for key: int in new_hits:
				if not slot.tick_timers.has(key):
					slot.tick_timers[key] = d.tornado_contact_tick
			if u >= 1.0:
				_begin_dissipation(slot)

	if not any_active:
		set_physics_process(false)


func _step_cast_pulse(delta: float) -> void:
	_cast_age += delta
	var u := clampf(_cast_age / 0.72, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.2)
	var r := lerpf(1.5, 8.6, ease_u)
	_cast_low.scale = Vector3(r, 1.0 + 0.25 * ease_u, r)
	_cast_low.rotation.y += delta * 3.8
	_cast_high.global_position.y = _cast_origin.y + lerpf(0.42, 1.65, ease_u)
	_cast_high.scale = Vector3(r * 0.82, 1.0 + 0.35 * ease_u, r * 0.82)
	_cast_high.rotation.y += delta * 5.2
	_cast_mat.set_shader_parameter(&"alpha_mult", (1.0 - smoothstep(0.32, 1.0, u)) * 1.20)
	if u >= 1.0:
		_cast_age = -1.0
		_cast_low.hide()
		_cast_high.hide()


func _begin_dissipation(slot: TornadoSlot) -> void:
	slot.erupting = false
	slot.dissipating = true
	slot.dissipate_age = 0.0
	slot.tick_timers.clear()
	slot.funnel.hide()
	slot.coils.hide()
	slot.base_swirl.hide()

	var base_r := _field.data.tornado_radius
	var rot_0 := _rng.randf_range(0.0, TAU)
	slot.diss_low.global_position = slot.pos + Vector3.UP * 0.14
	slot.diss_low.rotation.y = rot_0
	slot.diss_low.scale = Vector3(base_r * 0.95, 1.0, base_r * 0.95)
	slot.diss_low.show()

	slot.diss_mid.global_position = slot.pos + Vector3.UP * 1.35
	slot.diss_mid.rotation.y = rot_0 + 1.05
	slot.diss_mid.scale = Vector3(base_r * 1.05, 1.0, base_r * 1.05)
	slot.diss_mid.show()

	slot.diss_high.global_position = slot.pos + Vector3.UP * 2.80
	slot.diss_high.rotation.y = rot_0 + 2.15
	slot.diss_high.scale = Vector3(base_r * 1.18, 1.0, base_r * 1.18)
	slot.diss_high.show()
	# Phát 1 lần cho cả đợt 15 lốc tan 3 tầng để tránh chồng 15 lớp tiếng giống nhau.
	if not _dissipate_sfx_played and is_instance_valid(_field.boss):
		_dissipate_sfx_played = true
		_field.boss.play_sfx(&"tornado_dissipate")


func _step_dissipation(slot: TornadoSlot, delta: float) -> void:
	slot.dissipate_age += delta
	var u := clampf(slot.dissipate_age / 0.52, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 2.1)
	var base_r := _field.data.tornado_radius

	var s_low := lerpf(base_r * 0.95, base_r * 2.15, ease_u)
	slot.diss_low.global_position.y = slot.pos.y + lerpf(0.14, 0.58, ease_u)
	slot.diss_low.scale = Vector3(s_low, 1.0 + 0.18 * ease_u, s_low)
	slot.diss_low.rotation.y += delta * 4.6

	var s_mid := lerpf(base_r * 1.05, base_r * 2.35, ease_u)
	slot.diss_mid.global_position.y = slot.pos.y + lerpf(1.35, 2.45, ease_u)
	slot.diss_mid.scale = Vector3(s_mid, 1.0 + 0.28 * ease_u, s_mid)
	slot.diss_mid.rotation.y += delta * 5.8

	var s_high := lerpf(base_r * 1.18, base_r * 2.55, ease_u)
	slot.diss_high.global_position.y = slot.pos.y + lerpf(2.80, 4.35, ease_u)
	slot.diss_high.scale = Vector3(s_high, 1.0 + 0.36 * ease_u, s_high)
	slot.diss_high.rotation.y += delta * 6.8

	slot.diss_mat.set_shader_parameter(&"alpha_mult", (1.0 - smoothstep(0.32, 1.0, u)) * 1.22)
	if u >= 1.0:
		slot.active = false
		slot.dissipating = false
		slot.diss_low.hide()
		slot.diss_mid.hide()
		slot.diss_high.hide()


func _tick_timers(timers: Dictionary, delta: float) -> void:
	var done: Array[int] = []
	for key: int in timers:
		var next_t := float(timers[key]) - delta
		if next_t <= 0.0:
			done.append(key)
		else:
			timers[key] = next_t
	for key: int in done:
		timers.erase(key)


func _pick_positions(count: int) -> PackedVector3Array:
	var d := _field.data
	var pts := PackedVector3Array()
	if d.tornado_track_player_feet and is_instance_valid(_field.boss.target):
		var p_spot := _field.clamp_to_arena(_field.boss.target.global_position, 0.35)
		p_spot.y = _field.arena_center.y
		pts.append(p_spot)

	var max_r := maxf(_field.effective_radius - d.tornado_radius * 0.65, 2.5)
	var min_space := d.tornado_min_spacing
	for i: int in range(pts.size(), count):
		var chosen := Vector3.ZERO
		var found := false
		for attempt: int in 26:
			var req_space := min_space if attempt < 16 else min_space * 0.62
			var angle := (float(i) / maxf(float(count), 1.0)) * TAU + _rng.randf_range(-0.42, 0.42)
			var r := lerpf(2.8, max_r, sqrt(_rng.randf()))
			var pt := Vector3(
				_field.arena_center.x + cos(angle) * r,
				_field.arena_center.y,
				_field.arena_center.z + sin(angle) * r
			)
			if _field.boss.body_colliders.is_point_inside_body(pt, 0.5):
				continue
			var ok := true
			for prev: Vector3 in pts:
				if pt.distance_to(prev) < req_space:
					ok = false
					break
			if ok:
				chosen = pt
				found = true
				break
		if not found:
			chosen = _field.clamp_to_arena(_field.arena_center + Vector3(cos(i * 1.1) * max_r * 0.72, 0.0, sin(i * 1.1) * max_r * 0.72), 1.4)
		pts.append(chosen)
	return pts


func _build_cast_pulse() -> void:
	var ribbon_ring := AshwingWindMeshes.build_wind_ribbon_ring_mesh(4, 2.75, 0.52, 1.18, 0.18)
	_cast_mat = ShaderMaterial.new()
	_cast_mat.shader = PROJ_SHADER
	_cast_mat.set_shader_parameter(&"mode", 2.0)
	_cast_mat.set_shader_parameter(&"color_edge", Color(0.42, 0.96, 1.0))
	_cast_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
	_cast_mat.set_shader_parameter(&"spin_speed", 11.0)
	_cast_low = _make_mi("TornadoCastLow", ribbon_ring, _cast_mat)
	_cast_high = _make_mi("TornadoCastHigh", ribbon_ring, _cast_mat)


func _build_pool() -> void:
	var ring_quad := QuadMesh.new()
	ring_quad.size = Vector2(2.0, 2.0)
	var skirt_cyl := CylinderMesh.new()
	skirt_cyl.top_radius = 1.04
	skirt_cyl.bottom_radius = 0.94
	skirt_cyl.height = 0.68
	skirt_cyl.radial_segments = 16
	skirt_cyl.cap_top = false
	skirt_cyl.cap_bottom = false
	var funnel_mesh := AshwingWindMeshes.build_tornado_funnel_mesh()
	var coils_mesh := AshwingWindMeshes.build_tornado_coils_mesh()
	var diss_ribbon_mesh := AshwingWindMeshes.build_wind_ribbon_ring_mesh(3, 2.85, 0.56, 1.18, 0.20)

	for i: int in POOL_SIZE:
		var slot := TornadoSlot.new()
		var seed_val := float(i) * 1.17
		slot.ring_mat = ShaderMaterial.new()
		slot.ring_mat.shader = RING_SHADER
		slot.ring_mat.set_shader_parameter(&"mode", 0.0)
		slot.skirt_mat = ShaderMaterial.new()
		slot.skirt_mat.shader = RING_SHADER
		slot.skirt_mat.set_shader_parameter(&"mode", 1.0)

		slot.funnel_mat = ShaderMaterial.new()
		slot.funnel_mat.shader = TORNADO_SHADER
		slot.funnel_mat.set_shader_parameter(&"mode", 0.0)
		slot.funnel_mat.set_shader_parameter(&"phase_seed", seed_val)
		slot.funnel_mat.set_shader_parameter(&"color_outer", Color(0.18, 0.72, 0.92))
		slot.funnel_mat.set_shader_parameter(&"color_core", Color(0.68, 0.96, 1.0))
		slot.funnel_mat.set_shader_parameter(&"spin_speed", 7.8)

		slot.coils_mat = ShaderMaterial.new()
		slot.coils_mat.shader = TORNADO_SHADER
		slot.coils_mat.set_shader_parameter(&"mode", 1.0)
		slot.coils_mat.set_shader_parameter(&"phase_seed", seed_val)
		slot.coils_mat.set_shader_parameter(&"color_outer", Color(0.36, 0.90, 1.0))
		slot.coils_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
		slot.coils_mat.set_shader_parameter(&"spin_speed", 9.6)

		slot.base_mat = ShaderMaterial.new()
		slot.base_mat.shader = TORNADO_SHADER
		slot.base_mat.set_shader_parameter(&"mode", 2.0)
		slot.base_mat.set_shader_parameter(&"phase_seed", seed_val)
		slot.base_mat.set_shader_parameter(&"spin_speed", 8.5)

		slot.diss_mat = ShaderMaterial.new()
		slot.diss_mat.shader = PROJ_SHADER
		slot.diss_mat.set_shader_parameter(&"mode", 2.0)
		slot.diss_mat.set_shader_parameter(&"color_edge", Color(0.50, 0.95, 1.0))
		slot.diss_mat.set_shader_parameter(&"color_core", Color(1.0, 1.0, 1.0))
		slot.diss_mat.set_shader_parameter(&"spin_speed", 11.5)

		slot.ring = _make_mi("TornadoRing_%d" % i, ring_quad, slot.ring_mat)
		slot.ring.rotation.x = -PI * 0.5
		slot.skirt = _make_mi("TornadoSkirt_%d" % i, skirt_cyl, slot.skirt_mat)
		slot.funnel = _make_mi("TornadoFunnel_%d" % i, funnel_mesh, slot.funnel_mat)
		slot.coils = _make_mi("TornadoCoils_%d" % i, coils_mesh, slot.coils_mat)
		slot.base_swirl = _make_mi("TornadoBase_%d" % i, ring_quad, slot.base_mat)
		slot.base_swirl.rotation.x = -PI * 0.5
		slot.diss_low = _make_mi("TornadoDissLow_%d" % i, diss_ribbon_mesh, slot.diss_mat)
		slot.diss_mid = _make_mi("TornadoDissMid_%d" % i, diss_ribbon_mesh, slot.diss_mat)
		slot.diss_high = _make_mi("TornadoDissHigh_%d" % i, diss_ribbon_mesh, slot.diss_mat)
		_slots.append(slot)


func _make_mi(mi_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mi_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.hide()
	add_child(mi)
	return mi
