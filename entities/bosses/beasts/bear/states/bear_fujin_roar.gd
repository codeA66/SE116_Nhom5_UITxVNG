extends EnemyState
## Chiêu 2 Vân Hùng Linh Thủ: Gầm Bão Fujin (Fujin Typhoon Roar).
## 1) Anticipation: 4 trống gió Fujin & tràng hạt ngọc bừng sáng vàng-ngọc, vòng tròn cảnh báo lấp đầy dần
## 2) Active: đứng rướn người gầm vang (Bear_Buff), dựng cột xoáy quanh thân và bung chuỗi vòng bão đồng tâm (nhảy qua/dash xuyên)!
## 3) Recover: thu cột xoáy và hạ người tạo khoảng trống phản công.

enum Phase { ANTICIPATION, ROAR, RECOVER }

var _bear: WindBear
var _skill: WindBeastSkill
var _phase: Phase = Phase.ANTICIPATION
var _timer: float = 0.0
var _rings_emitted: int = 0
var _ring_timer: float = 0.0


func enter(_previous: StringName) -> void:
	_bear = enemy as WindBear
	_skill = _bear.pending_skill as WindBeastSkill
	if _skill == null:
		state_machine.transition_to(&"Idle")
		return
	_phase = Phase.ANTICIPATION
	_timer = 0.0
	_rings_emitted = 0
	_ring_timer = 0.0
	_bear.velocity.x = 0.0
	_bear.velocity.z = 0.0
	if _bear.has_target():
		var d := (_bear.target.global_position - _bear.global_position).slide(Vector3.UP)
		if d.length_squared() > 0.001:
			_bear.face_instantly(d.normalized())

	_bear.play_action(_skill.anticipation_animation if not _skill.anticipation_animation.is_empty() else &"Bear_IdleCombat", 1.0, 0.12)
	_bear.fx.show_telegraph_circle(
		_bear.global_position, _skill.area_radius,
		_skill.vfx_color_primary, _skill.vfx_color_secondary
	)
	_bear.vfx.set_fujin_charge(0.45)


func exit() -> void:
	if _bear == null:
		return
	_bear.fx.hide_telegraph()
	_bear.vfx.set_roar_vortex_active(false)
	_bear.vfx.set_fujin_charge(0.0)


func physics_update(delta: float) -> void:
	_bear.apply_gravity(delta)
	_bear.velocity.x = 0.0
	_bear.velocity.z = 0.0
	_bear.move_and_slide()

	var pace := _bear.pace_scale()
	_timer += delta

	match _phase:
		Phase.ANTICIPATION:
			var dur := maxf(_skill.anticipation_time / pace, 0.25)
			var u := clampf(_timer / dur, 0.0, 1.0)
			_bear.fx.set_telegraph_progress(u)
			_bear.vfx.set_fujin_charge(lerpf(0.45, 1.45, u))
			if _timer >= dur:
				_begin_roar()

		Phase.ROAR:
			var active_dur := maxf(_skill.active_time / pace, 0.75)
			var total_rings := maxi(_skill.wave_count, 1)
			var interval := maxf(_skill.wave_interval / pace, 0.18)
			_ring_timer += delta
			if _rings_emitted < total_rings and (_rings_emitted == 0 or _ring_timer >= interval):
				_ring_timer = 0.0
				_emit_typhoon_ring(_rings_emitted)
				_rings_emitted += 1
			if _timer >= active_dur and _rings_emitted >= total_rings:
				_begin_recover()

		Phase.RECOVER:
			var rec_dur := maxf(_skill.recover_time / pace, 0.28)
			_bear.vfx.set_fujin_charge(lerpf(1.0, 0.0, clampf(_timer / rec_dur, 0.0, 1.0)))
			if _timer >= rec_dur:
				_bear.complete_skill(_skill, true)
				if not _bear.is_previewing_move():
					state_machine.transition_to(_bear.chase_state if _bear.has_target() else &"Idle")


func _begin_roar() -> void:
	_phase = Phase.ROAR
	_timer = 0.0
	_ring_timer = 0.0
	_bear.fx.hide_telegraph()
	_bear.vfx.set_roar_vortex_active(true)
	_bear.play_action(_skill.animation if not _skill.animation.is_empty() else &"Bear_Buff", _skill.anim_speed * _bear.pace_scale(), 0.08)
	_bear.fx.spawn_impact_burst(_bear.global_position, 10, 5.8, 0.46, _skill.vfx_color_secondary, 0.9, 1.2)


func _emit_typhoon_ring(index: int) -> void:
	ScreenShake.add_trauma(_skill.camera_trauma * (1.0 if index == 0 else 0.65))
	# Xen kẽ vòng vàng đền & vòng ngọc lam đúng phong cách trống gió Fujin!
	var col_a := _skill.vfx_color_primary if index % 2 == 0 else _skill.vfx_color_secondary
	var col_b := _skill.vfx_color_secondary if index % 2 == 0 else _skill.vfx_color_primary
	_bear.fx.spawn_shockwave_ring(
		_bear.global_position,
		1.55, _skill.area_radius, _skill.wave_speed,
		_skill.ring_thickness, _skill.wave_height,
		_skill.damage, _skill.push_force, col_a, col_b
	)


func _begin_recover() -> void:
	_phase = Phase.RECOVER
	_timer = 0.0
	_bear.vfx.set_roar_vortex_active(false)
	_bear.play_anim(&"Idle")
