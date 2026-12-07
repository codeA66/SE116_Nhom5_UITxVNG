class_name LightReceiver
extends LightBeamTarget
## Bệ nhận sáng: hấp thụ tia. Tia giữ liên tục đủ charge_time thì giải: đặt unlock_flag (cửa băng nghe cờ này).
## Đã giải thì giữ trạng thái (kể cả nạp lại map khi cờ đã có).

signal lit
signal unlit
signal solved

@export var unlock_flag: StringName
## Tia phải chiếu liên tục bao lâu (0 = giải ngay khi tia tới)
@export_range(0.0, 10.0, 0.05) var charge_time: float = 1.0

@export_group("Ánh sáng")
@export var idle_energy: float = 0.3
@export var lit_energy: float = 2.0
@export var solved_energy: float = 3.0
@export_range(0.05, 2.0, 0.05) var light_time: float = 0.3
@export_range(0.0, 1.0, 0.01) var solve_trauma: float = 0.2

var _lit: bool = false
var _solved: bool = false
var _tween: Tween

@onready var _timer: Timer = $ChargeTimer
@onready var _glow: OmniLight3D = $Glow


func _ready() -> void:
	_timer.one_shot = true
	_timer.timeout.connect(_solve)
	_glow.light_energy = idle_energy
	if unlock_flag.is_empty():
		push_error("%s chưa đặt unlock_flag" % get_path())
	elif GameState.has_flag(unlock_flag):
		_solved = true
		_glow.light_energy = solved_energy


func is_lit() -> bool:
	return _lit


func is_solved() -> bool:
	return _solved


func beam_entered() -> void:
	_lit = true
	lit.emit()
	if _solved:
		return
	_set_light(lit_energy)
	if charge_time <= 0.0:
		_solve()
	else:
		_timer.start(charge_time)


func beam_exited() -> void:
	_lit = false
	_timer.stop()
	unlit.emit()
	if not _solved:
		_set_light(idle_energy)


func _solve() -> void:
	if _solved:
		return
	_solved = true
	if not unlock_flag.is_empty():
		GameState.set_flag(unlock_flag)
	ScreenShake.add_trauma(solve_trauma)
	_set_light(solved_energy)
	solved.emit()


func _set_light(energy: float) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_glow, "light_energy", energy, light_time)
