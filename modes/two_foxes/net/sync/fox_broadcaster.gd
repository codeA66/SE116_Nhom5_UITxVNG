class_name FoxBroadcaster
extends Node
## Gửi con cáo của máy này sang máy kia: đều nhịp khi đang di chuyển, thưa đi khi đứng yên, gửi ngay khi đổi state.

@export_range(5.0, 60.0) var rate: float = 20.0
@export_range(1.0, 20.0) var idle_rate: float = 5.0

var epoch: int = 0

var _fox: TwoFox
var _session: NetSession
var _snapshot: FoxSnapshot = FoxSnapshot.new()
var _state_indices: Dictionary[StringName, int] = {}
var _serial: int = 0
var _wait: float = 0.0


func _ready() -> void:
	# Sau khi cáo đã di chuyển xong trong khung
	process_physics_priority = 50
	set_physics_process(false)


func setup(fox: TwoFox, session: NetSession) -> void:
	_fox = fox
	_session = session
	for state: Node in fox.state_machine.get_children():
		_state_indices[state.name] = state.get_index()
	fox.state_machine.state_changed.connect(_on_state_changed)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _fox.state() == null:
		return
	_wait = 1.0 / (idle_rate if _fox.velocity.is_zero_approx() else rate)
	_snapshot.time = Time.get_ticks_msec()
	_snapshot.epoch = epoch
	_snapshot.state_serial = _serial
	_snapshot.state_index = _state_indices[_fox.state().name]
	_snapshot.position = _fox.global_position
	_snapshot.velocity = _fox.velocity
	_snapshot.yaw = _fox.model.rotation.y
	_session.send(_snapshot.encode(NetSession.Kind.FOX))


func _on_state_changed(_from: StringName, _to: StringName) -> void:
	_serial = (_serial + 1) & 0xff
	_wait = 0.0
