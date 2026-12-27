class_name FerryDeparture
extends Node3D
## Chuyến thuyền rời bến. Thuyền chờ cáo ra cầu tàu tiễn rồi mới đi; cáo đứng yên, hoặc đi lại quá lâu mà không ra, thì thuyền tự đi.
## Đứa trẻ quay sang chỗ còn trống, cúi đầu, rồi ngoái về phía cung điện suốt lúc thuyền mang mọi người đi xa dần.
## Hiệu năng: chờ bằng vùng va chạm và một Timer mỗi giây, không có _process.

## Thuyền đã đi xa, cảnh có thể khép lại
signal gone

## Mọi thứ đi cùng thuyền: thuyền trước, rồi đèn, ánh sáng, người
@export var aboard: Array[Node3D] = []
@export var pier: Area3D
## Khung hình nhìn từ cầu tàu ra
@export var shot: CameraCutscene
## Điểm camera nhìn: trôi theo thuyền một phần quãng, để thuyền nhỏ dần mà không ra khỏi khung hình
@export var gaze: Node3D
@export_range(0.0, 1.0, 0.01) var gaze_follow: float = 0.08
@export_group("Đứa trẻ")
@export var child: MemoryShade
@export var empty_seat: Node3D
## Nơi nó ngoái nhìn lúc thuyền đi: chỗ gặp người kia lần cuối
@export var last_seen: Node3D
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var grief_angle: float = deg_to_rad(20.0)
@export_range(0.05, 3.0, 0.05, "suffix:s") var grief_time: float = 0.45
@export_range(0.0, 5.0, 0.05, "suffix:s") var grief_hold: float = 0.6
@export_group("Thuyền đi")
## Quãng đi trước khi cảnh khép lại (hướng thế giới)
@export var course: Vector3 = Vector3(1.5, 0.0, 15.0)
@export_range(0.5, 30.0, 0.1, "suffix:s") var sail_time: float = 4.5
## Gió lặng tới lúc này; một hơi gió nhẹ đưa thuyền đi
@export var breeze: AudioStreamPlayer
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var breeze_volume: float = -16.0
@export_group("Không ai tiễn")
@export_range(0.0, 120.0, 0.5, "suffix:s") var idle_limit: float = 5.0
## Mỗi giây nhích chưa tới mức này thì coi như đứng yên
@export_range(0.01, 5.0, 0.01, "suffix:m") var idle_distance: float = 0.4
## Dù cáo vẫn đi lại, thuyền chỉ chờ tối đa bấy lâu
@export_range(0.0, 120.0, 0.5, "suffix:s") var wait_limit: float = 12.0

var _player: Player
var _waiting: bool = false
var _leaving: bool = false
var _idle: float = 0.0
var _waited: float = 0.0
var _last_at: Vector3 = Vector3.ZERO

@onready var _clock: Timer = $Clock


func _ready() -> void:
	pier.body_entered.connect(_on_pier_entered)
	_clock.timeout.connect(_on_clock)


func is_waiting() -> bool:
	return _waiting


func is_leaving() -> bool:
	return _leaving


func wait_for(player: Player) -> void:
	if _waiting or _leaving:
		return
	_player = player
	_waiting = true
	_last_at = player.global_position
	if pier.overlaps_body(player):
		_leave()
	else:
		_clock.start()


func _on_pier_entered(_body: Node3D) -> void:
	if _waiting:
		_leave()


func _on_clock() -> void:
	var at: Vector3 = _player.global_position
	_idle = _idle + _clock.wait_time if at.distance_to(_last_at) < idle_distance else 0.0
	_last_at = at
	_waited += _clock.wait_time
	if _idle >= idle_limit or _waited >= wait_limit:
		_leave()


func _leave() -> void:
	_waiting = false
	_leaving = true
	_clock.stop()
	# Có người ra tiễn thì cáo đứng trong khung hình, nhìn theo thuyền
	var seen_off: bool = pier.overlaps_body(_player)
	if seen_off:
		_player.face_instantly(Vector3(course.x, 0.0, course.z).normalized())
	shot.hold_indefinitely = true
	shot.play_for(_player)
	var filmed: bool = shot.is_processing()
	if filmed and not shot.is_holding():
		await shot.shot_reached
	await child.face(empty_seat.global_position).finished
	await child.bow(grief_angle, grief_time, grief_hold).finished
	child.face(last_seen.global_position)
	_blow()
	await _sail().finished
	# Cáo ở xa khung hình thì trả camera trước: màn mực loang từ chỗ cáo đứng, phải thấy cáo mới phủ kín màn hình
	if filmed and not seen_off:
		shot.release_hold()
		var back: Tween = create_tween()
		back.tween_interval(shot.data.return_time + 0.1)
		await back.finished
	gone.emit()


func _sail() -> Tween:
	var tween: Tween = create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for part: Node3D in aboard:
		_drift(tween, part, course)
	_drift(tween, gaze, course * gaze_follow)
	return tween


func _drift(tween: Tween, part: Node3D, by: Vector3) -> void:
	tween.tween_property(part, ^"global_position", by, sail_time).as_relative().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func _blow() -> void:
	breeze.play()
	create_tween().tween_property(breeze, ^"volume_db", breeze_volume, sail_time * 0.5).from(-60.0)
