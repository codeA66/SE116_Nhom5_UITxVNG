extends Node
## Demo quay video cho mentor: chém hình nộm, bấm F2 chọn "di chuyển NGẮT đòn" hoặc "di chuyển KHÔNG ngắt đòn",
## màn hình hiện thời gian bị khoá sau mỗi nhát của từng kiểu để so sánh.
## Chỉ đổi move_cancel_start của các AttackData đã nạp (trong bộ nhớ, trả lại khi thoát): không sửa file .tres,
## không sửa code game. Tự lưu bị ngắt và dùng thư mục save riêng nên không đụng save thật.
## Đo: từ lúc vung (melee_combo_swing) tới lúc rời state Attack hoặc tới nhát kế. Không có _process: chỉ nghe signal,
## Timer cập nhật nhát/giây vài lần mỗi giây.

const STORAGE: String = "user://test_move_cancel_demo/"
## move_cancel_start < 0 thì state Attack không cho di chuyển hủy đòn
const NO_MOVE_CANCEL: float = -1.0
const UNMEASURED: float = -1.0

@export var weapon: WeaponData
## Phím mở bảng chọn kiểu (demo riêng, không thêm vào Input Map của game)
@export var picker_key: Key = KEY_F2
## Khoảng thời gian (giây) dùng để tính nhát/giây
@export_range(0.5, 10.0, 0.5) var rate_window: float = 3.0

var _cancel_enabled: bool = true
var _original_starts: Array[float] = []
## Thời gian bị khoá gần nhất của từng nhát, theo kiểu ngắt / không ngắt
var _lock_with_cancel: Array[float] = []
var _lock_without_cancel: Array[float] = []
var _swing_times: Array[float] = []
var _pending_index: int = -1
var _pending_start: float = 0.0
var _player: Player

@onready var _readout: Label = %Readout
@onready var _picker: Control = %Picker
@onready var _cancel_button: Button = %CancelButton
@onready var _no_cancel_button: Button = %NoCancelButton
@onready var _rate_timer: Timer = $RateTimer


func _enter_tree() -> void:
	SaveManager.use_storage_dir(STORAGE)
	for event: Signal in [GameState.progress_changed, GameState.progress_committed, GameState.tutorials_changed]:
		if event.is_connected(SaveManager.save_game):
			event.disconnect(SaveManager.save_game)
	GameState.replace_progress(PlayerProgress.new())


func _ready() -> void:
	_picker.hide()
	_cancel_button.pressed.connect(_choose.bind(true))
	_no_cancel_button.pressed.connect(_choose.bind(false))
	_rate_timer.timeout.connect(_refresh)
	if weapon == null or weapon.combo.is_empty():
		_readout.text = "Chưa gán weapon có combo cho node Demo"
		return
	GameState.add_weapon(weapon)
	GameState.set_weapon(weapon)
	for attack: AttackData in weapon.combo:
		_original_starts.append(attack.move_cancel_start)
		_lock_with_cancel.append(UNMEASURED)
		_lock_without_cancel.append(UNMEASURED)
	await ZoneRoot.wait_combat_ready(self)
	var players: Array[Node] = get_parent().find_children("*", "Player", true, false)
	if players.is_empty():
		_readout.text = "Không tìm thấy Player trong scene"
		return
	_player = players[0] as Player
	_player.melee_combo_swing.connect(_on_swing)
	_player.state_machine.state_changed.connect(_on_state_changed)
	_apply_mode(true)


func _exit_tree() -> void:
	# AttackData là tài nguyên dùng chung đã nạp: trả lại mốc gốc để scene khác chạy sau trong cùng phiên không bị ảnh hưởng
	for index: int in _original_starts.size():
		weapon.combo[index].move_cancel_start = _original_starts[index]
	if get_tree() and get_tree().paused:
		get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == picker_key:
		_set_picker_open(not _picker.visible)
	elif _picker.visible and key.physical_keycode == KEY_1:
		_choose(true)
	elif _picker.visible and key.physical_keycode == KEY_2:
		_choose(false)
	elif _picker.visible and key.physical_keycode == KEY_ESCAPE:
		_set_picker_open(false)
	else:
		return
	get_viewport().set_input_as_handled()


func _choose(cancel_enabled: bool) -> void:
	_apply_mode(cancel_enabled)
	_set_picker_open(false)


func _set_picker_open(open: bool) -> void:
	_picker.visible = open
	# Dừng thế giới lúc chọn để không chém / chạy nhầm; node Demo và bảng chọn chạy cả khi dừng
	get_tree().paused = open
	if open:
		(_cancel_button if _cancel_enabled else _no_cancel_button).grab_focus()


func _apply_mode(cancel_enabled: bool) -> void:
	_cancel_enabled = cancel_enabled
	for index: int in _original_starts.size():
		weapon.combo[index].move_cancel_start = _original_starts[index] if cancel_enabled else NO_MOVE_CANCEL
	# Nhát đang đo dở thuộc kiểu cũ: bỏ, không ghi lẫn sang kiểu mới
	_pending_index = -1
	_swing_times.clear()
	_refresh()


func _on_swing(_element_id: StringName, combo_index: int) -> void:
	var now := _now()
	_close_pending(now)
	_pending_index = combo_index
	_pending_start = now
	_swing_times.append(now)
	_refresh()


func _on_state_changed(from: StringName, _to: StringName) -> void:
	if from == PlayerState.ATTACK:
		_close_pending(_now())
		_refresh()


func _close_pending(now: float) -> void:
	if _pending_index < 0:
		return
	var locks: Array[float] = _lock_with_cancel if _cancel_enabled else _lock_without_cancel
	if _pending_index < locks.size():
		locks[_pending_index] = now - _pending_start
	_pending_index = -1


func _refresh() -> void:
	if _original_starts.is_empty():
		return
	var now := _now()
	while not _swing_times.is_empty() and now - _swing_times[0] > rate_window:
		_swing_times.pop_front()
	var lines := PackedStringArray()
	lines.append("F2 · Chọn kiểu")
	lines.append("Đang dùng: di chuyển %s đòn" % ("NGẮT" if _cancel_enabled else "KHÔNG ngắt"))
	lines.append("")
	lines.append("Bị khoá sau mỗi nhát (từ lúc vung tới lúc chạy được / ra nhát kế):")
	for index: int in _original_starts.size():
		lines.append("Nhát %d (đòn đủ %s):   không ngắt %s   ·   ngắt %s" % [
			index + 1, _seconds(weapon.combo[index].duration),
			_seconds(_lock_without_cancel[index]), _seconds(_lock_with_cancel[index])])
	lines.append("")
	lines.append("Nhát/giây (%s gần nhất): %s" % [_seconds(rate_window), _decimal(_swing_times.size() / rate_window)])
	_readout.text = "\n".join(lines)


func _seconds(value: float) -> String:
	return "—" if value < 0.0 else "%s s" % _decimal(value)


## Số thập phân kiểu Việt (dấu phẩy)
func _decimal(value: float) -> String:
	return ("%.2f" % value).replace(".", ",")


func _now() -> float:
	return Time.get_ticks_usec() / 1000000.0
