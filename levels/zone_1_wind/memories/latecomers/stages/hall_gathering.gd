class_name HallGathering
extends Area3D
## Sảnh hiến tế đông dần: thắng một thử thách thì một người được thả ngay cạnh phần thưởng, bay về sảnh. Lần tới cáo bước vào
## sảnh thì họ hạ xuống cạnh bục của mình, thắp đèn; những người tới trước cúi chào người mới. Đủ năm người thì cả sảnh sáng.
## Vùng Area3D phủ sảnh. Hiệu năng: chỉ nghe signal, không có _process.

signal welcomed(count: int)

@export var souls: Array[LatecomerSoul] = []
## Chỗ đứng của từng người, cùng thứ tự với souls
@export var stands: Array[Marker3D] = []
## Điểm mọi người nhìn về khi đứng chờ (lối cáo đi vào)
@export var entrance: Marker3D
@export var gate: Marker3D
@export var warmth: OmniLight3D
@export var chime: SoulChime

@export_group("Nhịp")
## Đợi phần thưởng bắt đầu rơi rồi người được thả mới hiện
@export_range(0.05, 5.0, 0.05, "suffix:s") var free_delay: float = 0.6
## Đứng cách phần thưởng, về phía xa cáo
@export_range(0.0, 5.0, 0.1, "suffix:m") var free_distance: float = 1.5
@export_range(0.05, 3.0, 0.05, "suffix:s") var welcome_interval: float = 0.5
@export_range(0.02, 1.0, 0.01, "suffix:s") var bow_interval: float = 0.12

@export_group("Ánh sáng")
@export_range(0.0, 10.0, 0.05) var energy_per_soul: float = 0.8
@export_range(0.05, 5.0, 0.05, "suffix:s") var warmth_time: float = 0.8

var _freed: Array[int] = []
var _pending: Array[int] = []
var _present: Array[LatecomerSoul] = []
var _welcoming: bool = false
var _closed: bool = false


## done = cổng đã mở từ lần chơi trước: cả năm người đứng sẵn
func begin(offerings: Array[OfferingBanana], ritual: GardenOfferingRitual, done: bool) -> void:
	warmth.light_energy = 0.0
	warmth.hide()
	if done:
		for i: int in souls.size():
			souls[i].stand(stands[i].global_position, gate.global_position)
			_present.append(souls[i])
		_warm_up()
		return
	for i: int in mini(offerings.size(), souls.size()):
		offerings[i].navigation_changed.connect(_on_offering_changed.bind(offerings[i], i))
	ritual.activated.connect(_on_gate_opening)
	body_entered.connect(_on_body_entered)


## Số người đang đứng trong sảnh
func get_present_count() -> int:
	return _present.size()


## Cáo đã vào trận cuối: sảnh khuất sau cổng, mọi người rời đi để còn xuất hiện ở nơi khác
func dismiss() -> void:
	_closed = true
	_pending.clear()
	for soul: LatecomerSoul in souls:
		soul.hide()
	warmth.hide()


func _on_offering_changed(offering: OfferingBanana, index: int) -> void:
	if not offering.was_rewarded or index in _freed or _closed:
		return
	_freed.append(index)
	# Lúc này phần thưởng còn nằm ở chỗ sẽ rơi xuống
	var landing: Vector3 = offering.global_position
	await _pause(free_delay)
	if _closed:
		return
	var savior: Vector3 = _savior_position(landing)
	var away: Vector3 = landing - savior
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3.FORWARD
	souls[index].departed.connect(_on_departed.bind(index), CONNECT_ONE_SHOT)
	souls[index].free_at(landing + away.normalized() * free_distance, savior)
	chime.play_note(_freed.size() - 1)


func _on_departed(_soul: LatecomerSoul, index: int) -> void:
	_pending.append(index)
	for body: Node3D in get_overlapping_bodies():
		if body is Player:
			_welcome()
			return


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		_welcome()


## Từng người một, để người chơi kịp thấy sảnh đông lên
func _welcome() -> void:
	if _welcoming:
		return
	_welcoming = true
	while not _pending.is_empty():
		var index: int = _pending.pop_front()
		var soul: LatecomerSoul = souls[index]
		soul.arrive(stands[index].global_position, entrance.global_position)
		await soul.arrived
		if _closed:
			break
		# Mỗi người có mặt là một nốt: càng đông tiếng chuông càng dài và cao
		chime.play_run(0, _present.size() + 1)
		for other: LatecomerSoul in _present:
			other.bow_once()
			await _pause(bow_interval)
		_present.append(soul)
		_warm_up()
		welcomed.emit(_present.size())
		await _pause(welcome_interval)
	_welcoming = false


## Cổng mở: cả sảnh quay về phía cổng, lần lượt cúi đầu tiễn cáo
func _on_gate_opening() -> void:
	chime.play_run(3, 8)
	_warm_up(1.5)
	for soul: LatecomerSoul in _present:
		soul.face(gate.global_position)
	await _pause(0.6)
	for soul: LatecomerSoul in _present:
		if _closed:
			return
		soul.bow_once()
		await _pause(bow_interval)


func _warm_up(boost: float = 1.0) -> void:
	warmth.show()
	create_tween().tween_property(warmth, ^"light_energy", energy_per_soul * _present.size() * boost, warmth_time)


func _savior_position(fallback: Vector3) -> Vector3:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	return player.global_position if player != null else fallback


func _pause(time: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(maxf(time, 0.01))
	await tween.finished
