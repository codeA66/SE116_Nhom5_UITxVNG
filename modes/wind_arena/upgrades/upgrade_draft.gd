class_name UpgradeDraft
extends Node
## Lượt chọn nâng cấp giữa hai đợt: hỏi cáo của máy này, chờ các bạn, hết giờ thì tự chọn giúp.
## finished chỉ có nghĩa ở máy chủ phòng; các máy khác đóng bảng khi chủ phòng ra lệnh đi tiếp.

## Cáo của máy này vừa chọn. upgrade = null: không còn gì để chọn
signal picked(fox: ArenaFox, upgrade: ArenaUpgrade)
signal finished

@export var pool: UpgradePool
## Chạy thử không cần bảng thì để trống
@export var panel: UpgradePick
@export_range(1, 6) var choices: int = 3
@export_range(1.0, 120.0, 0.5, "suffix:s") var time_limit: float = 15.0
## Lựa chọn của người mạng chậm có thể tới trễ: chờ thêm chừng này rồi mới đi tiếp
@export_range(0.0, 10.0, 0.1, "suffix:s") var grace: float = 2.5

var _is_open: bool = false
var _time_left: float = 0.0
var _waiting: Array[ArenaFox] = []
## Cáo của máy này đang được hỏi, và những con còn chờ tới lượt hỏi (chung một bàn phím)
var _asking: ArenaFox
var _queue: Array[ArenaFox] = []
var _offers: Array[ArenaUpgrade] = []


func _ready() -> void:
	set_process(false)
	if panel:
		panel.chosen.connect(choose)


func _process(delta: float) -> void:
	_time_left -= delta
	if panel:
		panel.show_time(maxf(_time_left, 0.0))
	if _time_left <= 0.0:
		_choose_for_player()
	if _time_left <= -grace:
		_finish()


func is_open() -> bool:
	return _is_open


func get_offers() -> Array[ArenaUpgrade]:
	return _offers


func open(foxes: Array[ArenaFox]) -> void:
	_is_open = true
	_time_left = time_limit
	_waiting = foxes.duplicate()
	_queue = foxes.filter(func(fox: ArenaFox) -> bool: return fox.is_local)
	set_process(true)
	_ask_next()


## Đi tiếp: ai chưa kịp chọn ở máy này thì nhận ngẫu nhiên
func close() -> void:
	if not _is_open:
		return
	_choose_for_player()
	_is_open = false
	_waiting.clear()
	set_process(false)
	if panel:
		panel.close()


func choose(index: int) -> void:
	if _asking == null or index < 0 or index >= _offers.size():
		return
	_settle(_offers[index])


## Bạn ở máy khác vừa chọn
func accept_pick(fox: ArenaFox, upgrade: ArenaUpgrade) -> void:
	if upgrade and not fox.upgrades.has(upgrade):
		fox.upgrades.add(upgrade)
	remove(fox)


## Chọn xong, hoặc vừa thoát khỏi phòng: không chờ người này nữa
func remove(fox: ArenaFox) -> void:
	if fox not in _waiting:
		return
	_waiting.erase(fox)
	if _waiting.is_empty():
		_finish()
	elif _asking == null and panel:
		panel.show_waiting(_waiting)


func _ask_next() -> void:
	_offers = []
	_asking = null
	if _queue.is_empty():
		if panel and not _waiting.is_empty():
			panel.show_waiting(_waiting)
		return
	_asking = _queue.pop_front()
	_offers = pool.draw_offers(_asking, choices)
	if _offers.is_empty():
		_settle(null)
		return
	# Bấm chuột chọn thẻ thì không được chém luôn
	_asking.set_controls_enabled(false)
	if panel:
		panel.show_offers(_asking, _offers)


func _settle(upgrade: ArenaUpgrade) -> void:
	var fox := _asking
	fox.set_controls_enabled(true)
	# Báo trước khi áp dụng: máy khác phải biết máu tối đa mới rồi mới nhận số máu mới
	picked.emit(fox, upgrade)
	if upgrade:
		fox.upgrades.add(upgrade)
	_ask_next()
	remove(fox)


func _choose_for_player() -> void:
	while _asking:
		_settle(_offers.pick_random())


func _finish() -> void:
	if not is_processing():
		return
	set_process(false)
	finished.emit()
