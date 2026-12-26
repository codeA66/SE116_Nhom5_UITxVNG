class_name HarborQuest
extends Node
## Người Giữ Bến giao việc thắp đèn: thêm lời thoại của bến này vào NPC, nói xong thì camera cho xem các cối (đèn chớp rồi
## tắt), sau đó ô đếm hiện ra. NPC dùng chung với khu khác nên lời thoại riêng nằm ở đây, không sửa scene NPC.
## Lời nào được nói do điều kiện và priority trong từng Dialogue quyết định: thêm lời = thêm .tres.

@export var harbor: HarborLights
@export var npc: Npc
@export var dialogues: Array[Dialogue] = []
## Cờ NPC bật khi người chơi nghe hết lời giao việc
@export var given_flag: StringName = &"level_1.story.ferry_met"
## Cảnh nhìn khắp sân, chiếu một lần sau lời giao việc
@export var cutscene: CameraCutscene
@export var counter: HarborCounter
## Camera tới nơi rồi các cối lần lượt chớp đèn, cối này sau cối kia
@export_range(0.0, 5.0, 0.05, "suffix:s") var beckon_interval: float = 0.75


func _ready() -> void:
	if harbor == null or npc == null or cutscene == null or counter == null:
		push_error("%s thiếu harbor, npc, cutscene hoặc counter" % get_path())
		return
	# NPC gán lời thoại gốc trong _ready của nó, có thể chạy sau node này
	_start.call_deferred()


func _start() -> void:
	var lines: Array[Dialogue] = npc.dialogues.duplicate()
	lines.append_array(dialogues)
	npc.dialogues = lines
	if harbor.is_complete():
		return
	harbor.completed.connect(_on_completed)
	npc.conversation_ended.connect(_on_talk_ended)
	cutscene.shot_reached.connect(_beckon_all)
	cutscene.finished.connect(counter.open)
	for mill: BeaconMill in harbor.mills:
		mill.activated.connect(_on_mill_lit)
	counter.set_count(_lit_count(), harbor.mills.size())
	if _lit_count() > 0 or (GameState.has_flag(given_flag) and not cutscene.is_pending()):
		counter.open()


func _on_talk_ended(player: Player) -> void:
	if harbor.is_complete() or not GameState.has_flag(given_flag):
		return
	if cutscene.is_pending():
		# Đợi hội thoại trả lại HUD và camera xong rồi mới quay
		cutscene.play_for.call_deferred(player)
	else:
		counter.open()


func _beckon_all() -> void:
	var tween: Tween = create_tween()
	for mill: BeaconMill in harbor.mills:
		tween.tween_callback(mill.beckon)
		tween.tween_interval(beckon_interval)


func _on_mill_lit() -> void:
	counter.set_count(_lit_count(), harbor.mills.size())
	# Cối cuối: HarborLights đã báo completed trước, ô đếm đang chờ ẩn
	if not harbor.is_complete():
		counter.open()


func _on_completed() -> void:
	counter.close()
	# Thắp xong mà chưa từng nói chuyện: khỏi giao việc nữa, nghe thẳng lời cảm ơn
	GameState.set_flag(given_flag)


func _lit_count() -> int:
	return harbor.mills.filter(func(mill: BeaconMill) -> bool: return mill.is_active()).size()
