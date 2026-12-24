class_name RemoteFoxDriver
extends Node
## Lái con cáo của người ở máy kia theo các ảnh chụp nhận được. Cáo đó không tự tính vật lý ở máy này.
## Trên mặt đất thì đoán tới vị trí hiện tại của bạn, vì dây đo khoảng cách hai cáo lúc này chứ không phải lúc nãy.
## Đang đu / bay thì đường cong khó đoán: chiếu lại đúng đường bạn đã đi, trễ một chút.

const CAPACITY := 32

## Những state máy này tự chạy tiếp được mà không cần phím: ra đòn đúng nhịp, thanh kéo lên chạy đủ
@export var simulated_states: Array[StringName] = [&"Hang", &"Strike", &"Gust"]
@export var predicted_states: Array[StringName] = [&"Idle", &"Run", &"Brace", &"Roll", &"Strike", &"Gust"]
## Chiếu lại chậm bấy nhiêu để lúc nào cũng có hai ảnh chụp mà nội suy
@export_range(0.0, 300.0, 1.0, "suffix:ms") var replay_delay_ms: float = 75.0
## Mạng quá tệ thì đoán xa tới đây thôi
@export_range(0.0, 500.0, 1.0, "suffix:ms") var max_predict_ms: float = 200.0
## Tốc độ nắn chỗ đoán sai về đúng chỗ (1/giây)
@export var correction_rate: float = 12.0
## Lệch quá mức này thì nhảy thẳng tới
@export var snap_distance: float = 4.0
@export var turn_rate: float = 18.0

var epoch: int = 0

var _fox: TwoFox
var _session: NetSession
var _states: Array[StringName] = []
var _snapshots: Array[FoxSnapshot] = []
var _newest: int = -1
var _count: int = 0
var _serial: int = -1
## Đồng hồ máy này trừ đồng hồ máy kia, lấy theo gói đi nhanh nhất
var _clock_offset: float = 0.0
var _has_clock: bool = false
var _error: Vector3 = Vector3.ZERO
var _predicting: bool = true


func _ready() -> void:
	# Trước RopeLink: dây trong khung này phải thấy vị trí mới
	process_physics_priority = -20
	set_physics_process(false)
	for i in CAPACITY:
		_snapshots.append(FoxSnapshot.new())


func setup(fox: TwoFox, session: NetSession) -> void:
	_fox = fox
	_session = session
	for state: Node in fox.state_machine.get_children():
		_states.append(state.name)
	fox.set_physics_process(false)
	session.listen(NetSession.Kind.FOX, _on_packet)
	set_physics_process(true)


## Cả màn làm lại: quên hết đường cũ
func restart(new_epoch: int) -> void:
	epoch = new_epoch
	_newest = -1
	_count = 0
	_error = Vector3.ZERO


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
	if _fox == null or not snapshot.decode(packet) or snapshot.epoch != epoch or snapshot.state_index >= _states.size():
		return
	var offset := float(Time.get_ticks_msec() - snapshot.time)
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
	_error = Vector3.ZERO if is_first else shown - _sample()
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
	_fox.global_position = snapshot.position
	_fox.velocity = snapshot.velocity
	_fox.knockback = snapshot.velocity
	_fox.model.rotation.y = snapshot.yaw
	_fox.state_machine.transition_to(state_name)
	_fox.global_position = shown


## Vị trí của bạn tại thời điểm cần hiện
func _sample() -> Vector3:
	var newest := _snapshots[_newest]
	var time := Time.get_ticks_msec() - _clock_offset
	if _predicting:
		var ahead := time - newest.time + minf(_session.ping_ms * 0.5, max_predict_ms)
		return _predict(newest, clampf(ahead, 0.0, max_predict_ms) * 0.001)
	time -= replay_delay_ms
	var after := newest
	for i in range(1, _count):
		var before := _snapshots[posmod(_newest - i, CAPACITY)]
		if before.time <= time:
			var span := maxf(after.time - before.time, 1.0)
			return before.position.lerp(after.position, clampf((time - before.time) / span, 0.0, 1.0))
		after = before
	return after.position


func _predict(snapshot: FoxSnapshot, ahead: float) -> Vector3:
	var motion := Vector3(snapshot.velocity.x, 0.0, snapshot.velocity.z) * ahead
	if motion.is_zero_approx():
		return snapshot.position
	var guess := snapshot.position + motion
	# Đoán lố ra khỏi mép thì dây tưởng bạn hụt chân: đứng lại ở chỗ chắc chắn có đất
	if not _fox.link.find_ground(guess, snapshot.position.y).is_finite():
		return snapshot.position
	return guess
