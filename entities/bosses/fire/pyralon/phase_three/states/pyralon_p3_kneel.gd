extends EnemyState
## Đáp xuống khuỵu gối (Royal Guard) giữa các đòn Phase 3:
## - Mở hurtbox nhận sát thương trong tối đa 3.0 giây, chặn cứng tối đa 5 dmg mỗi lượt khuỵu.
## - Khi ăn đủ 5 dmg HOẶC hết 3.0 giây (nếu còn sống): bật bất tử ngay, phát sóng đẩy lùi kiểu Resonance Slam
##   và chuyển sang chiêu Phase 3 kế tiếp theo thứ tự (không lặp lại chiêu cũ).
## - Nếu nhận đòn kết liễu về 0 HP -> đi thẳng vào PyralonTrueDeath, không đẩy lùi.

enum Stage { DESCEND, KNEELING, REPEL_EXIT }

const KNEEL_OPEN_PROGRESS: float = 0.84
const REPEL_POST_DELAY: float = 0.35

var _bird: Pyralon
var _animator: AnimationPlayer
var _stage: Stage = Stage.DESCEND
var _timer: float = 0.0
var _damage_budget: int = 0
var _modifier_registered: bool = false
var _hurt_connected: bool = false
var _damage_modifier: Callable
var _from_ground: bool = false


func _ready() -> void:
	super()
	_bird = enemy as Pyralon
	_animator = _bird.animation_player()
	_damage_modifier = Callable(self, "_clamp_kneel_damage")


func enter(previous: StringName) -> void:
	_bird = enemy as Pyralon
	_animator = _bird.animation_player()
	_stage = Stage.DESCEND
	_timer = 0.0
	_damage_budget = 0
	_from_ground = (previous == &"PyralonP3SolarSwoop")
	_bird.hitbox.cancel()
	_bird.velocity = Vector3.ZERO
	_bird.hurtbox.invulnerable = true
	if _bird.phase_three != null and not _bird.phase_three.is_in_phase_three:
		_bird.phase_three.set_phase_three_form(true, true)

	if _from_ground:
		_bird.set_air_pose(false)
		_bird.global_position = _bird.field.floor_at(_bird.global_position)
		_animator.speed_scale = 1.0
		_animator.play(PyralonPhaseThreeRig.GROUND_KNEEL, 0.10)
		_bird.play_sfx(&"p3_kneel_descend", 0.0, 1.0, 0.0, false)
	else:
		_bird.lock_p3_gate_facing()
		var speed := maxf(_bird.profile.phase_three_kneel_descend_speed, 0.5)
		_animator.speed_scale = speed
		_animator.play(PyralonPhaseThreeRig.DESCEND_KNEEL, 0.10)
		_bird.play_sfx(&"p3_kneel_descend", 0.0, 1.0, 0.0, false)


func exit() -> void:
	_unregister_damage_clamp()
	_bird.set_air_pose(false)
	if _animator != null:
		_animator.speed_scale = 1.0
	if not _bird.is_dead():
		_bird.hurtbox.invulnerable = false


func physics_update(delta: float) -> void:
	_timer += delta
	_bird.velocity.x = 0.0
	_bird.velocity.z = 0.0
	if not _from_ground:
		_bird.lock_p3_gate_facing()
	_bird.pose.update_bones()
	if _bird.phase_three != null:
		_bird.phase_three.sync_aura()

	match _stage:
		Stage.DESCEND:
			if _from_ground:
				_bird.apply_gravity(delta)
				_bird.set_air_pose(false)
				_bird.hurtbox.invulnerable = true
				if _timer >= PyralonPhaseThreeRig.GROUND_KNEEL_LEN * 0.85:
					_enter_kneeling()
			else:
				var speed := maxf(_bird.profile.phase_three_kneel_descend_speed, 0.5)
				var clip_dur := PyralonPhaseThreeRig.DESCEND_KNEEL_LEN / speed
				var progress := clampf(_timer / maxf(clip_dur, 0.25), 0.0, 1.0)
				if progress < 0.54:
					_bird.velocity.y = 0.0
					_bird.set_air_pose(true)
					_bird.hurtbox.invulnerable = true
				else:
					_bird.apply_gravity(delta)
					_bird.set_air_pose(false)
					_bird.hurtbox.invulnerable = true
				if progress >= KNEEL_OPEN_PROGRESS:
					_enter_kneeling()
		Stage.KNEELING:
			_bird.apply_gravity(delta)
			if _timer >= maxf(_bird.profile.phase_three_kneel_duration, 0.4):
				_enter_repel_exit()
		Stage.REPEL_EXIT:
			_bird.apply_gravity(delta)
			if _timer >= REPEL_POST_DELAY:
				_bird.launch_next_p3_move()


func _enter_kneeling() -> void:
	_stage = Stage.KNEELING
	_timer = 0.0
	_bird.set_air_pose(false)
	_bird.global_position = _bird.field.floor_at(_bird.global_position)
	_damage_budget = mini(maxi(1, _bird.profile.phase_three_kneel_damage_cap), maxi(0, _bird.health.current_health))
	_register_damage_clamp()
	_bird.hurtbox.invulnerable = false


func _register_damage_clamp() -> void:
	if not _modifier_registered:
		HurtboxComponent.add_damage_modifier(_damage_modifier)
		_modifier_registered = true
	if _bird.hurtbox != null and not _hurt_connected:
		if not _bird.hurtbox.hurt.is_connected(_on_kneel_hurt):
			_bird.hurtbox.hurt.connect(_on_kneel_hurt)
		_hurt_connected = true


func _unregister_damage_clamp() -> void:
	if _modifier_registered:
		HurtboxComponent.remove_damage_modifier(_damage_modifier)
		_modifier_registered = false
	if _hurt_connected and is_instance_valid(_bird) and _bird.hurtbox != null:
		if _bird.hurtbox.hurt.is_connected(_on_kneel_hurt):
			_bird.hurtbox.hurt.disconnect(_on_kneel_hurt)
		_hurt_connected = false


func _clamp_kneel_damage(hurtbox: HurtboxComponent, _info: DamageInfo, damage_taken: int) -> int:
	if hurtbox != _bird.hurtbox or _stage != Stage.KNEELING:
		return damage_taken
	return mini(damage_taken, maxi(0, _damage_budget))


func _on_kneel_hurt(_info: DamageInfo, damage_taken: int) -> void:
	if _stage != Stage.KNEELING or state_machine.current_state != self:
		return
	_damage_budget = maxi(0, _damage_budget - damage_taken)
	if _bird.health.is_dead() or _bird.health.current_health <= 0:
		_unregister_damage_clamp()
		return
	if _damage_budget <= 0:
		_enter_repel_exit()


func _enter_repel_exit() -> void:
	if _stage == Stage.REPEL_EXIT:
		return
	_stage = Stage.REPEL_EXIT
	_timer = 0.0
	_unregister_damage_clamp()
	_bird.hurtbox.invulnerable = true

	var cfg := _bird.profile
	var boss_floor := _bird.field.floor_at(_bird.global_position)
	_bird.play_sfx_at(&"p3_threshold_repel", boss_floor, 0.5, 1.0, 0.0, false)
	_bird.field.command_pulse(boss_floor)
	_bird.field.effect(PyralonFireFx.Kind.RESONANCE_WAVE, boss_floor, Vector3.ZERO, Vector2.ONE * minf(cfg.phase_three_repel_radius, 28.0), 0.72)
	_bird.field.push_target_outward(boss_floor, cfg.phase_three_repel_radius, cfg.phase_three_repel_push_speed)
	ScreenShake.add_trauma_at(0.55, boss_floor, 16.0, 36.0)

	_animator.speed_scale = 1.0
	_animator.play(PyralonPhaseThreeRig.IDLE_UPRIGHT, 0.14)
