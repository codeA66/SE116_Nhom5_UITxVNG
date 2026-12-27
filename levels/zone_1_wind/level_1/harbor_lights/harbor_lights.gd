class_name HarborLights
extends Node3D
## Thắp lại bến phà: thổi gió vào từng cối (BeaconMill), cối nào quay thì đèn đó sáng luôn. Đủ hết thì những người của
## chuyến thuyền cuối hiện ra ở mép bến, cúi chào rồi bay lên, và phà tới. Đây là cách duy nhất gọi phà, không trả ngọc.
## Lời giao việc và ô đếm nằm ở HarborQuest.
## Thêm cối = đặt thêm một BeaconMill và gán vào mills, không sửa file này. Chỉ nghe signal, không có _process.

signal completed

@export var persistent_id: StringName = &"level_1.harbor_lights"
@export var mills: Array[BeaconMill] = []
## Dịch vụ gọi phà của người giữ bến
@export var fare: FerryFareService

@export_group("Linh hồn")
@export var souls: Array[MemoryShade] = []
## Người thứ sáu: chỉ có mặt khi đã xem ký ức, chưa xem thì chỗ này trống
@export var missing: MemoryShade
@export var missing_flag: StringName = &"memory.last_ferry"
## Đứa trẻ (một trong souls): người thứ sáu hiện ra thì nó chạy tới
@export var child: MemoryShade
## Đường nó chạy, vòng trước mặt mọi người; điểm cuối là chỗ đứng cạnh người thứ sáu
@export var child_run: Array[Marker3D] = []
## Cảnh quay nhìn ra mép bến; tự chạy khi completed
@export var cutscene: CameraCutscene
## Điểm camera nhìn; lúc đoàn tụ thì trôi lại gần hai người
@export var gaze: Node3D
@export_range(10.0, 90.0, 0.5) var reunion_fov: float = 22.0
## Cả sân hoá ảo mộng trong lúc họ có mặt; trống = không đổi màu
@export var dream: HarborDream

@export_group("Nhịp")
## Người này hiện sau người kia
@export_range(0.0, 3.0, 0.05, "suffix:s") var stagger: float = 0.22
@export_range(0.05, 5.0, 0.05, "suffix:s") var appear_time: float = 0.8
@export_range(0.0, 10.0, 0.1, "suffix:s") var stay_time: float = 1.0
## Cả hàng hiện đủ rồi, chừng này sau người thứ sáu mới hiện
@export_range(0.0, 5.0, 0.05, "suffix:s") var reunion_delay: float = 0.6
@export_range(0.5, 20.0, 0.1, "suffix:m/s") var run_speed: float = 4.6
## Người thứ sáu cúi xuống ôm đứa trẻ
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var embrace_angle: float = deg_to_rad(32.0)
@export_range(0.0, 10.0, 0.05, "suffix:s") var embrace_time: float = 1.3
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
	var line_up: float = stagger * maxi(souls.size() - 1, 0) + appear_time
	var reunited: bool = GameState.has_flag(missing_flag)
	var gathered: float = line_up + stay_time + (_reunion_time() if reunited else 0.0)
	var opening: float = 0.0
	if cutscene != null:
		opening = cutscene.data.travel_time
		cutscene.data = cutscene.data.duplicate() as CameraCutsceneData
		cutscene.data.hold_time = gathered + bow_time * 2.0 + rise_time
		if reunited:
			cutscene.data.push_in_fov = reunion_fov
	for i: int in souls.size():
		_play_soul(souls[i], opening + stagger * i, gathered - stagger * i - appear_time)
	if reunited:
		var late: float = line_up + reunion_delay
		_play_soul(missing, opening + late, gathered - late - appear_time)
		_reunite(opening + late)
	if dream != null:
		dream.play(maxf(opening, appear_time), gathered + bow_time * 2.0, rise_time)
	# Phà tới đúng lúc họ bay lên. Tính giờ riêng: camera bận cảnh khác thì phà vẫn phải tới
	create_tween().tween_callback(fare.waive_fare).set_delay(opening + gathered + bow_time * 2.0)
	completed.emit()


## Từ lúc hàng người hiện đủ tới lúc hai người đứng cạnh nhau, quay ra chào
func _reunion_time() -> float:
	var length: float = 0.0
	var at: Vector3 = child.global_position
	for marker: Marker3D in child_run:
		length += at.distance_to(marker.global_position)
		at = marker.global_position
	return reunion_delay + appear_time + child.turn_time * 3.5 + length / run_speed + bow_time * 2.0 + embrace_time


## Đứa trẻ nhận ra người thứ sáu, chạy tới; người thứ sáu cúi xuống bên nó, rồi cả hai quay ra cùng mọi người
func _reunite(delay: float) -> void:
	var front: Vector3 = child.global_basis.z * 10.0
	var tween: Tween = create_tween()
	tween.tween_interval(delay + appear_time * 0.5)
	await tween.finished
	missing.face(child.global_position)
	await child.face(missing.global_position).finished
	child.walk_speed = run_speed
	var points: Array[Vector3] = []
	for marker: Marker3D in child_run:
		points.append(marker.global_position)
	var run: Tween = child.walk_to(points)
	var center: Vector3 = gaze.global_position
	_look(center.lerp(missing.global_position, 0.8))
	await run.finished
	child.face(missing.global_position)
	await missing.face(child.global_position).finished
	await missing.bow(embrace_angle, bow_time, embrace_time).finished
	child.face(child.global_position + front)
	missing.face(missing.global_position + front)
	# Lùi về cho thấy cả hàng trước khi mọi người cúi chào
	_look(center.lerp(missing.global_position, 0.35))


func _look(at: Vector3) -> void:
	create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).tween_property(gaze, ^"global_position", at, appear_time * 2.0) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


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
