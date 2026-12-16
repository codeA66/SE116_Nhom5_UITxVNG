extends PlayerState
## Combo đánh thường. Dữ liệu từng đòn lấy từ player.get_weapon().combo (AttackData).
## Tốc độ chém (bùa...): mọi mốc trong AttackData tính theo "thời gian đòn"; thời gian đòn chạy nhanh hơn
## theo hệ số, nên hoạt ảnh, hitbox, cửa sổ combo và cancel đổi cùng tỉ lệ, đòn vẫn khớp hình.

## Chỉ số nhân tốc độ chém cận chiến (StatMultiplierEffect.stat). Cung không dùng
const MELEE_ATTACK_SPEED := &"melee_attack_speed"
const SWORD_COMBO_LOOP_LENGTH: StringName = &"sword_combo_loop_length"
const MIN_LOOP_LENGTH: int = 2
const SONG_TRAM_FX = preload("res://assets/vfx/shared/charms/song_tram/song_tram_slash.gd")

@export_group("Combat Feedback")
@export var song_tram_slash: SONG_TRAM_FX

var _combo_index: int = 0
var _elapsed: float = 0.0
## Hệ số tốc độ của đòn đang chém (1 = bình thường), chốt ở đầu mỗi đòn
var _speed: float = 1.0
var _attack: AttackData
var _lunge_direction: Vector3 = Vector3.ZERO
var _hitbox_used: bool = false
var _song_tram_glint_checked: bool = false
var _weapon: WeaponData
## Khoảng bật hitbox của đòn hiện tại (giây thực), lấy từ marker animation nếu có
var _active_start: float = 0.0
var _active_end: float = 0.0
## Mốc (giây trong đòn) bắt đầu bật lùi vì chém trúng; < 0 = đòn này chưa trúng
var _recoil_start: float = -1.0
## Nhát này đã nạp năng lượng chưa (một nhát trúng nhiều mục tiêu chỉ nạp một lần)
var _energy_gained: bool = false

## Nhớ nhát kế sau khi rời đòn: đang đi mà đòn bị hủy để chạy thì bấm tiếp vẫn nối combo
@onready var _combo: ComboTracker = $ComboTracker


func enter(_previous: StringName) -> void:
	_weapon = player.get_weapon()
	var loop_length: int = _get_sword_loop_length()
	var combo_size: int = loop_length if loop_length > 0 else _weapon.combo.size()
	_combo_index = _combo.peek_index(combo_size)
	# hit_applied thay vì hit: mục tiêu bất tử chặn đòn thì không nạp năng lượng, không bật lùi
	player.hitbox.hit_applied.connect(_on_hit)
	_start_attack(combo_size)


func exit() -> void:
	if song_tram_slash:
		song_tram_slash.cancel_anticipation()
	player.hitbox.deactivate()
	player.hitbox.hit_applied.disconnect(_on_hit)
	_combo.start_grace()


func physics_update(delta: float) -> void:
	_elapsed += delta * _speed
	player.apply_gravity(delta)
	_apply_movement(delta)
	_update_hitbox()

	# Animation cancel: từ cancel_start được hủy phần thu đòn bằng dash
	if _elapsed >= _attack.cancel_start and player.can_dash():
		player.hitbox.cancel()
		state_machine.transition_to(DASH)
		return
	# Cùng mốc với dash: hủy phần thu đòn bằng kỹ năng; skill mới tự có, bật/tắt bằng SkillData.cancels_attack
	if _elapsed >= _attack.cancel_start:
		var skill := player.get_ready_skill()
		if skill and skill.cancels_attack:
			player.hitbox.cancel()
			state_machine.transition_to(skill.state)
			return

	# Attack buffer nằm ở Player: bấm sớm trong lúc đòn chưa xong vẫn được ghi nhận
	if _elapsed >= _attack.combo_window_start and player.can_attack():
		var loop_length: int = _get_sword_loop_length()
		var combo_size: int = loop_length if loop_length > 0 else _weapon.combo.size()
		var next_index: int = _combo_index + 1
		if loop_length > 0 and next_index == loop_length:
			next_index = 0
		if next_index < combo_size:
			_combo_index = next_index
			_start_attack(combo_size)
			return

	var moving := not player.get_move_direction().is_zero_approx()
	# Giữ hướng đi (và không có lệnh chém đang chờ) thì bỏ phần thu đòn để chạy tiếp.
	# Lệnh chém đang chờ thì giữ nhịp đòn như lúc đứng yên, để vừa đi vừa chém không ra đòn nhanh hơn.
	# Không hủy trước khi hết active: đặt mốc quá sớm cũng không mất đòn
	var move_cancel_at := maxf(_attack.move_cancel_start, _active_end)
	var move_cancel := _attack.move_cancel_start >= 0.0 and _elapsed >= move_cancel_at and moving and not player.can_attack()
	if move_cancel or _elapsed >= _attack.duration:
		state_machine.transition_to(RUN if moving else IDLE)


func _get_sword_loop_length() -> int:
	if _weapon.slot != WeaponData.Slot.SWORD or _weapon.is_ranged():
		return 0
	var length: int = roundi(clampf(player.stats.get_bonus(SWORD_COMBO_LOOP_LENGTH), 0.0, float(_weapon.combo.size())))
	return length if length >= MIN_LOOP_LENGTH else 0


func _start_attack(combo_size: int) -> void:
	player.consume_attack_input()
	if song_tram_slash:
		song_tram_slash.cancel_anticipation()
	player.hitbox.deactivate()
	_attack = _weapon.combo[_combo_index]
	_combo.mark_started(_combo_index, combo_size)
	if not _weapon.is_ranged():
		player.hitbox.set_reach(_weapon.attack_range)
	_elapsed = 0.0
	_speed = 1.0 if _weapon.is_ranged() else maxf(player.stats.get_multiplier(MELEE_ATTACK_SPEED), 0.01)
	_hitbox_used = false
	_song_tram_glint_checked = false
	_recoil_start = -1.0
	_energy_gained = false

	# Chém theo con trỏ chuột giống Wind Blast; không có chuột (tay cầm, headless) thì theo phím + soft-lock
	_lunge_direction = player.get_mouse_aim_direction()
	if _lunge_direction.is_zero_approx():
		var input_direction := player.get_move_direction()
		var preferred := player.get_facing_direction() if input_direction.is_zero_approx() else input_direction.normalized()
		_lunge_direction = player.find_attack_direction(preferred)
	player.face_instantly(_lunge_direction)
	player.play_action(_attack.animation, _attack.anim_speed * _speed, _attack.blend_in)
	_resolve_active_window()


## Marker nằm trong thời gian clip: chia anim_speed ra giây thực. Thiếu marker thì dùng số trong AttackData
func _resolve_active_window() -> void:
	_active_start = _attack.active_start
	_active_end = _attack.active_end
	var speed := maxf(_attack.anim_speed, 0.001)
	var start_mark := player.get_action_marker_time(_attack.animation, _attack.hit_start_marker)
	var end_mark := player.get_action_marker_time(_attack.animation, _attack.hit_end_marker)
	if start_mark >= 0.0 and end_mark > start_mark:
		_active_start = start_mark / speed
		_active_end = end_mark / speed


func _apply_movement(delta: float) -> void:
	if player.root_locked():
		# Đang bị xích trói chân -> cho phép đánh tại chỗ nhưng tuyệt đối không rướng người về trước.
		player.velocity.x = 0.0
		player.velocity.z = 0.0
		return
	if _recoil_start >= 0.0:
		var recoil_t := (_elapsed - _recoil_start) / maxf(_attack.self_recoil_time, 0.001)
		_set_horizontal_velocity(-_lunge_direction * _attack.self_recoil_speed * maxf(1.0 - recoil_t, 0.0))
	elif _elapsed < _attack.lunge_time:
		_set_horizontal_velocity(_lunge_direction * _attack.lunge_speed)
	elif _attack.lunge_stop:
		# Phanh đều về 0 thay vì đứng khựng ngay: dừng gọn mà không bị giật
		var brake := 0.0
		if _attack.lunge_brake_time > 0.0:
			brake = clampf(1.0 - (_elapsed - _attack.lunge_time) / _attack.lunge_brake_time, 0.0, 1.0)
		_set_horizontal_velocity(_lunge_direction * _attack.lunge_speed * brake)
	else:
		player.move_toward_direction(Vector3.ZERO, delta)


func _set_horizontal_velocity(horizontal: Vector3) -> void:
	# Đòn nhanh hơn thì thời gian lao co lại: nhân vận tốc cùng hệ số để quãng lao / bật lùi giữ nguyên
	player.velocity.x = horizontal.x * _speed
	player.velocity.z = horizontal.z * _speed


func _update_hitbox() -> void:
	if _weapon.is_ranged():
		# Kiểm tra >= thay vì một cửa sổ hẹp: FPS thấp vẫn chỉ phóng đúng một tên.
		if not _hitbox_used and _elapsed >= _active_start:
			player.shoot_arrow(_weapon, _attack, _lunge_direction)
			_hitbox_used = true
		return
	if not _hitbox_used and not _song_tram_glint_checked and song_tram_slash:
		var lead: float = song_tram_slash.glint_lead
		if _elapsed >= maxf(_active_start - lead * _speed, 0.0):
			_song_tram_glint_checked = true
			if lead > 0.0 and _elapsed < _active_start and _combo_index < _get_sword_loop_length():
				song_tram_slash.anticipate_strike()
	var in_window := _elapsed >= _active_start and _elapsed < _active_end
	if in_window and not _hitbox_used:
		var active_time: float = (_active_end - _active_start) / _speed
		if song_tram_slash and _combo_index < _get_sword_loop_length():
			song_tram_slash.play_strike(player.global_position, _lunge_direction, player.hitbox.get_reach(), active_time, _combo_index % 2 != 0)
		player.hitbox.activate(_attack, active_time)
		_hitbox_used = true
		# Dùng chiều dài chuỗi gốc để nhát hai không thành đòn kết thúc của nguyên tố.
		player.notify_melee_active(_attack, _combo_index, _weapon.combo.size(), _lunge_direction, active_time)
	elif not in_window and player.hitbox.is_active():
		player.hitbox.deactivate()


func _on_hit(_target: HurtboxComponent) -> void:
	# Đánh thường trúng thì nạp năng lượng, mỗi nhát một lần dù trúng bao nhiêu mục tiêu
	if not _energy_gained:
		_energy_gained = true
		player.energy.gain_from_hit()
	# Trúng nhiều mục tiêu trong một nhát chỉ bật lùi một lần
	if _attack.self_recoil_speed > 0.0 and _recoil_start < 0.0:
		_recoil_start = _elapsed
