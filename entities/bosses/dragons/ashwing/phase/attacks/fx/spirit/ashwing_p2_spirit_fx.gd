class_name AshwingP2SpiritFx
extends Node3D
## Một nhịp điều phối chung cho 7 đợt. Cung nhả tên là mốc chuyển sang đợt tiếp theo.

signal weapon_started(round_index: int, kind: int, sword_dive: bool)
signal arrow_released(round_index: int)
signal dissolve_started
signal barrage_finished

const DATA := preload("res://entities/bosses/dragons/ashwing/phase/attacks/ashwing_phase2_data.gd")
const ANIM := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/spirit/ashwing_p2_spirit_animators.gd")
const PROJECTILES := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/spirit/ashwing_p2_spirit_projectiles.gd")
const MESHES := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/spirit/ashwing_p2_spirit_meshes.gd")
const MIST_SHADER := preload("res://entities/bosses/dragons/ashwing/phase/attacks/fx/shaders/ashwing_p2_mist.gdshader")

enum Stage { IDLE, SUMMON, WAVES, DISSOLVE }

const WEAPON_COUNT: int = 4
const EMERGE_DURATION: float = 0.48
const HOME_SPACING: float = 3.8
const MIST_FADE_RATE: float = 2.0

var _field: AshwingWindField
var _data: DATA
var _projectiles: PROJECTILES
var _weapons: Array[ANIM.Weapon] = []
var _stage: Stage = Stage.IDLE
var _age: float = 0.0
var _spin: float = 0.0
var _summoned: int = 0
var _round: int = 0
var _next_kind: int = 0
var _next_attack: float = 0.0
var _spawn_order: Array[int] = []
var _activation_order: Array[int] = []
var _hits: Array[int] = [0, 0, 0, 0, 0]

var _mist: MeshInstance3D
var _mist_mat: ShaderMaterial
var _mist_alpha: float = 0.0
var _reveal: float = 0.0
var _holes: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
var _hole_count: int = 0


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_field) or not is_instance_valid(_field.boss):
		clear()
		return
	_age += delta
	_spin += delta
	match _stage:
		Stage.SUMMON:
			_step_summoning(delta)
		Stage.WAVES:
			_step_waves(delta)
		Stage.DISSOLVE:
			var u := minf(_age / _data.p2_spirit_dissolve_time, 1.0)
			for w: ANIM.Weapon in _weapons:
				ANIM.dissolve(w, u)
			_projectiles.step(delta, _data)
			if u >= 1.0:
				clear()
				barrage_finished.emit()
			return
	for w: ANIM.Weapon in _weapons:
		_step_weapon(w, delta)
	_projectiles.step(delta, _data)


func setup(wind_field: AshwingWindField, phase2_data: DATA) -> void:
	_field = wind_field
	_data = phase2_data
	_mist_mat = ShaderMaterial.new()
	_mist_mat.shader = MIST_SHADER
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_mist = ANIM.instance(self, "SpiritWindMist", quad, _mist_mat)
	_mist.rotation.x = -PI * 0.5
	_mist.sorting_offset = -0.2

	var arrow := MESHES.build_wind_arrow_mesh()
	_weapons.assign([
		ANIM.build(self, ANIM.Kind.AXE, MESHES.build_wind_axe_mesh(), arrow),
		ANIM.build(self, ANIM.Kind.SWORD, MESHES.build_wind_sword_mesh(), arrow),
		ANIM.build(self, ANIM.Kind.SPEAR, MESHES.build_wind_spear_mesh(), arrow),
		ANIM.build(self, ANIM.Kind.BOW, MESHES.build_wind_bow_mesh(), arrow),
	])
	_projectiles = PROJECTILES.new()
	_projectiles.name = &"SpiritProjectiles"
	add_child(_projectiles)
	_projectiles.setup(wind_field, arrow)
	clear()


func begin_mist_and_sequence(phase2_data: DATA = null) -> void:
	if phase2_data != null:
		_data = phase2_data
	clear()
	if not is_instance_valid(_field) or not is_instance_valid(_field.boss) or _data == null:
		return
	_field.ensure_arena_bounds()
	_stage = Stage.SUMMON
	var ground := _field.arena_center
	var radius := _field.wall_radius + 0.45
	_mist.global_position = ground + Vector3.UP * 0.055
	_mist.scale = Vector3(radius, radius, 1.0)
	_mist_mat.set_shader_parameter(&"arena_center", ground)
	_mist_mat.set_shader_parameter(&"arena_radius", radius)
	_sync_mist()
	_mist.show()
	for w: ANIM.Weapon in _weapons:
		w.scale_factor = _data.p2_spirit_weapon_scale
		w.arrow_scale = _data.p2_spirit_arrow_scale
		w.visual.scale = Vector3.ONE * w.scale_factor
	set_physics_process(true)


func clear() -> void:
	if is_instance_valid(_field) and is_instance_valid(_field.boss):
		_field.boss.stop_sfx(&"p2_bow_draw")
	_stage = Stage.IDLE
	_age = 0.0
	_spin = 0.0
	_summoned = 0
	_round = 0
	_next_kind = 0
	_next_attack = 0.0
	_spawn_order.clear()
	_activation_order.clear()
	_hits.fill(0)
	_mist_alpha = 0.0
	_reveal = 0.0
	_holes.fill(Vector4.ZERO)
	_hole_count = 0
	if _mist != null:
		_mist.hide()
	for w: ANIM.Weapon in _weapons:
		ANIM.reset(w)
	if _projectiles != null:
		_projectiles.clear()
	set_physics_process(false)


func is_busy() -> bool:
	return _stage != Stage.IDLE


func get_stage() -> int:
	return int(_stage)


func get_mist_alpha() -> float:
	return _mist_alpha


func active_hole_count() -> int:
	return _hole_count


func get_spawn_order() -> Array[int]:
	return _spawn_order.duplicate()


func get_activation_order() -> Array[int]:
	return _activation_order.duplicate()


func axe_slash_count() -> int:
	return _hits[0]


func sword_horizontal_count() -> int:
	return _hits[1]


func sword_plunge_count() -> int:
	return _hits[2]


func spear_wall_blast_count() -> int:
	return _hits[3]


func arrow_fired_count() -> int:
	return _hits[4]


func deflected_arrow_count() -> int:
	return _projectiles.deflected_count


func active_arrow_count() -> int:
	return _projectiles.active_arrow_count()


func get_weapon_world_position(kind_idx: int) -> Vector3:
	if kind_idx < 0 or kind_idx >= _weapons.size():
		return _field.arena_center
	return _weapons[kind_idx].root.global_position


func _step_summoning(delta: float) -> void:
	_mist_alpha = move_toward(_mist_alpha, 1.0, delta * 1.45)
	_reveal = move_toward(_reveal, _field.wall_radius + 0.5, delta * _field.wall_radius / 0.95)
	_sync_mist()
	if _summoned < WEAPON_COUNT and _age >= float(_summoned + 1) * _data.p2_spirit_spawn_interval:
		_warn_summon(_weapons[_summoned])
		_summoned += 1
	if _summoned == WEAPON_COUNT and _all_idle():
		_stage = Stage.WAVES
		_begin_round()


func _warn_summon(w: ANIM.Weapon) -> void:
	var point := _target(1.4)
	ANIM.show_warning(w, point, _data.p2_spirit_emerge_radius, false)
	w.stage = ANIM.Stage.WARNING
	w.age = 0.0
	w.idle_time = 0.0
	w.home = _find_home(point, w.kind) + Vector3.UP * (w.half_height * w.scale_factor + 0.35)
	w.aim = (point - w.home).slide(Vector3.UP).normalized()
	if w.aim.is_zero_approx():
		w.aim = Vector3.BACK
	w.root.global_position = point - Vector3.UP * (w.half_height * w.scale_factor + 0.15)
	w.root.basis = ANIM.idle_basis(w)
	_holes[w.kind] = Vector4(point.x, point.z, _data.p2_spirit_emerge_radius, 1.0)
	_hole_count += 1
	_sync_mist()


func _find_home(point: Vector3, kind: int) -> Vector3:
	var home := _field.clamp_to_arena(point, 2.45)
	if _home_clearance(home, kind) >= HOME_SPACING:
		return home
	var best := home
	var clearance := -1.0
	for i: int in 12:
		var angle := TAU * float(i) / 12.0 + float(kind) * 0.68
		var offset := Vector3(cos(angle), 0.0, sin(angle)) * (HOME_SPACING + 1.1)
		var candidate := _field.clamp_to_arena(home + offset, 2.45)
		var available := _home_clearance(candidate, kind)
		if available > clearance:
			clearance = available
			best = candidate
	return best


func _home_clearance(spot: Vector3, kind: int) -> float:
	var nearest := INF
	for i: int in kind:
		var gap := (_weapons[i].home - spot).slide(Vector3.UP).length()
		nearest = minf(nearest, gap)
	return nearest


func _begin_round() -> void:
	_round += 1
	_age = 0.0
	_next_kind = 0
	_start_weapon()


func _step_waves(delta: float) -> void:
	if _mist_alpha > 0.0:
		_mist_alpha = move_toward(_mist_alpha, 0.0, delta * MIST_FADE_RATE)
		_sync_mist()
		_mist.visible = _mist_alpha > 0.0
		if not _mist.visible:
			_hole_count = 0
	if _next_kind < WEAPON_COUNT and _age + 0.0001 >= _next_attack:
		var w := _weapons[_next_kind]
		var axe := _weapons[ANIM.Kind.AXE]
		var axe_active := axe.stage == ANIM.Stage.WINDUP or axe.stage == ANIM.Stage.STRIKE or axe.stage == ANIM.Stage.HOLD
		if w.stage == ANIM.Stage.IDLE and (w.kind != ANIM.Kind.BOW or not axe_active):
			_start_weapon()
	if _round >= _data.p2_spirit_round_count and arrow_fired_count() >= _round and _all_idle() and not _projectiles.has_active_projectiles():
		_stage = Stage.DISSOLVE
		_age = 0.0
		for w: ANIM.Weapon in _weapons:
			ANIM.dissolve(w, 0.0)
		if is_instance_valid(_field.boss):
			_field.boss.play_sfx(&"p2_weapons_dissolve")
		dissolve_started.emit()


func _start_weapon() -> void:
	var w := _weapons[_next_kind]
	var dive := w.kind == ANIM.Kind.SWORD and _round % 2 == 0
	ANIM.begin(w, _target(), dive, _data)
	_activation_order.append(w.kind)
	_next_kind += 1
	_next_attack = _age + _data.p2_spirit_skill_interval
	if w.kind == ANIM.Kind.BOW and is_instance_valid(_field.boss):
		_field.boss.play_sfx_at(&"p2_bow_draw", w.root.global_position)
	weapon_started.emit(_round, w.kind, dive)


func _all_idle() -> bool:
	for w: ANIM.Weapon in _weapons:
		if w.stage != ANIM.Stage.IDLE:
			return false
	return true


func _step_weapon(w: ANIM.Weapon, delta: float) -> void:
	match w.stage:
		ANIM.Stage.HIDDEN:
			return
		ANIM.Stage.WARNING:
			w.age += delta
			var u := minf(w.age / _data.p2_spirit_warning_time, 1.0)
			w.warning_mat.set_shader_parameter(&"progress", u)
			if u >= 1.0:
				w.stage = ANIM.Stage.EMERGE
				w.age = 0.0
				w.origin = w.root.global_position
				w.aim = (_target() - w.home).slide(Vector3.UP).normalized()
				if w.aim.is_zero_approx():
					w.aim = Vector3.BACK
				w.wrap.show()
				w.emerge_funnel.global_position = w.point + Vector3.UP * 0.06
				w.emerge_funnel.scale = Vector3.ONE
				w.emerge_mat.set_shader_parameter(&"opacity", 0.95)
				w.emerge_funnel.show()
				# Đặt sẵn đúng _idle_basis ngay lúc trồi để hết pha trồi sang IDLE không bị giựt xoay 1 frame.
				w.root.basis = ANIM.idle_basis(w)
				w.root.show()
				_spawn_order.append(w.kind)
				var radius := _data.p2_spirit_emerge_radius
				_projectiles.impact(w.point, radius * 1.15)
				ScreenShake.add_trauma_at(0.28, w.point, 8.0, 24.0)
				CombatFx.spawn_hit(w.point + Vector3.UP * 0.45, Vector3.UP, Color("#48f2e6"), 0.85)
				_field.damage_sphere(w.point + Vector3.UP * 0.7, radius, _data.p2_spirit_emerge_damage, 7.5, w.point)
				if is_instance_valid(_field.boss):
					_field.boss.play_sfx_at(&"p2_weapon_summon" if w.kind % 2 == 0 else &"p2_weapon_summon_v2", w.point)
		ANIM.Stage.EMERGE:
			w.age += delta
			var u := minf(w.age / EMERGE_DURATION, 1.0)
			var rise := ease(u, 0.58)
			var lateral := smoothstep(0.37, 1.0, u)
			w.warning_mat.set_shader_parameter(&"opacity", 1.0 - smoothstep(0.35, 1.0, u))
			w.emerge_funnel.rotation.y += delta * 9.0
			w.emerge_mat.set_shader_parameter(&"opacity", 0.95 * (1.0 - u))
			var xz := w.origin.lerp(w.home, lateral)
			w.root.global_position = Vector3(xz.x, lerpf(w.origin.y, w.home.y, rise), xz.z)
			w.root.basis = ANIM.idle_basis(w)
			if u >= 1.0:
				w.stage = ANIM.Stage.IDLE
				w.idle_time = 0.0
				w.root.global_position = w.home
				w.root.basis = ANIM.idle_basis(w)
				w.wrap.hide()
				w.emerge_funnel.hide()
				w.warning.hide()
		ANIM.Stage.IDLE:
			ANIM.idle(w, delta)
		_:
			var event := ANIM.step(w, delta, _field, _data)
			if event != ANIM.Event.NONE:
				_resolve_weapon(w, event)


func _resolve_weapon(w: ANIM.Weapon, event: ANIM.Event) -> void:
	var point := w.root.global_position
	var damage := _data.p2_spirit_weapon_damage
	match event:
		ANIM.Event.AXE_SLASH:
			_hits[0] += 1
			var slam_pos := point + w.aim * 1.45
			_projectiles.slash(slam_pos, w.aim, false, _data.p2_spirit_axe_wave_speed, _data)
			_projectiles.impact(slam_pos, 2.35, true)
			ScreenShake.add_trauma_at(0.32, slam_pos, 9.0, 26.0)
			CombatFx.spawn_hit(slam_pos + Vector3.UP * 0.35, -w.aim, Color("#48f2e6"), 0.95)
			if is_instance_valid(_field.boss):
				_field.boss.play_sfx_at(&"p2_spirit_slash", slam_pos)
		ANIM.Event.SWORD_SLASH:
			_hits[1] += 1
			var cast_pos := point + w.aim * 1.15
			_projectiles.slash(cast_pos, w.aim, true, _data.p2_spirit_sword_wave_speed, _data)
			_projectiles.airburst(cast_pos + Vector3.UP * 0.65, w.aim, 2.15)
			CombatFx.spawn_hit(cast_pos + Vector3.UP * 0.65, -w.aim, Color("#48f2e6"), 0.90)
			if is_instance_valid(_field.boss):
				_field.boss.play_sfx_at(&"p2_spirit_slash_v2", cast_pos)
		ANIM.Event.SWORD_LAND:
			_hits[2] += 1
			var radius := _data.p2_spirit_sword_plunge_radius
			_projectiles.impact(w.point, radius * 1.25, true)
			ScreenShake.add_trauma_at(0.42, w.point, 10.0, 28.0)
			CombatFx.spawn_hit(w.point + Vector3.UP * 0.4, Vector3.UP, Color("#48f2e6"), 1.15)
			_field.damage_sphere(w.point + Vector3.UP * 0.65, radius, damage, 9.5, w.point)
			if is_instance_valid(_field.boss):
				_field.boss.play_sfx_at(&"p2_sword_plunge", w.point)
		ANIM.Event.SPEAR_LAUNCH:
			var tip_launch := point + w.aim * (w.reach * w.scale_factor * 0.5)
			_projectiles.airburst(tip_launch, w.aim, 2.45)
			ScreenShake.add_trauma_at(0.24, tip_launch, 8.0, 24.0)
			if is_instance_valid(_field.boss):
				_field.boss.play_sfx_at(&"p2_spear_dash", tip_launch)
		ANIM.Event.SPEAR_DASH, ANIM.Event.SPEAR_WALL:
			if not w.damage_done:
				var tip := point + w.aim * (w.reach * w.scale_factor * 0.58)
				tip.y = _field.arena_center.y + 0.78
				w.damage_done = _field.damage_sphere(tip, 1.35, damage, 9.5, tip - w.aim) > 0
			if event == ANIM.Event.SPEAR_WALL:
				_hits[3] += 1
				var radius := _data.p2_spirit_spear_wall_blast_radius
				_projectiles.wall_splash(w.wall_point, w.wall_inward, 4.6, true)
				_projectiles.impact(w.wall_point, radius * 1.28, true)
				_projectiles.airburst(w.wall_point + Vector3.UP * 1.0 + w.wall_inward * 0.25, w.wall_inward, radius * 0.95)
				ScreenShake.add_trauma_at(0.38, w.wall_point, 10.0, 30.0)
				CombatFx.spawn_hit(w.wall_point + Vector3.UP * 1.0, w.wall_inward, Color("#48f2e6"), 1.25)
				if is_instance_valid(_field.boss):
					_field.boss.play_sfx_at(&"wall_wind_blast", w.wall_point, -1.0)
				if not w.damage_done:
					_field.damage_sphere(w.wall_point, radius, damage, 10.5, w.wall_point)
		ANIM.Event.ARROW_RELEASE:
			_projectiles.fire_arrow(w.release_position, w.aim, _data.p2_spirit_arrow_speed, _data.p2_spirit_arrow_scale)
			if is_instance_valid(_field.boss):
				_field.boss.stop_sfx(&"p2_bow_draw")
				_field.boss.play_sfx_at(&"p2_bow_release", w.release_position)
			_hits[4] += 1
			arrow_released.emit(_round)
			if _round < _data.p2_spirit_round_count:
				_begin_round()


func _target(margin: float = 0.45) -> Vector3:
	var player := _field.boss.target as Node3D
	return _field.clamp_to_arena(player.global_position, margin) if is_instance_valid(player) else _field.arena_center


func _sync_mist() -> void:
	_mist_mat.set_shader_parameter(&"alpha_mult", _mist_alpha)
	_mist_mat.set_shader_parameter(&"reveal_radius", _reveal)
	_mist_mat.set_shader_parameter(&"hole_0", _holes[0])
	_mist_mat.set_shader_parameter(&"hole_1", _holes[1])
	_mist_mat.set_shader_parameter(&"hole_2", _holes[2])
	_mist_mat.set_shader_parameter(&"hole_3", _holes[3])
