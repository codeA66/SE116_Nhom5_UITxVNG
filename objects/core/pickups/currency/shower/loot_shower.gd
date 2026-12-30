class_name LootShower
extends Node3D
## "Mưa tiền" khi hạ boss: xác boss nén sáng, nổ, phun tiền, ngọc nằm loé trên sàn rồi lần lượt lao vào người chơi theo nốt cao dần, viên cuối về tới thì bừng sáng.
## Sống theo boss tới lúc boss chết (LootDropComponent dựng sẵn để ShaderWarmup dịch shader lúc vào khu), sau đó chuyển sang
## PickupCollector của người chơi nên boss tan xác giữa chừng cũng không mất.
## - Không bao giờ diễn khi camera đang ở chỗ khác: chờ camera về người chơi rồi mới bắt đầu, và ngưng hút nếu camera lại bị mượn.
## - Không khoá điều khiển, không đụng camera.
## - Tiền không mất: rời khu, chết hay đổi scene giữa chừng thì phần chưa nhặt vào ví ngay.
## Quà và cảnh truyện sau trận gọi `await LootShower.when_done(get_tree())` để không diễn chồng lên.

signal finished
## Một viên vừa về tới: cộng amount, còn left chưa trả
signal paid(amount: int, left: int)

const GROUP := &"loot_shower"

enum Step { IDLE, WAITING, CHARGING, RAINING, RESTING, PULLING, FINALE, ENDING }

var step: Step = Step.IDLE

var _data: LootShowerData
var _body: Node3D
var _target: Node3D
var _origin: Vector3
var _values: PackedInt32Array
var _unpaid: int = 0
var _clock: float = 0.0
var _waited: float = 0.0
var _order: PackedInt32Array
var _sent: int = 0
var _received: int = 0

@onready var _swarm: LootShowerSwarm = $Swarm
@onready var _fx: LootShowerFx = $Fx
@onready var _audio: LootShowerAudio = $Audio


## Mưa đang chờ hoặc đang diễn; không có thì null
static func running(tree: SceneTree) -> LootShower:
	return tree.get_first_node_in_group(GROUP) as LootShower


## Chờ hết mưa. Không có mưa thì trả về ngay trong cùng frame
static func when_done(tree: SceneTree) -> void:
	var shower: LootShower = running(tree)
	while shower != null:
		await shower.finished
		shower = running(tree)


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	hide()
	set_process(false)
	_swarm.landed.connect(_on_landed)
	_swarm.arrived.connect(_on_arrived)


func _exit_tree() -> void:
	_pay(_unpaid)


## Bắt đầu nợ người chơi amount đồng từ lúc này; phần nhìn thấy đợi camera
func begin(data: LootShowerData, body: Node3D, target: Node3D, color: Color, amount: int) -> void:
	if step != Step.IDLE or amount <= 0:
		return
	_data = data
	_body = body
	_target = target
	_origin = body.global_position
	_unpaid = amount
	_split(amount)
	_swarm.setup(data, color, _values.size())
	_fx.setup(data, color)
	_audio.setup(data)
	add_to_group(GROUP)
	_enter(Step.WAITING)
	set_process(true)


## Trả hết phần còn lại ngay và kết thúc
func settle() -> void:
	if step == Step.IDLE:
		return
	_pay(_unpaid)
	_finish()


func _process(delta: float) -> void:
	if not is_instance_valid(_target) or (_target is Player and (_target as Player).health.is_dead()):
		settle()
		return
	_clock += delta
	var feet: Vector3 = _target.get_global_transform_interpolated().origin
	var chest: Vector3 = feet + Vector3.UP * _data.chest_height
	match step:
		Step.WAITING:
			_wait(delta)
			return
		Step.CHARGING:
			_track_body()
			if _clock >= _data.charge_time:
				_burst(feet)
		Step.RAINING:
			if _swarm.is_settled():
				_swarm.glint_all()
				_enter(Step.RESTING)
		Step.RESTING:
			if _clock >= _data.rest_time and _is_stage_clear():
				_order = _swarm.get_pull_order(chest)
				_enter(Step.PULLING)
		Step.PULLING:
			_pull(delta)
		Step.FINALE:
			if _sent < _values.size() and _clock >= _data.finale_delay:
				_send_next()
		Step.ENDING:
			if _clock >= _data.ending_time:
				_finish()
				return
	_swarm.advance(delta, chest)
	_fx.advance(_origin, chest)


## Camera phải đứng yên trên người chơi một nhịp: ngay sau đòn kết liễu, cảnh quay thường bắt đầu trễ vài frame
func _wait(delta: float) -> void:
	_track_body()
	_waited += delta
	if not _is_stage_clear() and _waited < _data.max_wait:
		_clock = 0.0
		return
	if _clock < _data.start_delay:
		return
	show()
	_audio.play_charge()
	_fx.charge(_origin, _data.charge_time)
	_enter(Step.CHARGING)


## Xác có thể còn trượt hoặc rơi xuống sau đòn cuối; boss đã tan thì giữ chỗ cũ
func _track_body() -> void:
	if is_instance_valid(_body) and _body.is_inside_tree():
		_origin = _body.global_position


func _burst(feet: Vector3) -> void:
	_swarm.plan(_origin, _center(feet))
	_fx.burst(_origin)
	_audio.play_burst()
	HitStop.stop(_data.burst_hitstop)
	ScreenShake.add_trauma(_data.burst_trauma)
	_enter(Step.RAINING)


## Tâm mưa nằm giữa xác và người chơi: đủ xa xác để ngọc không bị xác che, đủ gần người chơi để luôn trong khung hình
func _center(feet: Vector3) -> Vector3:
	var way := Vector3(feet.x - _origin.x, 0.0, feet.z - _origin.z)
	var distance: float = way.length()
	var heading: Vector3 = way / distance if distance > 0.1 else Vector3.BACK
	var reach: float = maxf(_data.body_gap, distance - _data.max_center_distance)
	var spot: Vector3 = _origin + heading * reach
	spot.y = feet.y
	return spot


func _pull(delta: float) -> void:
	# Camera lại bị mượn giữa chừng (cổng mở, cửa sập...): ngọc còn lại nằm đợi
	if not _is_stage_clear():
		_clock -= delta
		return
	var last: int = _values.size() - 1
	while _sent < last and _clock >= _send_time(_sent, last):
		_send_next()
	if _sent >= last and _received >= last:
		_enter(Step.FINALE)


## Thưa lúc đầu, dồn dập về cuối
func _send_time(slot: int, count: int) -> float:
	return _data.pull_time * (1.0 - pow(1.0 - float(slot) / float(maxi(count, 1)), _data.pull_rush))


func _send_next() -> void:
	_swarm.send_home(_order[_sent])
	_sent += 1


func _on_landed(_index: int) -> void:
	_audio.play_clink()


func _on_arrived(index: int) -> void:
	_received += 1
	_pay(_values[index])
	if _received >= _values.size():
		_audio.play_finale()
		_fx.finale(_target.get_global_transform_interpolated().origin)
		ScreenShake.add_trauma(_data.finale_trauma)
		_enter(Step.ENDING)
		return
	var progress: float = float(_received - 1) / float(maxi(_values.size() - 2, 1))
	_audio.play_note(progress)
	_fx.feed(progress)


## Viên cuối mang một phần lớn, còn lại chia đều; tổng luôn đúng bằng amount
func _split(amount: int) -> void:
	var count: int = mini(_data.piece_count, amount)
	_values.resize(count)
	var last: int = count - 1
	if last <= 0:
		_values[0] = amount
		return
	var big: int = clampi(roundi(float(amount) * _data.finale_share), 1, amount - last)
	var rest: int = amount - big
	for index: int in last:
		@warning_ignore("integer_division")
		_values[index] = rest / last + (1 if index < rest % last else 0)
	_values[last] = big


func _pay(amount: int) -> void:
	var due: int = mini(amount, _unpaid)
	if due <= 0:
		return
	_unpaid -= due
	paid.emit(due, _unpaid)


func _finish() -> void:
	step = Step.IDLE
	set_process(false)
	hide()
	remove_from_group(GROUP)
	finished.emit()
	queue_free()


func _enter(next: Step) -> void:
	step = next
	_clock = 0.0


func _is_stage_clear() -> bool:
	if SceneManager.is_busy():
		return false
	var rig: Node = get_tree().get_first_node_in_group(CameraRig.GROUP)
	var camera: Camera3D = get_viewport().get_camera_3d()
	return rig == null or (camera != null and rig.is_ancestor_of(camera))
