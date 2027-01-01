class_name FoxBroadcaster
extends Node
## Gửi con cáo của máy này sang máy kia: đều nhịp khi đang di chuyển, thưa đi khi đứng yên, gửi ngay khi đổi state
## hoặc khi vận tốc đổi đột ngột.

@export_range(5.0, 60.0) var rate: float = 20.0
@export_range(1.0, 20.0) var idle_rate: float = 5.0
## Vận tốc lệch với tin vừa gửi quá mức này thì gửi ngay: máy kia đang đoán theo vận tốc cũ, chờ tới nhịp là vọt lố
@export_range(0.5, 20.0, 0.1, "suffix:m/s") var velocity_jump: float = 4.0

var epoch: int = 0

var _fox: TwoFox
var _session: NetSession
var _snapshot: FoxSnapshot = FoxSnapshot.new()
var _state_indices: Dictionary[StringName, int] = {}
var _serial: int = 0
var _pieces: PieceSync
## Gửi ngay khung này, không chờ nhịp
var _is_urgent: bool = false


func _ready() -> void:
	# Sau khi cáo đã di chuyển xong trong khung
	process_physics_priority = 50
	set_physics_process(false)


## Gọi lại được: hai người đổi cáo cho nhau thì chuyển sang gửi con kia.
## pieces: màn không có món nào biết chở cáo thì để trống
func setup(fox: TwoFox, fox_index: int, session: NetSession, pieces: PieceSync = null) -> void:
	if is_instance_valid(_fox):
		_fox.state_machine.state_changed.disconnect(_on_state_changed)
	_fox = fox
	_session = session
	_pieces = pieces
	_is_urgent = true
	_snapshot.fox_index = fox_index
	_state_indices.clear()
	for state: Node in fox.state_machine.get_children():
		_state_indices[state.name] = state.get_index()
	fox.state_machine.state_changed.connect(_on_state_changed)
	set_physics_process(true)


## Màn sắp đóng
func release() -> void:
	_fox = null
	set_physics_process(false)


func _physics_process(_delta: float) -> void:
	if _fox.state() == null or not _session.has_clock():
		return
	if not _is_urgent and not _has_velocity_jumped() and not _session.is_send_tick(idle_rate if _fox.velocity.is_zero_approx() else rate):
		return
	_is_urgent = false
	_snapshot.time = roundi(_session.host_time())
	_snapshot.epoch = epoch
	_snapshot.state_serial = _serial
	_snapshot.state_index = _state_indices[_fox.state().name]
	_snapshot.carrier = _pieces.find_carrier(_fox) if _pieces else 0
	_snapshot.position = _pieces.to_carrier(_snapshot.carrier, _fox.global_position) if _pieces else _fox.global_position
	_snapshot.velocity = _fox.velocity
	_snapshot.yaw = _fox.model.rotation.y
	_session.send(_snapshot.encode(NetSession.Kind.FOX))


## Dừng hẳn cũng tính, dù đang đi chậm: đứng yên thì nhịp gửi thưa, tin dừng tới trễ
func _has_velocity_jumped() -> bool:
	var sent := _snapshot.velocity
	if _fox.velocity.is_zero_approx():
		return not sent.is_zero_approx()
	return _fox.velocity.distance_squared_to(sent) > velocity_jump * velocity_jump


func _on_state_changed(_from: StringName, _to: StringName) -> void:
	_serial = (_serial + 1) & 0xff
	_is_urgent = true
