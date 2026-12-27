class_name SoulsFarewell
extends Node3D
## Đường về: thắng Khỉ Vương thì mọi người đứng thành hai hàng dẫn tới cổng gió, cúi chào cáo. Cổng mở thì từng người đi về
## trước, người cầm đèn đi sau cùng và để lại đèn cùng món quà. Người không kịp về đêm ấy, hôm nay về đủ.

signal lined_up
signal all_home

## Người cuối danh sách là người cầm đèn, về sau cùng
@export var souls: Array[LatecomerSoul] = []
@export var posts: Array[Marker3D] = []
@export var chime: SoulChime
@export var pickup: CharmPickup
## Ngọn đèn để lại, ẩn cho tới khi người cầm đèn về
@export var left_lamp: BoatLamp

@export_group("Nhịp")
@export_range(0.05, 5.0, 0.05, "suffix:s") var line_up_time: float = 0.9
@export_range(0.02, 2.0, 0.01, "suffix:s") var bow_interval: float = 0.2
@export_range(0.02, 5.0, 0.01, "suffix:s") var home_interval: float = 0.45

var _portal_position: Vector3
var _lined: bool = false
var _leaving: bool = false


## won, opened = trạng thái từ lần chơi trước
func begin(king: GardenKingEncounter, won: bool, opened: bool, portal_position: Vector3) -> void:
	_portal_position = portal_position
	left_lamp.hide()
	if opened:
		_leave_gift()
	elif won:
		for i: int in souls.size():
			souls[i].stand(posts[i].global_position, _aisle(i))
		_lined = true
		_reveal_gift()
	else:
		king.leader.died.connect(_line_up.unbind(1), CONNECT_ONE_SHOT)


func open_way() -> void:
	if _leaving:
		return
	_leaving = true
	if not _lined:
		await lined_up
	# Cúi chào lần lượt từ phía cổng ra, mỗi người một nốt
	for i: int in souls.size():
		souls[i].bow_once()
		chime.play_note(i + 2)
		await _pause(bow_interval)
	await _pause(0.9)
	for i: int in souls.size():
		if souls[i] == souls[-1]:
			await _pause(home_interval * 2.0)
			_leave_gift()
			souls[i].lamp.hide()
			await souls[i].face(global_position).finished
			await souls[i].bow_once().finished
		var walk: Tween = souls[i].go_home(_portal_position)
		chime.play_note(i + 5)
		if souls[i] == souls[-1]:
			await walk.finished
		else:
			await _pause(home_interval)
	all_home.emit()


func _line_up() -> void:
	for i: int in souls.size():
		souls[i].move_to(posts[i].global_position, _aisle(i), line_up_time)
	await _pause(maxf(line_up_time, souls[0].descend_time) + 0.2)
	_reveal_gift()
	_lined = true
	lined_up.emit()


func _leave_gift() -> void:
	left_lamp.show()
	left_lamp.lit = true
	_reveal_gift()


## Người chơi có thể đã nhặt trước khi cổng mở
func _reveal_gift() -> void:
	if is_instance_valid(pickup):
		pickup.reveal()


## Hai hàng quay mặt vào lối đi
func _aisle(index: int) -> Vector3:
	var at: Vector3 = to_local(posts[index].global_position)
	return to_global(Vector3(0.0, at.y, at.z))


func _pause(time: float) -> void:
	var tween: Tween = create_tween()
	tween.tween_interval(maxf(time, 0.01))
	await tween.finished
