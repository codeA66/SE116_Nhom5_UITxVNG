extends EnemyState
## Trạng thái gầm chuyển pha của Vân Hùng Linh Thủ:
## - KHÔNG zoom camera, KHÔNG khóa di chuyển player.
## - Miễn nhiễm sát thương trong lúc gầm ngắn (~1.25s).
## - Bung cột xoáy gió + sóng xung kích 0 sát thương + đẩy lùi player ra xa.
## - Dứt tiếng gầm thì tung ngay chiêu mở màn của pha mới.

const ROAR_ANIM := &"Bear_Buff"
const ROAR_SPEED: float = 1.65
const RING_TIMES: Array[float] = [0.12, 0.36, 0.64]
const PUSH_PRIMARY_TIME: float = 0.14
const PUSH_BACKUP_TIME: float = 0.36
const PUSH_BACKUP_DIST: float = 6.5

var _bear: WindBear
var _phase_data: WindBearPhaseData
var _timer: float = 0.0
var _roar_duration: float = 1.25
var _rings_emitted: int = 0
var _pushed_primary: bool = false
var _pushed_backup: bool = false


func enter(_previous: StringName) -> void:
	_bear = enemy as WindBear
	_phase_data = _bear.get_active_phase()
	_timer = 0.0
	_rings_emitted = 0
	_pushed_primary = false
	_pushed_backup = false

	_bear.stop_all_sfx()
	_bear.fx.hide_telegraph()
	if _bear.beam_fx != null:
		_bear.beam_fx.hide_all()
	if _bear.hitbox.is_active():
		_bear.hitbox.deactivate()
	_bear.set_airborne_player_passthrough(false)
	_bear.hurtbox.invulnerable = true
	_bear.velocity.x = 0.0
	_bear.velocity.z = 0.0

	if _bear.has_target():
		var d := (_bear.target.global_position - _bear.global_position).slide(Vector3.UP)
		if d.length_squared() > 0.001:
			_bear.face_instantly(d.normalized())

	var anim := _bear.animation_player()
	var raw_len := anim.get_animation(ROAR_ANIM).length if anim.has_animation(ROAR_ANIM) else 3.0
	_roar_duration = clampf(raw_len / ROAR_SPEED, 1.15, 1.75)
	_bear.play_action(ROAR_ANIM, ROAR_SPEED, 0.08)
	_bear.vfx.set_roar_vortex_active(true)
	_bear.vfx.set_fujin_charge(1.45)
	_bear.play_sfx(&"intro_roar", 1.8)
	ScreenShake.add_trauma(0.42)


func exit() -> void:
	if _bear == null:
		return
	_bear.hurtbox.invulnerable = false
	_bear.vfx.set_roar_vortex_active(false)
	_bear.vfx.set_fujin_charge(_bear.get_phase_idle_glow())


func physics_update(delta: float) -> void:
	_bear.apply_gravity(delta)
	_bear.velocity.x = 0.0
	_bear.velocity.z = 0.0
	_bear.move_and_slide()
	_timer += delta

	while _rings_emitted < RING_TIMES.size() and _timer >= RING_TIMES[_rings_emitted]:
		_emit_roar_ring(_rings_emitted)
		_rings_emitted += 1

	if not _pushed_primary and _timer >= PUSH_PRIMARY_TIME:
		_pushed_primary = true
		_trigger_push()
	elif not _pushed_backup and _timer >= PUSH_BACKUP_TIME:
		_pushed_backup = true
		if _bear.distance_to_target() < PUSH_BACKUP_DIST:
			_trigger_push()

	var glow := sin(clampf(_timer / _roar_duration, 0.0, 1.0) * PI)
	_bear.vfx.set_fujin_charge(maxf(_bear.get_phase_idle_glow(), 0.55 + 1.0 * glow))

	if _timer >= _roar_duration:
		_finish_roar()


func _emit_roar_ring(index: int) -> void:
	var is_p3 := _phase_data != null and _phase_data.phase_number >= 3
	var col_a := Color(1.0, 0.88, 0.42, 1.0) if (is_p3 and index % 2 == 0) else Color(0.16, 0.94, 0.84, 1.0)
	var col_b := Color(0.95, 1.0, 0.98, 1.0)
	_bear.fx.spawn_shockwave_ring(
		_bear.global_position + Vector3(0.0, 0.55, 0.0),
		1.35, 16.0 + float(index) * 2.5, 22.0 + float(index) * 3.0,
		1.0, 1.45, 0, 0.0, col_a, col_b
	)
	if index == 0:
		_bear.fx.spawn_wind_shard_burst(
			_bear.global_position + Vector3(0.0, 1.5, 0.0),
			Vector3.UP, 14, 12.0, 0.5, col_a, 1.25, 1.75
		)


func _trigger_push() -> void:
	var radius := _phase_data.roar_push_radius if _phase_data != null else 28.0
	var speed := _phase_data.roar_push_speed if _phase_data != null else 24.0
	_bear.push_player_away(radius, speed)


func _finish_roar() -> void:
	_bear.hurtbox.invulnerable = false
	_bear.vfx.set_roar_vortex_active(false)
	_bear.vfx.set_fujin_charge(_bear.get_phase_idle_glow())
	if _bear.is_previewing_move():
		_bear.complete_skill(null, true, true)
		return
	_bear.reset_phase_cooldowns()
	var opener := _bear.find_phase_opener_skill()
	if opener != null:
		_bear.begin_skill(opener)
	else:
		state_machine.transition_to(_bear.chase_state if _bear.has_target() else &"Idle")
