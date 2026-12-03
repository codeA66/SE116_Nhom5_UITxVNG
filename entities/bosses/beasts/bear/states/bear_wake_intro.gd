extends EnemyState
## Cảnh mở màn đặc trưng của Vân Hùng Linh Thủ: ngồi thiền tĩnh tại (Bear_Sit) -> 4 trống gió Fujin sáng dần ->
## đứng dậy gầm thức tỉnh (Bear_Buff) kèm vòng mây gió mở màn!

enum Stage { MEDITATE, AWAKEN }

var _bear: WindBear
var _stage: Stage = Stage.MEDITATE
var _timer: float = 0.0


func enter(_previous: StringName) -> void:
	_bear = enemy as WindBear
	_stage = Stage.MEDITATE
	_timer = 0.0
	_bear.velocity = Vector3.ZERO
	_bear.play_action(&"Bear_Sit", 0.9, 0.12)
	_bear.vfx.set_fujin_charge(0.15)


func exit() -> void:
	if _bear != null:
		_bear.vfx.set_roar_vortex_active(false)
		_bear.vfx.set_fujin_charge(0.0)


func physics_update(delta: float) -> void:
	_bear.apply_gravity(delta)
	_bear.velocity.x = 0.0
	_bear.velocity.z = 0.0
	_bear.move_and_slide()
	_timer += delta

	match _stage:
		Stage.MEDITATE:
			var u := clampf(_timer / 1.15, 0.0, 1.0)
			_bear.vfx.set_fujin_charge(lerpf(0.15, 1.35, u))
			if _timer >= 1.15:
				_stage = Stage.AWAKEN
				_timer = 0.0
				_bear.play_action(&"Bear_Buff", 1.05, 0.16)
				_bear.vfx.set_roar_vortex_active(true)
				ScreenShake.add_trauma(0.24)
				_bear.fx.spawn_impact_burst(_bear.global_position, 10, 5.5, 0.50, Color(0.86, 0.98, 0.96), 0.95, 0.9)
				_bear.fx.spawn_shockwave_ring(
					_bear.global_position, 1.5, 7.5, 10.5, 0.85, 0.9,
					0, 0.0, Color(0.14, 0.92, 0.82, 1.0), Color(0.98, 0.90, 0.56, 1.0)
				)
		Stage.AWAKEN:
			if _timer >= 1.55:
				_bear.vfx.set_roar_vortex_active(false)
				_bear.vfx.set_fujin_charge(0.0)
				_bear.finish_special_state()
