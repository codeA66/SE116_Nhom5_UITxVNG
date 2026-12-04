extends EnemyState
## Đòn trượt bụng, 3 pha trong một state: lấy đà (bám hướng rồi khoá hướng) -> trượt thẳng (hộp sát thương bật
## suốt pha, trượt xuyên qua mục tiêu, đụng tường thì dội theo góc phản xạ) -> đứng dậy (cửa sổ phản công).
## Thông số ở BellySlideData, sát thương ở EnemyData.attack. Mọi đường thoát đều qua exit() nên dọn dẹp một chỗ.

signal phase_started(phase: Phase)
## Phát mỗi lần dội tường; normal là pháp tuyến mặt tường (để gắn VFX / âm thanh)
signal bounced(normal: Vector3)

enum Phase { WINDUP, SLIDE, RECOVER }

## Sai số khi coi quãng còn lại là hết (m)
const STOP_EPSILON := 0.001
## Chặn chia cho 0 khi slide_speed bị chỉnh về 0
const MIN_SLIDE_SPEED := 0.01

@export var data: BellySlideData
@export_group("Nodes")
## Để co giãn clip theo thời gian lấy đà / đứng dậy trong data
@export var animation_player: AnimationPlayer
## Tia dò sàn phía trước (tắt, chỉ quét bằng force_raycast_update)
@export var ledge_probe: RayCast3D
## Chỗ cắm âm thanh: stream trống thì bỏ qua
@export var windup_sfx: AudioStreamPlayer3D
@export var slide_sfx: AudioStreamPlayer3D
@export var bounce_sfx: AudioStreamPlayer3D

var _phase: Phase = Phase.WINDUP
var _phase_time: float = 0.0
var _direction: Vector3 = Vector3.FORWARD
var _direction_locked: bool = false
var _speed: float = 0.0
var _traveled: float = 0.0
var _last_position: Vector3
var _bounces: int = 0
var _windup_time: float = 0.0
var _track_time: float = 0.0


func _ready() -> void:
	super()
	assert(data != null, "BellySlide chưa gán BellySlideData")
	if ledge_probe:
		ledge_probe.add_exception(enemy)
		ledge_probe.enabled = false


func enter(_previous: StringName) -> void:
	_direction_locked = false
	_bounces = 0
	_windup_time = maxf(data.windup_time, 0.0)
	_track_time = clampf(data.track_time, 0.0, _windup_time)
	var to_target := enemy.direction_to_target()
	if not to_target.is_zero_approx():
		enemy.face_instantly(to_target)
	_direction = enemy.get_facing_direction()
	enemy.velocity.x = 0.0
	enemy.velocity.z = 0.0
	_enter_phase(Phase.WINDUP)
	_play_fitted(data.windup_animation, _windup_time)
	_play_sfx(windup_sfx)


func exit() -> void:
	enemy.hitbox.deactivate()
	enemy.hitbox.set_reach(enemy.data.hitbox_reach)
	enemy.start_attack_cooldown()


func physics_update(delta: float) -> void:
	_phase_time += delta
	match _phase:
		Phase.WINDUP:
			_update_windup(delta)
		Phase.SLIDE:
			_update_slide(delta)
		Phase.RECOVER:
			_update_recover(delta)


# ---------- Pha ----------

func _enter_phase(phase: Phase) -> void:
	_phase = phase
	_phase_time = 0.0
	phase_started.emit(phase)


func _update_windup(delta: float) -> void:
	enemy.apply_gravity(delta)
	enemy.move_toward_direction(Vector3.ZERO, delta)
	if not _direction_locked:
		if _phase_time < _track_time:
			enemy.face_direction(enemy.direction_to_target(), delta)
		else:
			_lock_direction()
	if _phase_time >= _windup_time:
		_enter_slide()


## Chốt hướng trượt: từ đây người chơi chỉ còn phản xạ để né
func _lock_direction() -> void:
	_direction_locked = true
	_direction = enemy.get_facing_direction()


func _enter_slide() -> void:
	if not _direction_locked:
		_lock_direction()
	_speed = data.slide_speed
	# Tốc độ ~0 hoặc không có quãng: bỏ pha trượt thay vì đứng chờ hết giờ
	if _speed <= MIN_SLIDE_SPEED or data.slide_max_distance <= STOP_EPSILON:
		_enter_recover()
		return
	_enter_phase(Phase.SLIDE)
	_traveled = 0.0
	_last_position = enemy.global_position
	enemy.hitbox.set_reach(data.hit_reach)
	enemy.hitbox.activate(enemy.data.attack)
	enemy.play_action(data.slide_animation)
	_play_sfx(slide_sfx)


func _update_slide(delta: float) -> void:
	enemy.apply_gravity(delta)
	# Đo bằng độ dời thật, không phải speed * delta, vì tường có thể chặn giữa chừng
	var moved := enemy.global_position - _last_position
	moved.y = 0.0
	_traveled += moved.length()
	_last_position = enemy.global_position
	if _hit_wall() and not _bounce():
		_enter_recover()
		return
	var remaining := data.slide_max_distance - _traveled
	# Tính theo tốc độ hiện tại: sau khi dội tốc độ giảm nên cần thêm thời gian
	var timeout := data.slide_max_distance / maxf(_speed, MIN_SLIDE_SPEED) + data.slide_timeout_extra
	if remaining <= STOP_EPSILON or _phase_time >= timeout or _ledge_ahead():
		_enter_recover()
		return
	# Không vượt quãng còn lại trong một frame (tốc độ lớn không làm trượt quá)
	var speed := minf(_speed, remaining / delta)
	enemy.velocity.x = _direction.x * speed
	enemy.velocity.z = _direction.z * speed


func _enter_recover() -> void:
	_enter_phase(Phase.RECOVER)
	enemy.hitbox.deactivate()
	enemy.velocity.x = 0.0
	enemy.velocity.z = 0.0
	_play_fitted(data.recover_animation, data.recover_time)


func _update_recover(delta: float) -> void:
	enemy.apply_gravity(delta)
	enemy.move_toward_direction(Vector3.ZERO, delta)
	if _phase_time >= data.recover_time:
		state_machine.transition_to(enemy.chase_state if enemy.has_target() else IDLE)


# ---------- Va chạm ----------

## Lần di chuyển vừa rồi đâm vào tường theo hướng đang trượt (đang rời tường sau khi dội thì không tính)
func _hit_wall() -> bool:
	return enemy.is_on_wall() and _direction.dot(enemy.get_wall_normal()) < 0.0


## Dội theo góc phản xạ; trả false khi đã hết lượt dội
func _bounce() -> bool:
	if _bounces >= data.max_bounces:
		return false
	_bounces += 1
	var normal := enemy.get_wall_normal()
	normal.y = 0.0
	var reflected := _direction.bounce(normal.normalized())
	reflected.y = 0.0
	if reflected.is_zero_approx():
		return false
	_direction = reflected.normalized()
	_speed *= data.bounce_speed_scale
	enemy.face_instantly(_direction)
	bounced.emit(normal)
	_play_sfx(bounce_sfx)
	return true


func _ledge_ahead() -> bool:
	if not data.stop_at_ledge or ledge_probe == null:
		return false
	ledge_probe.force_raycast_update()
	return not ledge_probe.is_colliding()


# ---------- Hình / tiếng ----------

## Co giãn clip cho khớp thời gian của pha (thông số thời gian đổi thì animation tự theo)
func _play_fitted(anim_name: StringName, duration: float) -> void:
	var speed := 1.0
	if animation_player and animation_player.has_animation(anim_name) and duration > 0.0:
		speed = animation_player.get_animation(anim_name).length / duration
	enemy.play_action(anim_name, speed)


func _play_sfx(player: AudioStreamPlayer3D) -> void:
	if player and player.stream:
		player.play()
