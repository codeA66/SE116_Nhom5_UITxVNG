class_name WarpPortal
extends Node3D
## Cổng xoáy dịch chuyển trong cùng khu (không tải scene): player bước vào thì tối màn, xuất hiện ở Arrival
## của cổng target (SceneManager.warp_player). Cổng hai chiều = hai WarpPortal trỏ target vào nhau.
## Có required_flag thì cổng tắt (xoáy mờ, không dịch chuyển) tới khi GameState có cờ đó (ví dụ đã lắp đá năng lượng).
## Arrival đặt trước mặt cổng (trục +Z cục bộ) ngoài vùng Trigger để tới nơi không bị dịch chuyển ngược.
## Hình cổng: node bất kỳ có set_active(value, instant) (xoáy, đĩa dịch chuyển...) hoặc PortalVisual (vết nứt...); không có hình thì chỉ là điểm đáp.
## Hiệu năng: chỉ nghe body_entered và progress_changed (tới khi có cờ), không có _process.

signal warped(body: Node3D)
signal activated

const OPEN_SFX: AudioStream = preload("res://assets/audio/sfx/system/world/portals_shrines/portal_rift_open.ogg")
const ENTER_SFX: AudioStream = preload("res://assets/audio/sfx/system/world/portals_shrines/portal_rift_enter.ogg")

@export var target: WarpPortal
## Cờ cần có để cổng hoạt động. Trống = luôn bật
@export var required_flag: StringName
## Cờ cần có thêm (tất cả phải có, cùng required_flag), ví dụ phá đủ nhiều lồng / tượng trong một phòng
@export var extra_flags: Array[StringName] = []
## Hình cổng (PortalVisual hoặc node có hàm set_active(value: bool, instant: bool)). Trống = node con VortexPortalVisual nếu có
@export var visual: Node3D

var is_open: bool = false
## Đã đóng hẳn (cổng sập): đủ cờ cũng không mở lại
var is_shut: bool = false
var _sfx: AudioStreamPlayer3D

@onready var _trigger: Area3D = $Trigger
@onready var _arrival: Marker3D = $Arrival
@onready var _visual: Node3D = visual if visual else get_node_or_null(^"VortexPortalVisual") as Node3D


func _ready() -> void:
	_sfx = AudioStreamPlayer3D.new()
	_sfx.name = &"PortalSfx"
	_sfx.bus = &"SFX"
	_sfx.unit_size = 26.0
	_sfx.attenuation_filter_cutoff_hz = 20500.0
	_sfx.attenuation_filter_db = 0.0
	add_child(_sfx)
	_trigger.body_entered.connect(_on_body_entered)
	if _flags_met():
		_open(true)
		return
	_set_visual(false, true)
	GameState.progress_changed.connect(_on_progress_changed)


func is_active() -> bool:
	return is_open


## Đóng hẳn cổng này. Không tự lưu: ai làm sập thì nhớ gọi lại lúc nạp khu
func shut_down(instant: bool = false) -> void:
	is_shut = true
	is_open = false
	if GameState.progress_changed.is_connected(_on_progress_changed):
		GameState.progress_changed.disconnect(_on_progress_changed)
	_set_visual(false, instant)


func get_arrival() -> Marker3D:
	return _arrival


func _on_progress_changed() -> void:
	if _flags_met():
		GameState.progress_changed.disconnect(_on_progress_changed)
		_open(false)


func _flags_met() -> bool:
	if not required_flag.is_empty() and not GameState.has_flag(required_flag):
		return false
	for extra: StringName in extra_flags:
		if not GameState.has_flag(extra):
			return false
	return true


func _open(instant: bool) -> void:
	is_open = true
	_set_visual(true, instant)
	if not instant:
		if _sfx != null and not (_visual is PortalVisual):
			_sfx.stream = OPEN_SFX
			_sfx.pitch_scale = 1.0
			_sfx.play()
		activated.emit()


func _on_body_entered(body: Node3D) -> void:
	if not is_open or target == null or not body is Player or SceneManager.is_busy():
		return
	if _visual is PortalVisual:
		(_visual as PortalVisual).play_entry()
	elif _sfx != null:
		_sfx.stream = ENTER_SFX
		_sfx.pitch_scale = randf_range(0.96, 1.04)
		_sfx.play()
	var arrival: Marker3D = target.get_arrival()
	# Quay mặt ra khỏi cổng đích (trục +Z của cổng đích)
	SceneManager.warp_player(body as Player, arrival.global_position, target.global_basis.z)
	warped.emit(body)


func _set_visual(value: bool, instant: bool) -> void:
	if _visual is PortalVisual:
		var portal_visual: PortalVisual = _visual as PortalVisual
		if not value:
			portal_visual.set_available(false)
		elif instant:
			portal_visual.set_available(true)
		else:
			portal_visual.play_opening()
		return
	if _visual != null and _visual.has_method(&"set_active"):
		_visual.call(&"set_active", value, instant)
