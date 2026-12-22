extends EnemyState
## Trạng thái gầm chuyển pha của Phong Tê Cổ Đại:
## - KHÔNG zoom camera, KHÔNG khóa di chuyển player.
## - Nếu pha mới yêu cầu tua ngược cột (Pha 3) và có cột đang vỡ: tua toàn bộ mảnh vỡ ghép lại nguyên dạng trước.
## - Sau đó chạy animation `shout` kèm VFX sóng xung kích theo màu pha mới, đẩy lùi player ra xa (0 sát thương).
## - Vừa dứt tiếng gầm thì lập tức tung đòn húc đầu tiên của pha mới.

enum Step { REWIND_PILLARS, ROAR }

const SHOUT_ANIM := &"shout"
const SHOUT_SPEED: float = 1.95
const RING_TIMES: Array[float] = [0.06, 0.28, 0.56]
const PUSH_PRIMARY_TIME: float = 0.08
const PUSH_BACKUP_TIME: float = 0.28
const PUSH_BACKUP_DIST: float = 6.5

var _rhino: WindRhino
var _phase_data: WindRhinoPhaseData
var _step: Step = Step.ROAR
var _timer: float = 0.0
var _wait_duration: float = 0.85
var _shout_duration: float = 1.15
var _rings_emitted: int = 0
var _pushed_primary: bool = false
var _pushed_backup: bool = false


func enter(_previous: StringName) -> void:
	_rhino = enemy as WindRhino
	_phase_data = _rhino.get_active_phase()
	_timer = 0.0
	_rings_emitted = 0
	_pushed_primary = false
	_pushed_backup = false

	_rhino.stop_sfx(&"charge_windup")
	_rhino.stop_sfx(&"charge_rush")
	_rhino.fx.hide_telegraph()
	_rhino.vfx.set_charge_vfx_active(false)
	if _rhino.hitbox.is_active():
		_rhino.hitbox.deactivate()
	_rhino.hurtbox.invulnerable = true
	_rhino.velocity.x = 0.0
	_rhino.velocity.z = 0.0

	if _rhino.has_target():
		var toward := (_rhino.target.global_position - _rhino.global_position).slide(Vector3.UP)
		if toward.length_squared() > 0.001:
			_rhino.face_instantly(toward.normalized())

	var anim := _rhino.animation_player()
	var raw_len := anim.get_animation(SHOUT_ANIM).length if anim.has_animation(SHOUT_ANIM) else 2.2
	_shout_duration = clampf(raw_len / SHOUT_SPEED, 1.0, 2.0)

	var should_rewind := _phase_data != null and _phase_data.rewind_pillars_on_enter
	var has_broken := _rhino.pillars != null and _rhino.pillars.has_broken_pillars()
	var windup_delay := _phase_data.roar_windup_delay if _phase_data != null else 0.0

	if should_rewind and has_broken:
		_step = Step.REWIND_PILLARS
		_wait_duration = maxf(_phase_data.rewind_duration, 0.3)
		_rhino.play_action(&"Eats", 1.25, 0.1)
		_rhino.play_sfx(&"pillar_rewind")
		_rhino.pillars.rewind_all_broken(_wait_duration, _phase_data.vfx_primary)
		_rhino.vfx.set_charge_intensity(0.65)
	elif should_rewind and windup_delay > 0.0:
		_step = Step.REWIND_PILLARS
		_wait_duration = windup_delay
		_rhino.play_action(&"Eats", 1.4, 0.1)
		_rhino.vfx.set_charge_intensity(0.55)
	else:
		_begin_roar()


func exit() -> void:
	if _rhino == null:
		return
	_rhino.stop_sfx(&"roar")
	_rhino.hurtbox.invulnerable = false
	_rhino.vfx.set_charge_intensity(0.0)


func physics_update(delta: float) -> void:
	_rhino.apply_gravity(delta)
	_rhino.velocity.x = 0.0
	_rhino.velocity.z = 0.0
	_rhino.move_and_slide()
	_timer += delta

	match _step:
		Step.REWIND_PILLARS:
			var u := clampf(_timer / maxf(_wait_duration, 0.05), 0.0, 1.0)
			_rhino.vfx.set_charge_intensity(lerpf(0.55, 1.25, u))
			if _timer >= _wait_duration:
				_begin_roar()

		Step.ROAR:
			while _rings_emitted < RING_TIMES.size() and _timer >= RING_TIMES[_rings_emitted]:
				_emit_roar_ring(_rings_emitted)
				_rings_emitted += 1

			if not _pushed_primary and _timer >= PUSH_PRIMARY_TIME:
				_pushed_primary = true
				_trigger_push()
			elif not _pushed_backup and _timer >= PUSH_BACKUP_TIME:
				_pushed_backup = true
				if _rhino.distance_to_target() < PUSH_BACKUP_DIST:
					_trigger_push()

			var glow := sin(clampf(_timer / _shout_duration, 0.0, 1.0) * PI)
			_rhino.vfx.set_charge_intensity(0.45 + 1.15 * glow)

			if _timer >= _shout_duration:
				_finish_roar()


func _begin_roar() -> void:
	_step = Step.ROAR
	_timer = 0.0
	_rings_emitted = 0
	_rhino.apply_current_phase_visuals()
	_rhino.play_action(SHOUT_ANIM, SHOUT_SPEED, 0.08)
	var vol_boost := 1.5 if (_phase_data != null and _phase_data.phase_number >= 3) else 0.6
	_rhino.play_sfx(&"roar", vol_boost)
	ScreenShake.add_trauma(0.45)

	var primary := _phase_data.vfx_primary if _phase_data != null else Color(0.14, 0.94, 0.96, 1.0)
	var core := _phase_data.vfx_core if _phase_data != null else Color(0.96, 1.0, 1.0, 1.0)
	var burst_origin := _rhino.global_position + _rhino.forward_flat() * 1.3 + Vector3.UP * 1.25
	_rhino.fx.spawn_wall_impact_explosion(burst_origin, _rhino.forward_flat(), primary, core)
	_rhino.fx.spawn_wind_shard_burst(burst_origin, Vector3.UP, 16, 13.5, 0.55, primary, 1.25, 1.8)


func _emit_roar_ring(index: int) -> void:
	var primary := _phase_data.vfx_primary if _phase_data != null else Color(0.14, 0.94, 0.96, 1.0)
	var core := _phase_data.vfx_core if _phase_data != null else Color(0.96, 1.0, 1.0, 1.0)
	var col_a := primary if index % 2 == 0 else core
	var col_b := core if index % 2 == 0 else primary
	var speed := 21.0 + float(index) * 3.0
	var max_rad := 14.5 + float(index) * 2.5
	# Vòng sóng âm đẩy lùi hoàn toàn không gây sát thương (damage = 0, knockback = 0; lực đẩy xử lý riêng).
	_rhino.fx.spawn_shockwave_ring(
		_rhino.global_position + Vector3(0.0, 0.55, 0.0),
		1.2, max_rad, speed, 1.05, 1.55, 0, 0.0, col_a, col_b
	)
	if index == 0:
		_rhino.fx.spawn_shockwave_ring(
			_rhino.global_position + Vector3(0.0, 0.12, 0.0),
			1.4, max_rad + 2.0, speed + 4.0, 1.2, 0.85, 0, 0.0, col_b, col_a
		)


func _trigger_push() -> void:
	var radius := _phase_data.roar_push_radius if _phase_data != null else 26.0
	var speed := _phase_data.roar_push_speed if _phase_data != null else 24.0
	_rhino.push_player_away(radius, speed)


func _finish_roar() -> void:
	_rhino.hurtbox.invulnerable = false
	_rhino.vfx.set_charge_intensity(0.0)
	if _rhino.is_previewing_move():
		_rhino.complete_skill(null, true, true)
		return
	if not _rhino.begin_charge_attack():
		state_machine.transition_to(&"RhinoRestWalk")
