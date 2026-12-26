class_name HarborLights
extends Node3D
## Thắp lại bến phà: thổi gió vào từng cối (BeaconMill), cối nào quay thì đèn đó sáng luôn. Đủ hết thì những người của
## chuyến thuyền cuối hiện ra ở mép bến, cúi chào rồi bay lên, và phà tới mà không thu phí.
## Không bắt buộc: không thắp thì vẫn trả phí cho Người Giữ Bến như thường.
## Thêm cối = đặt thêm một BeaconMill và gán vào mills, không sửa file này. Chỉ nghe signal, không có _process.

signal completed

@export var persistent_id: StringName = &"level_1.harbor_lights"
@export var mills: Array[BeaconMill] = []
## Dịch vụ thu phí của người giữ bến, để gọi phà miễn phí
@export var fare: FerryFareService

@export_group("Linh hồn")
@export var souls: Array[MemoryShade] = []
## Người thứ sáu: chỉ có mặt khi đã xem ký ức, chưa xem thì chỗ này trống
@export var missing: MemoryShade
@export var missing_flag: StringName = &"memory.last_ferry"
## Cảnh quay nhìn ra mép bến; tự chạy khi completed
@export var cutscene: CameraCutscene
## Cả sân hoá ảo mộng trong lúc họ có mặt; trống = không đổi màu
@export var dream: HarborDream

@export_group("Nhịp")
## Người này hiện sau người kia
@export_range(0.0, 3.0, 0.05, "suffix:s") var stagger: float = 0.22
@export_range(0.05, 5.0, 0.05, "suffix:s") var appear_time: float = 0.8
@export_range(0.0, 10.0, 0.1, "suffix:s") var stay_time: float = 1.0
@export_range(0.05, 3.0, 0.05, "suffix:s") var bow_time: float = 0.45
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var bow_angle: float = deg_to_rad(24.0)
@export_range(0.05, 5.0, 0.05, "suffix:s") var rise_time: float = 1.8
@export_range(0.0, 10.0, 0.1, "suffix:m") var rise_height: float = 3.0

var _complete: bool = false


func _ready() -> void:
	for soul: MemoryShade in souls:
		soul.hide()
	missing.hide()
	if mills.is_empty() or fare == null:
		push_error("%s cần mills và fare" % get_path())
		return
	_complete = GameState.has_flag(persistent_id)
	if _complete:
		# Phà nối vào người giữ bến trong _ready của nó, có thể chạy sau node này
		fare.waive_fare.call_deferred()
		return
	for mill: BeaconMill in mills:
		mill.activated.connect(_on_mill_lit)


func is_complete() -> bool:
	return _complete


func _on_mill_lit() -> void:
	if _complete or not mills.all(func(mill: BeaconMill) -> bool: return mill.is_active()):
		return
	_complete = true
	GameState.set_flag(persistent_id)
	var crowd: Array[MemoryShade] = souls.duplicate()
	if GameState.has_flag(missing_flag):
		crowd.append(missing)
	var gathered: float = stagger * maxi(crowd.size() - 1, 0) + appear_time + stay_time
	var opening: float = 0.0
	if cutscene != null:
		opening = cutscene.data.travel_time
		cutscene.data = cutscene.data.duplicate() as CameraCutsceneData
		cutscene.data.hold_time = gathered + bow_time * 2.0 + rise_time
	for i: int in crowd.size():
		_play_soul(crowd[i], opening + stagger * i, gathered - stagger * i - appear_time)
	if dream != null:
		dream.play(maxf(opening, appear_time), gathered + bow_time * 2.0, rise_time)
	# Phà tới đúng lúc họ bay lên. Tính giờ riêng: camera bận cảnh khác thì phà vẫn phải tới
	create_tween().tween_callback(fare.waive_fare).set_delay(opening + gathered + bow_time * 2.0)
	completed.emit()


## Hiện dần, đứng chờ đủ người, cúi chào, bay lên rồi tan
func _play_soul(soul: MemoryShade, delay: float, wait: float) -> void:
	soul.fade = 1.0
	# Nhịp vật lý: node nội suy vật lý mà dời theo khung hình thì bị giật
	var tween: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_interval(delay)
	tween.tween_callback(soul.show)
	tween.tween_property(soul, ^"fade", 0.0, appear_time)
	tween.tween_interval(wait)
	tween.tween_property(soul, ^"rotation:x", bow_angle, bow_time).set_trans(Tween.TRANS_SINE)
	tween.tween_property(soul, ^"rotation:x", 0.0, bow_time).set_trans(Tween.TRANS_SINE)
	tween.tween_property(soul, ^"position:y", soul.position.y + rise_height, rise_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(soul, ^"fade", 1.0, rise_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(soul.hide)
