class_name HallGathering
extends Area3D
## Sảnh hiến tế sống dậy: thắng một thử thách thì một người được thả ngay cạnh phần thưởng, bay về sảnh. Lần tới cáo bước vào
## sảnh thì họ hạ xuống chỗ của mình, thắp đèn, bày ra món quà rồi làm lại việc ngày xưa. Đủ năm người thì cả sảnh sáng.
## Vùng Area3D phủ sảnh. Hiệu năng: chỉ nghe signal, không có _process; cáo ra khỏi sảnh thì mọi người dừng tay.

signal welcomed(count: int)

@export var souls: Array[LatecomerSoul] = []
## Chỗ của từng người, cùng thứ tự với souls
@export var stands: Array[WorkSpot] = []
## Điểm nhìn về lúc vừa tới (lối cáo đi vào)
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

@export_group("Ánh sáng")
@export_range(0.0, 10.0, 0.05) var energy_per_soul: float = 0.8
@export_range(0.05, 5.0, 0.05, "suffix:s") var warmth_time: float = 0.8

@export_group("Khỉ Vương ghé")
## Nấp sau lưng cáo bấy nhiêu mét, đứng cách nhau bấy nhiêu mét
@export_range(0.0, 10.0, 0.1, "suffix:m") var shelter_distance: float = 2.3
@export_range(0.1, 5.0, 0.1, "suffix:m") var shelter_spacing: float = 1.6
## Khoảng trống để nấp, phía nam hàng bệ (toạ độ của sảnh): x = nửa bề rộng, y..z = từ đâu tới đâu. Xa hơn nữa thì tường nam
## che mất, người chơi không thấy ai
@export var shelter_area: Vector3 = Vector3(13.0, 2.8, 3.4)
## Lối vào không bị tường che nên được lùi sâu hơn: x = nửa bề rộng lối, y = lùi tới đâu
@export var shelter_doorway: Vector2 = Vector2(2.6, 6.4)
@export_range(0.0, 1.0, 0.01, "suffix:s") var snuff_interval: float = 0.09

var _freed: Array[int] = []
var _pending: Array[int] = []
var _present: Array[LatecomerSoul] = []
var _welcoming: bool = false
## Cổng trong đã mở: ai cũng dừng tay nhìn theo cáo
var _gate_open: bool = false
var _closed: bool = false
var _watched: bool = false
## Khỉ Vương vừa ghé: mọi người đang nấp, chưa ai làm việc
var _hushed: bool = false
var _warmth_tween: Tween


## done = cổng đã mở từ lần chơi trước: cả năm người đang làm việc sẵn
func begin(offerings: Array[OfferingBanana], ritual: GardenOfferingRitual, done: bool) -> void:
	warmth.light_energy = 0.0
	warmth.hide()
	for soul: LatecomerSoul in souls:
		if soul.trade != null:
			soul.trade.beat.connect(_on_beat)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if done:
		keep_gifts()
		for i: int in souls.size():
			souls[i].stand(stands[i].global_position, entrance.global_position)
			_present.append(souls[i])
			souls[i].work(stands[i])
			souls[i].set_awake(false)
		_warm_up()
		return
	for i: int in mini(offerings.size(), souls.size()):
		offerings[i].navigation_changed.connect(_on_offering_changed.bind(offerings[i], i))
	ritual.activated.connect(_on_gate_opening)


## Số người đang có mặt trong sảnh
func get_present_count() -> int:
	return _present.size()


## Cáo đang ở trong khu. Tìm qua PickupCollector vì đó là nhóm duy nhất cáo luôn có mặt (không có nhóm "player")
static func find_fox(tree: SceneTree) -> Player:
	var collector: Node = tree.get_first_node_in_group(PickupCollector.GROUP)
	return collector.owner as Player if collector != null else null


func get_present() -> Array[LatecomerSoul]:
	return _present


func is_watched() -> bool:
	return _watched


func is_gate_open() -> bool:
	return _gate_open


## Chờ cho tới khi không còn ai đang hạ xuống
func settled() -> void:
	while _welcoming:
		await get_tree().physics_frame


## Có kẻ lạ nhảy vào: ai cũng chạy ra nấp sau lưng cáo
func take_shelter(fox: Vector3, threat: Vector3) -> void:
	if _closed or _present.is_empty():
		return
	_hushed = true
	var at: Vector3 = to_local(fox)
	var away: Vector3 = at - to_local(threat)
	away.y = 0.0
	var center: Vector3 = at + (away.normalized() if away.length() > 0.05 else Vector3.BACK) * shelter_distance
	var in_doorway: bool = absf(at.x) < shelter_doorway.x
	var spacing: float = shelter_spacing
	var reach: float = shelter_area.x
	var deepest: float = shelter_area.z
	if in_doorway:
		spacing = minf(spacing, shelter_doorway.x * 2.0 / maxf(_present.size() - 1.0, 1.0))
		reach = shelter_doorway.x
		deepest = shelter_doorway.y
	reach = maxf(reach - spacing * (_present.size() - 1.0) * 0.5, 0.0)
	center.x = clampf(center.x, -reach, reach)
	center.z = clampf(center.z, shelter_area.y, deepest)
	# Sau lưng cáo hết chỗ: chừa khoảng giữa ra, nấp hai bên
	var crowded: bool = Vector2(center.x - at.x, center.z - at.z).length() < 1.2
	# Xếp theo thứ tự trái sang phải để đường chạy không cắt nhau
	var row: Array[LatecomerSoul] = _present.duplicate()
	row.sort_custom(func(a: LatecomerSoul, b: LatecomerSoul) -> bool: return a.global_position.x < b.global_position.x)
	for i: int in row.size():
		var aside: float = (float(i) - float(row.size() - 1) * 0.5) * spacing
		if crowded:
			aside += 1.0 if aside >= 0.0 else -1.0
		var spot: Vector3 = to_global(Vector3(center.x + aside, 0.0, center.z))
		row[i].cower([_lane(row[i].global_position), spot], threat)


## Đèn tắt lần lượt; đường đi vẫn sáng bằng nắng của map
func go_dark() -> void:
	if _closed:
		return
	_tween_warmth(0.0, 0.25)
	for soul: LatecomerSoul in _present.duplicate():
		soul.snuff()
		await _pause(snuff_interval)


## Đèn sáng lại, ai về việc nấy
func recover() -> void:
	if _closed or not _hushed:
		return
	_hushed = false
	chime.play_run(0, _present.size() + 3)
	_warm_up(1.5 if _gate_open else 1.0)
	for soul: LatecomerSoul in _present.duplicate():
		var spot: WorkSpot = stands[souls.find(soul)]
		soul.relight()
		if _gate_open:
			soul.attend(gate.global_position)
		elif _watched:
			soul.resume([_lane(soul.global_position), _lane(spot.global_position)], spot)
		else:
			soul.stand(spot.global_position, entrance.global_position)
			soul.work(spot)
			soul.set_awake(false)
		await _pause(snuff_interval)
		if _closed:
			return
	# Có người được thả đúng lúc cả sảnh đang nấp
	if _watched:
		_welcome()


## Quà của mọi người đã nằm sẵn trong sảnh từ lần chơi trước
func keep_gifts() -> void:
	for spot: WorkSpot in stands:
		spot.gift.appear(true)


## Cáo đã vào trận cuối: sảnh khuất sau cổng, mọi người rời đi để còn xuất hiện ở nơi khác. Quà ở lại
func dismiss() -> void:
	_closed = true
	_pending.clear()
	for soul: LatecomerSoul in souls:
		soul.vanish()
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
	if _watched:
		_welcome()


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		_set_watched(true)
		_welcome()


func _on_body_exited(body: Node3D) -> void:
	if body is Player:
		_set_watched(false)


## Không ai nhìn thì không cần diễn
func _set_watched(watched: bool) -> void:
	_watched = watched
	if _closed:
		return
	for soul: LatecomerSoul in _present:
		soul.set_awake(watched)


## Từng người một, để người chơi kịp thấy sảnh đông lên
func _welcome() -> void:
	if _welcoming or _hushed:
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
		stands[index].gift.appear()
		_present.append(soul)
		if _gate_open:
			soul.attend(gate.global_position)
		else:
			soul.work(stands[index])
			soul.set_awake(_watched)
		_warm_up()
		welcomed.emit(_present.size())
		await _pause(welcome_interval)
	_welcoming = false


## Cổng mở: mọi người dừng tay, nhìn theo cáo
func _on_gate_opening() -> void:
	_gate_open = true
	chime.play_run(3, 8)
	if _hushed:
		return
	_warm_up(1.5)
	for soul: LatecomerSoul in _present:
		soul.attend(gate.global_position)


## Trống gõ một tiếng thì ai có mặt cũng nhún
func _on_beat() -> void:
	if _closed:
		return
	for soul: LatecomerSoul in _present:
		soul.bounce()


func _warm_up(boost: float = 1.0) -> void:
	warmth.show()
	_tween_warmth(energy_per_soul * _present.size() * boost, warmth_time)


func _tween_warmth(energy: float, time: float) -> void:
	if _warmth_tween:
		_warmth_tween.kill()
	_warmth_tween = create_tween()
	_warmth_tween.tween_property(warmth, ^"light_energy", energy, time)


## Kẽ hở gần nhất giữa các bệ, để chạy qua hàng bệ mà không xuyên vào bệ (chỗ đứng của mọi người đều nằm ở kẽ)
func _lane(from: Vector3) -> Vector3:
	var at: Vector3 = to_local(from)
	var best: float = INF
	for spot: WorkSpot in stands:
		var x: float = to_local(spot.global_position).x
		if absf(x - at.x) < absf(best - at.x):
			best = x
	return to_global(Vector3(best, 0.0, shelter_area.y))


func _savior_position(fallback: Vector3) -> Vector3:
	var player: Player = find_fox(get_tree())
	return player.global_position if player != null else fallback


func _pause(time: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(maxf(time, 0.01))
	await tween.finished
