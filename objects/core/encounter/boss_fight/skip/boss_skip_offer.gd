class_name BossSkipOffer
extends Node
## Cho người đã thua boss được bỏ qua trận: bị hạ gục trong trận thì lưu cờ loss_flag (không mất khi chết),
## lần sau bước vào BossFight thì hỏi trước khi boss xuất hiện. Gắn vào BossFight qua ô skip_offer.
## Mỗi boss một node, nối bằng ô fight: nhiều trận trong một map không đụng nhau.
## Hiệu năng: chỉ nghe signal (trận bắt đầu / thắng, player bị hạ), không có _process.

## Vị trí của "Bỏ qua" trong danh sách lựa chọn
const SKIP_CHOICE: int = 1

@export var fight: BossFight
## Cờ "đã thua boss này", riêng từng boss, ví dụ "boss.wind_dragon.lost"
@export var loss_flag: StringName
## Tên hiện trên hộp thoại; trống = không hiện tên
@export var speaker: String = ""
@export_multiline var question: String = "Ngươi đã ngã xuống trước boss này. Bỏ qua trận này?"
@export var skip_option: String = "Bỏ qua"
@export var fight_option: String = "Đánh tiếp"
@export var ui_layer: int = 20
@export var dialogue_box_scene: PackedScene = load("res://ui/dialogue/dialogue_box.tscn")

var _player: Player
var _box: DialogueBox


func _ready() -> void:
	if fight == null:
		push_warning("%s: BossSkipOffer chưa gán fight" % get_path())
		return
	if loss_flag.is_empty():
		push_warning("%s: BossSkipOffer chưa có loss_flag, sẽ không bao giờ hỏi bỏ qua" % get_path())
	fight.started.connect(_on_fight_started)
	fight.defeated.connect(_stop_watching)


## Hỏi bỏ qua nếu đã thua boss này; trả true khi người chơi chọn bỏ qua. Chưa thua lần nào thì trả false ngay
func offer(player: Player) -> bool:
	_player = player
	if player == null or loss_flag.is_empty() or not GameState.has_flag(loss_flag):
		return false
	var controls_were_enabled := player.controls_enabled
	player.set_controls_enabled(false)
	var box := _get_box()
	# Đánh tiếp ở trên (lựa chọn mặc định), Bỏ qua ở dưới: bấm nhầm Enter không mất trận
	box.ask(question, speaker, PackedStringArray([fight_option, skip_option]))
	var choice: int = await box.finished
	box.close()
	if is_instance_valid(player):
		player.set_controls_enabled(controls_were_enabled)
	return choice == SKIP_CHOICE


func _on_fight_started(_boss: Node3D) -> void:
	if is_instance_valid(_player) and not _player.health.died.is_connected(_on_player_died):
		_player.health.died.connect(_on_player_died, CONNECT_ONE_SHOT)


func _on_player_died() -> void:
	# Lưu thẳng vào bản chụp checkpoint: chết xong cờ vẫn còn, hồi sinh chạm checkpoint là ghi file
	GameState.set_flag_permanent(loss_flag)


func _stop_watching() -> void:
	if is_instance_valid(_player) and _player.health.died.is_connected(_on_player_died):
		_player.health.died.disconnect(_on_player_died)


func _get_box() -> DialogueBox:
	if _box == null:
		var layer := CanvasLayer.new()
		layer.layer = ui_layer
		add_child(layer)
		_box = dialogue_box_scene.instantiate() as DialogueBox
		layer.add_child(_box)
	return _box
