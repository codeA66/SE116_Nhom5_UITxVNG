class_name RemoteFoxDriver
extends Node
## Lái con cáo của người ở máy kia theo các ảnh chụp nhận được. Cáo đó không tự tính vật lý ở máy này.
## Trên mặt đất thì đoán tới vị trí hiện tại của bạn, vì dây đo khoảng cách hai cáo lúc này chứ không phải lúc nãy.
## Đang đu / bay thì đường cong khó đoán: chiếu lại đúng đường bạn đã đi, trễ một chút.

const CAPACITY := 32

## Những state máy này tự chạy tiếp được mà không cần phím: ra đòn đúng nhịp, thanh kéo lên chạy đủ
@export var simulated_states: Array[StringName] = [&"Hang", &"Strike", &"Gust"]
@export var predicted_states: Array[StringName] = [
	&"Idle", &"Run", &"Brace", &"Roll", &"Strike", &"Gust", &"Throw", &"Stunned", &"Squashed", &"Skid", &"Whirl", &"Tossed",
]
## Chiếu lại chậm bấy nhiêu để lúc nào cũng có hai ảnh chụp mà nội suy
@export_range(0.0, 300.0, 1.0, "suffix:ms") var replay_delay_ms: float = 75.0
## Mạng quá tệ thì đoán xa tới đây thôi
@export_range(0.0, 500.0, 1.0, "suffix:ms") var max_predict_ms: float = 250.0
## Tốc độ nắn chỗ đoán sai về đúng chỗ (1/giây)
@export var correction_rate: float = 12.0
## Lệch quá mức này thì nhảy thẳng tới
@export var snap_distance: float = 7.0
@export var turn_rate: float = 18.0

var epoch: int = 0

var _fox: TwoFox
var _fox_index: int = 0
var _session: NetSession
var _states: Array[StringName] = []
var _snapshots: Array[FoxSnapshot] = []
var _newest: int = -1
var _count: int = 0
var _serial: int = -1
## Gói đi nhanh nhất mất bao lâu để tới đây (ms, theo đồng hồ chung)
var _clock_offset: float = 0.0
var _has_clock: bool = false
var _error: Vector3 = Vector3.ZERO
var _predicting: bool = true
## Vừa nhận lái một con cáo đang chơi dở: nắn từ chỗ nó đang đứng, không giật
var _keeps_place: bool = false
var _pieces: PieceSync


func _ready() -> void:
	# Trước RopeLink: dây trong khung này phải thấy vị trí mới
	process_physics_priority = -20
	set_physics_process(false)
	for i in CAPACITY:
		_snapshots.append(FoxSnapshot.new())


## Gọi lại được: hai người đổi cáo cho nhau thì chuyển sang lái con kia
func setup(fox: TwoFox, fox_index: int, session: NetSession, pieces: PieceSync = null) -> void:
	if is_instance_valid(_fox) and _fox != fox:
		_hand_over(_fox)
	_fox = fox
	_session = session
	_pieces = pieces
	_serial = -1
	_fox_index = fox_index
	_states.clear()
	for state: Node in fox.state_machine.get_children():
		_states.append(state.name)
	fox.set_physics_process(false)
	session.listen(NetSession.Kind.FOX, _on_packet)
	set_physics_process(true)


## Màn sắp đóng
func release() -> void:
	_fox = null
	set_physics_process(false)


## Cả màn làm lại: quên hết đường cũ
func restart(new_epoch: int, keeps_place: bool = false) -> void:
	epoch = new_epoch
	_newest = -1
	_count = 0
	_error = Vector3.ZERO
	_keeps_place = keeps_place


## Từ giờ người ở máy này lái con cáo này. Đang bay theo dây thì vào lại state cho đúng chỗ đang hiện
func _hand_over(fox: TwoFox) -> void:
	fox.set_physics_process(true)
	if fox.is_off_ground() and fox.state().name not in simulated_states:
		fox.state_machine.transition_to(fox.state().name)


func _physics_process(delta: float) -> void:
	if _count == 0:
		return
	# Hai đồng hồ trôi khác nhau và đường truyền có lúc chậm hẳn đi: cho mốc nhích dần lên
	_clock_offset += delta
	_error *= exp(-correction_rate * delta)
	var snapshot := _snapshots[_newest]
	_fox.velocity = snapshot.velocity
	if _fox.state().name in simulated_states:
		_fox.state_machine.physics_update(delta)
		_fox.velocity = snapshot.velocity
	_fox.global_position = _sample() + _error
	_fox.model.rotation.y = lerp_angle(_fox.model.rotation.y, snapshot.yaw, 1.0 - exp(-turn_rate * delta))
	_fox.visual.update_motion(delta, Vector2(snapshot.velocity.x, snapshot.velocity.z).length())


func _on_packet(packet: PackedByteArray) -> void:
	var next := (_newest + 1) % CAPACITY
	var snapshot := _snapshots[next]
	if _fox == null or not _session.has_clock() or not snapshot.decode(packet) or snapshot.epoch != epoch or snapshot.fox_index != _fox_index or snapshot.state_index >= _states.size():
		return
	var offset := _session.host_time() - snapshot.time
	_clock_offset = minf(_clock_offset, offset) if _has_clock else offset
	_has_clock = true
	var is_first := _count == 0
	var shown := _fox.global_position
	_newest = next
	_count = mini(_count + 1, CAPACITY)
	if snapshot.state_serial != _serial:
		_serial = snapshot.state_serial
		_apply_state(snapshot, shown)
	# Đường mới lệch với chỗ đang hiện thì nắn dần, không giật
	_error = Vector3.ZERO if is_first and not _keeps_place else shown - _sample()
	_keeps_place = false
	if _error.length() > snap_distance:
		_error = Vector3.ZERO
		_fox.global_position = _sample()
		_fox.reset_physics_interpolation()


func _apply_state(snapshot: FoxSnapshot, shown: Vector3) -> void:
	var state_name := _states[snapshot.state_index]
	_predicting = state_name in predicted_states
	# State tự chạy ở máy này có thể đã sang bước sau trước khi gói tới
	if _fox.state() == null or (state_name == _fox.state().name and state_name not in simulated_states):
		return
	# Lúc vào state, cáo đọc vị trí, hướng và vận tốc để tìm mép treo, hướng lăn...: phải là số của máy kia
	_fox.global_position = _place(snapshot)
	_fox.velocity = snapshot.velocity
	_fox.knockback = snapshot.velocity
	_fox.model.rotation.y = snapshot.yaw
	_fox.state_machine.transition_to(state_name)
	_fox.global_position = shown


## Vị trí của bạn tại thời điểm cần hiện
func _sample() -> Vector3:
	var newest := _snapshots[_newest]
	if _predicting:
		# Đồng hồ chung nên biết đúng gói đã cũ bao lâu, dù gói do ai gửi
		var ahead := _session.host_time() - newest.time
		return _fox.state().extrapolate(_place(newest), newest.velocity, clampf(ahead, 0.0, max_predict_ms) * 0.001)
	var time := _session.host_time() - _clock_offset - replay_delay_ms
	var after := newest
	for i in range(1, _count):
		var before := _snapshots[posmod(_newest - i, CAPACITY)]
		if before.time <= time:
			var span := maxf(after.time - before.time, 1.0)
			return _place(before).lerp(_place(after), clampf((time - before.time) / span, 0.0, 1.0))
		after = before
	return _place(after)


func _place(snapshot: FoxSnapshot) -> Vector3:
	return _pieces.from_carrier(snapshot.carrier, snapshot.position) if _pieces else snapshot.position
