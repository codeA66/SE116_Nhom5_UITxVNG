extends WildSkillAttack
## Lao chém một nhịp trên clip in-place: lấy đà (bám hướng rồi chốt, đường sáng báo hướng) -> DashStart lao trong
## dash_time -> HitStart..HitEnd bật hitbox quét -> ghìm thấp tới RecoveryEnd. Mọi mốc đọc từ DashSlashSkillData.
## Chém hụt mà skill có follow_up thì nối ngay sang state của đòn đó.

## Sai số khi coi quãng còn lại là hết (m)
const STOP_EPSILON := 0.001
## Chặn chia cho 0 khi dash_time bị chỉnh về 0
const MIN_DASH_TIME := 0.001
## Lưới an toàn: cho lao lâu hơn dash_time chừng này (s) khi bị cản, phòng kẹt
const DASH_TIMEOUT_EXTRA := 0.1
## Tia dò sàn bắt đầu cao hơn chân chừng này (m) để không lọt dưới mặt sàn
const PROBE_LIFT := 0.5

@export_group("Nodes")
@export var telegraph: DashTelegraph
@export var trail: DashTrail
## Chỗ cắm tiếng nổ lúc HitStart: stream trống thì bỏ qua
@export var hit_sfx: AudioStreamPlayer3D

var _dash: DashSlashSkillData
var _direction: Vector3
var _locked: bool = false
var _dashing: bool = false
var _dash_done: bool = false
var _dash_distance: float = 0.0
var _dash_speed: float = 0.0
var _dash_clock: float = 0.0
var _traveled: float = 0.0
var _last_position: Vector3
var _dash_from: Vector3
var _landed: bool = false
var _follow_up: ProjectileSkillData
var _ground_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()


func enter(previous: StringName) -> void:
	super(previous)
	_dash = _skill as DashSlashSkillData
	assert(_dash != null, "DashSlash cần DashSlashSkillData")
	_locked = false
	_dashing = false
	_dash_done = false
	_landed = false
	_follow_up = null
	_direction = _facing
	_dash_distance = _plan_distance()
	_ground_query.collision_mask = _dash.ground_mask
	_ground_query.exclude = [_actor.get_rid()]
	if not _actor.hitbox.hit.is_connected(_on_hit):
		_actor.hitbox.hit.connect(_on_hit)


func exit() -> void:
	if _actor.hitbox.hit.is_connected(_on_hit):
		_actor.hitbox.hit.disconnect(_on_hit)
	if telegraph:
		telegraph.hide_line()
	super()
	# complete_skill vừa xoá pending_skill: gắn đòn nối lại để state kế tiếp đọc được
	if _follow_up != null:
		_actor.pending_skill = _follow_up


func physics_update(delta: float) -> void:
	var previous: float = _elapsed
	_elapsed += delta * _speed_scale
	_actor.apply_gravity(delta)
	if _elapsed < _skill.windup_end:
		_update_windup(delta)
	elif not _dash_done:
		if not _dashing:
			_begin_dash()
		if _dashing:
			_update_dash(delta)
	else:
		_actor.velocity.x = 0.0
		_actor.velocity.z = 0.0
	_update_hit(previous)
	if _elapsed >= _skill.duration:
		_finish()


func _update_windup(delta: float) -> void:
	_actor.velocity.x = 0.0
	_actor.velocity.z = 0.0
	if not _locked:
		if _elapsed < clampf(_dash.track_time, 0.0, _skill.windup_end) and _actor.has_target():
			_actor.face_direction(_actor.direction_to_target(), delta)
			_direction = _actor.get_facing_direction()
			_dash_distance = _plan_distance()
		else:
			_lock()
	if telegraph:
		telegraph.show_line(_actor.global_position, _direction, _dash_distance, _locked)


## Chốt hướng và quãng lao: từ đây player chỉ còn phản xạ để né
func _lock() -> void:
	_locked = true
	_direction = _actor.get_facing_direction()
	_facing = _direction
	_dash_distance = _plan_distance()


func _plan_distance() -> float:
	var distance: float = _actor.distance_to_target() if _actor.has_target() else 0.0
	return clampf(distance - _dash.stop_distance, 0.0, _dash.dash_max_distance)


func _begin_dash() -> void:
	if not _locked:
		_lock()
	if telegraph:
		telegraph.hide_line()
	if _dash_distance <= STOP_EPSILON:
		_dash_done = true
		return
	_dashing = true
	_traveled = 0.0
	_dash_clock = 0.0
	_dash_from = _actor.global_position
	_last_position = _dash_from
	_dash_speed = _dash_distance / maxf(_dash.dash_time, MIN_DASH_TIME)


func _update_dash(delta: float) -> void:
	_dash_clock += delta
	# Đo bằng độ dời thật vì tường có thể chặn giữa chừng
	var moved: Vector3 = _actor.global_position - _last_position
	moved.y = 0.0
	_traveled += moved.length()
	_last_position = _actor.global_position
	var allowed: float = _dash_distance - _traveled
	if _actor.has_target():
		allowed = minf(allowed, _actor.distance_to_target() - _dash.stop_distance)
	var timeout: float = _dash.dash_time + DASH_TIMEOUT_EXTRA
	if allowed <= STOP_EPSILON or _actor.is_on_wall() or _dash_clock >= timeout or _ledge_ahead():
		_end_dash()
		return
	# Không vượt quãng còn lại trong một frame
	var speed: float = minf(_dash_speed, allowed / delta)
	_actor.velocity.x = _direction.x * speed
	_actor.velocity.z = _direction.z * speed


func _end_dash() -> void:
	_dashing = false
	_dash_done = true
	_actor.velocity.x = 0.0
	_actor.velocity.z = 0.0
	if trail:
		trail.show_trail(_dash_from, _actor.global_position)


func _update_hit(previous: float) -> void:
	if not _hit_started and _elapsed >= _skill.active_start and _elapsed < _skill.active_end:
		_hit_started = true
		_actor.hitbox.activate(_skill, (_skill.active_end - _skill.active_start) / _speed_scale)
		if hit_sfx and hit_sfx.stream:
			hit_sfx.play()
	if _elapsed >= _skill.active_end and previous < _skill.active_end and _actor.hitbox.is_active():
		_actor.hitbox.deactivate()


func _finish() -> void:
	_completed = true
	if _dashing:
		_end_dash()
	if not _landed and _dash.follow_up != null and _actor.has_target():
		_follow_up = _dash.follow_up
		state_machine.transition_to(_follow_up.state)
		return
	state_machine.transition_to(&"Watch" if _actor.data.attack_cooldown > 0.0 else _actor.chase_state)


func _ledge_ahead() -> bool:
	var ahead: Vector3 = _actor.global_position + _direction * _dash.ledge_probe_ahead
	_ground_query.from = ahead + Vector3.UP * PROBE_LIFT
	_ground_query.to = ahead + Vector3.DOWN * _dash.ledge_probe_depth
	return _actor.get_world_3d().direct_space_state.intersect_ray(_ground_query).is_empty()


func _on_hit(_hurtbox: HurtboxComponent) -> void:
	_landed = true
