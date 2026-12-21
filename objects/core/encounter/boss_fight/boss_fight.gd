class_name BossFight
extends Node3D
## Trận boss theo phòng: player bước vào Trigger thì boss (boss_scene) xuất hiện tại Spawn và nhắm player.
## Boss phát boss_defeated (Boss1) hoặc died thì lưu cờ persistent_id, phát defeated / activated (nguồn cho cổng,
## FlagReveal cổng ra...). Đã thắng từ trước thì không có boss, is_active() đúng ngay.
## Boss chưa vào cây cho tới khi bắt đầu: không đuổi player từ xa, không tốn xử lý.
## visible_before_start: boss đứng sẵn tại Spawn (tạm dừng xử lý: không đuổi, không đánh, không va chạm), thức khi bắt đầu.
## sight_range > 0: vùng kích hoạt là hình cầu quanh Spawn (tầm nhìn của boss) thay cho hộp trigger_size.
## prepare_on_load: boss được dựng sẵn lúc vào khu (màn còn tối) rồi tách khỏi cây; lúc trận bắt đầu chỉ gắn lại.
## Đưa boss vào cây lần đầu (chạy _ready của cả nghìn node) tốn ~100 ms, giữa cảnh mở màn là một cú giật thấy rõ;
## gắn lại boss đã _ready chỉ tốn vài ms. Boss chờ cũng được đưa cho ShaderWarmup dịch shader trước.
## Hiệu năng: chỉ nghe body_entered và signal của boss.

signal started(boss: Node3D)
## Sắp chiếu cắt cảnh mở màn (introduction nghe signal này qua trigger_source / trigger_signal)
signal intro_requested
signal defeated
signal activated

@export var boss_scene: PackedScene
@export var persistent_id: StringName
## Hộp kích hoạt (m), tâm đáy ở gốc node
@export var trigger_size: Vector3 = Vector3(24.0, 4.0, 24.0)
@export_range(0.0, 1.0, 0.05) var defeat_trauma: float = 0.6
## Chờ bao lâu (s) sau khi player bước vào mới cho boss xuất hiện. 0 = ngay
@export_range(0.0, 10.0, 0.1) var start_delay: float = 0.0
## Boss đứng sẵn trong phòng (ngủ yên) từ lúc vào khu, thức khi trận bắt đầu
@export var visible_before_start: bool = false
## Tầm nhìn của boss (m): player vào trong bán kính này quanh Spawn thì bắt đầu. 0 = dùng hộp trigger_size
@export_range(0.0, 50.0, 0.5) var sight_range: float = 0.0
## Cắt cảnh mở màn: chiếu xong trận mới bắt đầu. Đã xem (cờ của cutscene) thì đánh ngay. Để trống = không có
@export var introduction: CameraCutscene
## Hỏi bỏ qua trận trước khi boss xuất hiện (ví dụ người chơi đã thua boss này). Để trống = luôn đánh
@export var skip_offer: BossSkipOffer
## Dựng sẵn boss lúc vào khu rồi tách khỏi cây, tránh giật lúc boss xuất hiện (chỉ khi không visible_before_start)
@export var prepare_on_load: bool = true

var boss: Node3D
var is_defeated: bool = false

var _running: bool = false

@onready var _trigger: Area3D = $Trigger
@onready var _trigger_shape: CollisionShape3D = $Trigger/CollisionShape3D
@onready var _spawn: Marker3D = $Spawn


func _ready() -> void:
	if sight_range > 0.0:
		var sphere := SphereShape3D.new()
		sphere.radius = sight_range
		_trigger_shape.shape = sphere
		_trigger_shape.position = _spawn.position
	else:
		var box: BoxShape3D = (_trigger_shape.shape as BoxShape3D).duplicate() as BoxShape3D
		box.size = trigger_size
		_trigger_shape.shape = box
		_trigger_shape.position = Vector3(0.0, trigger_size.y * 0.5, 0.0)
	if not persistent_id.is_empty() and GameState.has_flag(persistent_id):
		is_defeated = true
		_trigger.monitoring = false
		return
	_trigger.body_entered.connect(_on_body_entered)
	if visible_before_start and boss_scene != null:
		_place_boss()
		# Ngủ yên: dừng xử lý (gồm cả va chạm, cảm biến) tới khi trận bắt đầu
		boss.process_mode = Node.PROCESS_MODE_DISABLED
	elif prepare_on_load and boss_scene != null:
		# Vào cây một lần cho _ready chạy lúc màn còn tối, rồi tách ra: không xử lý, không va chạm, không bị nhắm
		_place_boss()
		_release_cameras(boss)
		remove_child(boss)
		add_to_group(ShaderWarmup.SOURCE_GROUP)


func _exit_tree() -> void:
	# Boss dựng sẵn chưa xuất hiện không có cha: tự giải phóng để không rò bộ nhớ
	if is_instance_valid(boss) and boss.get_parent() == null:
		boss.free()
		boss = null


## ShaderWarmup gọi lúc vào khu: boss dựng sẵn nằm ngoài cây nên phải tự đưa ra
func get_shader_warmup_sources() -> Array:
	if is_instance_valid(boss) and boss.get_parent() == null:
		return [boss]
	return []


func is_active() -> bool:
	return is_defeated


## Trận đã bắt đầu (boss đã thức / xuất hiện)
func is_running() -> bool:
	return _running


## Tính là đã thắng mà không cho boss ra (người chơi chọn bỏ qua): lưu cờ, mở cổng, hiện thưởng như thắng thật
func skip() -> void:
	if is_defeated or _running:
		return
	if boss:
		_discard_boss(boss)
		boss = null
	_on_boss_defeated()


## Dùng trong chế độ Chơi thật (phím I / O): vô hiệu hóa trigger/cắt cảnh để điều khiển boss thủ công hoặc thay boss khác.
func suppress_for_lab(remove_boss: bool = true) -> void:
	_running = true
	if is_instance_valid(_trigger):
		_trigger.monitoring = false
		_trigger.set_deferred(&"monitoring", false)
	if introduction and introduction.is_processing():
		introduction.cancel_playback()
	if remove_boss and is_instance_valid(boss):
		var old_boss := boss
		boss = null
		_discard_boss(old_boss)


func _on_body_entered(body: Node3D) -> void:
	if _running or is_defeated or not body is Player or boss_scene == null:
		return
	_trigger.set_deferred(&"monitoring", false)
	if introduction and introduction.is_pending():
		intro_requested.emit()
		await introduction.finished
		if not is_inside_tree() or not is_instance_valid(body):
			return
	if start_delay > 0.0:
		await get_tree().create_timer(start_delay, false).timeout
		if not is_inside_tree() or not is_instance_valid(body):
			return
	if skip_offer:
		var skip_chosen: bool = await skip_offer.offer(body as Player)
		if not is_inside_tree() or not is_instance_valid(body):
			return
		if skip_chosen:
			skip()
			return
	_spawn_boss.call_deferred(body)


func _place_boss() -> void:
	boss = boss_scene.instantiate() as Node3D
	add_child(boss)
	boss.global_transform = _spawn.global_transform


func _spawn_boss(player: Node3D) -> void:
	if _running or not is_instance_valid(player):
		return
	_running = true
	if boss == null:
		_place_boss()
	elif boss.get_parent() == null:
		add_child(boss)
		boss.global_transform = _spawn.global_transform
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	if &"target" in boss:
		boss.set(&"target", player)
	# Boss nghe player_spawned của khu lúc _ready; player đã có sẵn nên gán thẳng mục tiêu
	if &"target_player" in boss:
		boss.set(&"target_player", player)
	if boss.has_signal(&"boss_defeated"):
		boss.connect(&"boss_defeated", _on_boss_defeated, CONNECT_ONE_SHOT)
	elif boss.has_signal(&"died"):
		boss.connect(&"died", _on_boss_defeated.unbind(1), CONNECT_ONE_SHOT)
	started.emit(boss)


## Lúc dựng sẵn player chưa có camera, Godot tự lấy camera cảnh cắt đầu tiên của boss làm camera chính.
## Camera đang là chính mà bị tách khỏi cây vẫn giữ cờ current, gắn lại lúc vào trận sẽ giành mất camera của player
## (Ashwing: hết màn mở đầu camera về P2DeathCamera ở gốc toạ độ). Bỏ cờ trước khi tách; false: không tự chọn camera khác
func _release_cameras(node: Node) -> void:
	for camera: Node in node.find_children("*", "Camera3D", true, false):
		(camera as Camera3D).clear_current(false)


## Boss dựng sẵn còn ngoài cây thì queue_free không chạy được trong vòng xử lý của cây: giải phóng ngay
func _discard_boss(node: Node3D) -> void:
	if node.get_parent() == null:
		node.free()
	else:
		node.queue_free()


func _on_boss_defeated() -> void:
	if is_defeated:
		return
	is_defeated = true
	if not persistent_id.is_empty():
		GameState.set_flag(persistent_id)
	if defeat_trauma > 0.0:
		ScreenShake.add_trauma(defeat_trauma)
	defeated.emit()
	activated.emit()
