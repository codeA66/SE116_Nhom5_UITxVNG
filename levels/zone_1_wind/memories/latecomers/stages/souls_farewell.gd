class_name SoulsFarewell
extends Node3D
## Đường về: thắng Khỉ Vương thì mọi người đứng thành hai hàng dẫn tới cổng gió. Cổng mở thì con khỉ nhỏ năm xưa chạy ra trả
## chiếc vòng cho người làm vườn. Rồi tất cả cùng cúi chào cáo, lần duy nhất trong cả tầng, và từng người đi về; người làm
## vườn dắt con khỉ đi sau cùng, để lại đèn và món quà. Không giữ điều khiển: người chơi muốn vào cổng lúc nào cũng được.
## Người không kịp về đêm ấy, hôm nay về đủ.

signal lined_up
## Đoàn tụ xong, bắt đầu cúi chào
signal bowing
signal all_home

## Người cuối danh sách là người làm vườn, về sau cùng
@export var souls: Array[LatecomerSoul] = []
@export var posts: Array[Marker3D] = []
@export var chime: SoulChime
@export var pickup: CharmPickup
## Ngọn đèn để lại, ẩn cho tới khi người làm vườn về
@export var left_lamp: BoatLamp
@export var little_king: LittleKing

@export_group("Nhịp")
@export_range(0.05, 5.0, 0.05, "suffix:s") var line_up_time: float = 0.9
## Cúi chậm và giữ lâu: cả tầng chỉ có một lần này
@export_range(0.05, 3.0, 0.05, "suffix:s") var bow_time: float = 0.6
@export_range(0.0, 5.0, 0.05, "suffix:s") var bow_hold: float = 0.7
@export_range(0.02, 5.0, 0.01, "suffix:s") var home_interval: float = 0.45

@export_group("Đoàn tụ")
## Người làm vườn bước ra lối đi, con khỉ dừng trước mặt (toạ độ của node này). Con khỉ ở bên phải: đứng bên trái thì bị
## ngọn đèn trên tay người làm vườn che mất
@export var keeper_spot: Vector3 = Vector3(-0.5, 0.0, 6.0)
@export var monkey_spot: Vector3 = Vector3(1.2, 0.0, 6.4)
@export_range(0.05, 3.0, 0.05, "suffix:s") var step_out_time: float = 0.7
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var stoop_angle: float = deg_to_rad(20.0)
@export_range(0.05, 3.0, 0.05, "suffix:s") var stoop_time: float = 0.45
@export_range(0.0, 3.0, 0.05, "suffix:s") var after_pat: float = 0.35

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
	await _reunite()
	bowing.emit()
	little_king.bow(deg_to_rad(24.0), bow_time, bow_hold)
	for soul: LatecomerSoul in souls:
		soul.bow(soul.bow_angle, bow_time, bow_hold)
	chime.play_run(2, souls.size())
	await _pause(bow_time * 2.0 + bow_hold + 0.3)
	for i: int in souls.size():
		if souls[i] == souls[-1]:
			await _pause(home_interval * 2.0)
			_leave_gift()
			souls[i].lamp.hide()
			await souls[i].face(global_position).finished
			little_king.go_home(_portal_position, souls[i].global_position.distance_to(_portal_position) / souls[i].walk_speed)
		var walk: Tween = souls[i].go_home(_portal_position)
		chime.play_note(i + 5)
		if souls[i] == souls[-1]:
			await walk.finished
		else:
			await _pause(home_interval)
	all_home.emit()


## Người nó đợi bao năm đang đứng ngay đó
func _reunite() -> void:
	var keeper: LatecomerSoul = souls[-1]
	var stop: Vector3 = to_global(monkey_spot)
	for soul: LatecomerSoul in souls:
		soul.face(_portal_position)
	chime.play_note(0)
	keeper.move_to(to_global(keeper_spot), stop, step_out_time)
	await little_king.come_to(Vector3(_portal_position.x, global_position.y, _portal_position.z), stop, to_global(keeper_spot))
	for soul: LatecomerSoul in souls:
		if soul != keeper:
			soul.face(stop)
	# Cúi xuống ngang tầm nó cho tới khi xoa đầu xong
	var pat_length: float = little_king.pat_time * 2.2 * little_king.pats
	keeper.bow(stoop_angle, stoop_time, little_king.hand_time * 2.0 + little_king.hold_time + pat_length)
	chime.play_run(1, 3)
	await little_king.give_ring_to(keeper)
	chime.play_run(3, little_king.pats)
	await little_king.get_patted()
	await _pause(stoop_time + after_pat)
	for soul: LatecomerSoul in souls:
		soul.face(_aisle(souls.find(soul)) if soul != keeper else stop)
	await _pause(keeper.turn_time)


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
