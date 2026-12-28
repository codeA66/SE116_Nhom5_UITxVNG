class_name MemoryPortal
extends Area3D
## Cổng vào một ký ức: player bước vào vùng này thì mực nuốt cảnh hiện tại, cảnh xưa được dựng ở chỗ xa (stage_origin)
## trong cùng khu, chơi xong hoặc bỏ qua thì về return_point. Mỗi ký ức chỉ tự mở một lần (persistent_id).
## Muốn người chơi tự quyết lúc vào: tắt opens_on_enter rồi gọi open() từ thứ mời họ (vật, linh hồn bấm tương tác được).
## Không đổi khu, không phần thưởng: máu, năng lượng trả về như lúc vào. Chết trong ký ức thì dựng lại cảnh từ đầu.
## Ở trong ký ức luôn có nút giữ để bỏ qua (SkipButton).
## Thêm ký ức = đặt thêm một cổng với memory_scene khác, không sửa file này.

signal entered
## Cáo vừa đứng ở cảnh xưa, màn hình còn kín mực: chỗ để dọn hiệu ứng ở cảnh hiện tại mà người chơi không thấy
signal arrived
signal left

enum Phase { WAITING, CROSSING, INSIDE, DONE }

const MIN_TRIGGER_SIZE: float = 0.5

@export var memory_scene: PackedScene
## Cờ "đã xem ký ức này", riêng từng ký ức
@export var persistent_id: StringName
## Chỉ mở khi đã có cờ này (ví dụ đã nhặt kiếm). Để trống = mở ngay
@export var required_flag: StringName
## Chỗ cáo đứng khi về hiện tại; quay mặt theo hướng -Z của node
@export var return_point: Marker3D
## Chỗ dựng cảnh xưa (toạ độ thế giới): đủ xa để không thấy và không chạm cảnh hiện tại
@export var stage_origin: Vector3 = Vector3(600.0, 0.0, 0.0)
## Bước vào vùng là mở. Tắt = vùng không dùng tới, chỉ mở khi có thứ gọi open()
@export var opens_on_enter: bool = true
@export var trigger_size: Vector3 = Vector3(10.0, 4.0, 2.0)
@export var skip_label: String = "Giữ để bỏ qua"
## Vào ký ức với đầy máu (ra thì vẫn trả lại máu cũ): vừa đánh xong một trận mà vào đánh tiếp thì không bị oan
@export var heal_on_enter: bool = true
## Màu mép mực lúc rách ra: ấm khi về ngày xưa, lạnh khi trở lại hiện tại
@export var past_edge: Color = Color(1.0, 0.72, 0.36)
@export var present_edge: Color = Color(0.55, 0.85, 1.0)

@export_group("Cảnh hiện tại")
@export var world_environment: WorldEnvironment
## Ẩn trong lúc ở quá khứ: nắng, biển mây, phông nền... những thứ trải khắp thế giới nên vẫn thấy từ chỗ dựng cảnh xưa
@export var hide_in_past: Array[Node3D] = []

@export_group("Nạp trước")
## Hiệu ứng (PackedScene) hoặc vật liệu (Material) chỉ sinh ra lúc đang diễn: dịch shader sẵn khi vào khu
@export var warmup_sources: Array[Resource] = []

var _phase: Phase = Phase.WAITING
var _stage: MemoryStage
## Cảnh đã diễn xong nhưng mực chưa rách hết: đợi vào hẳn rồi mới về
var _stage_finished: bool = false
var _player: Player
var _present_environment: Environment
var _was_visible: Array[bool] = []
var _health_before: int = 0
var _energy_before: int = 0

@onready var ink: MemoryInk = $Ink
@onready var _shape: CollisionShape3D = $Shape
@onready var _skip_button: MemorySkipButton = $SkipButton


func _ready() -> void:
	if memory_scene == null or return_point == null or (not persistent_id.is_empty() and GameState.has_flag(persistent_id)):
		_phase = Phase.DONE
		set_deferred(&"monitoring", false)
		return
	if not opens_on_enter:
		set_deferred(&"monitoring", false)
	(_shape.shape as BoxShape3D).size = trigger_size.max(Vector3.ONE * MIN_TRIGGER_SIZE)
	_shape.position.y = trigger_size.y * 0.5
	_skip_button.held.connect(skip)
	_skip_button.press_changed.connect(_on_skip_pressed)
	# Cảnh xưa chưa nằm trong cây nên ShaderWarmup không tự thấy
	add_to_group(ShaderWarmup.SOURCE_GROUP)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _exit_tree() -> void:
	if is_instance_valid(_player):
		_player.unregister_local_respawn(_restart)


func get_shader_warmup_sources() -> Array:
	var sources: Array = [memory_scene, ink.material_override]
	sources.append_array(warmup_sources)
	return sources


## Đã xem rồi (hoặc thiếu cấu hình): không bao giờ mở nữa
func is_finished() -> bool:
	return _phase == Phase.DONE


func can_open() -> bool:
	return _phase == Phase.WAITING and _requirement_met()


## Mở theo yêu cầu người chơi, mực loang ra từ source (để trống = từ chân cáo). Source phải ở gần cáo: xa quá thì mực
## không phủ kín được màn hình
func open(player: Player, source: Node3D = null) -> void:
	if not can_open():
		return
	_player = player
	_enter(source)


func is_inside_memory() -> bool:
	return is_instance_valid(_stage)


func get_stage() -> MemoryStage:
	return _stage


func can_skip() -> bool:
	return _phase == Phase.INSIDE and is_instance_valid(_player) and not _player.health.is_dead()


func skip() -> void:
	if can_skip():
		_leave()


func _on_body_entered(body: Node3D) -> void:
	if _phase != Phase.WAITING or not body is Player:
		return
	_player = body as Player
	if _requirement_met():
		_enter()
	elif not GameState.progress_changed.is_connected(_on_progress_changed):
		# Có cờ trong lúc đang đứng sẵn trong vùng: nghe tín hiệu thay vì kiểm tra mỗi khung
		GameState.progress_changed.connect(_on_progress_changed)


func _on_body_exited(body: Node3D) -> void:
	if body == _player:
		_stop_waiting()


func _on_progress_changed() -> void:
	if _phase == Phase.WAITING and _requirement_met():
		_enter()


func _requirement_met() -> bool:
	return required_flag.is_empty() or GameState.has_flag(required_flag)


func _stop_waiting() -> void:
	if GameState.progress_changed.is_connected(_on_progress_changed):
		GameState.progress_changed.disconnect(_on_progress_changed)


func _enter(source: Node3D = null) -> void:
	if _player.health.is_dead():
		return
	_stop_waiting()
	set_deferred(&"monitoring", false)
	_health_before = _player.health.current_health
	_energy_before = _player.energy.current
	# Tâm mực là một điểm riêng: loang từ source, sang quá khứ thì chuyển theo cáo để rách ra quanh cáo
	var origin := Marker3D.new()
	(source if source != null else _player as Node3D).add_child(origin)
	await _cross(_show_past.bind(origin), past_edge, origin)
	origin.queue_free()
	_phase = Phase.INSIDE
	entered.emit()
	if _stage_finished:
		skip()
	else:
		_skip_button.offer(skip_label)


func _leave() -> void:
	# Ghi trước khi về: chết hay thoát ra sau đó cũng không phải xem lại
	GameState.set_flag_permanent(persistent_id)
	await _cross(_show_present, present_edge, _player)
	_phase = Phase.DONE
	left.emit()


## Khoá điều khiển tới khi màn kín mực, trả lại ngay khi cảnh mới bắt đầu lộ ra. Mực loang từ focus
func _cross(swap: Callable, edge: Color, focus: Node3D) -> void:
	_phase = Phase.CROSSING
	_skip_button.withdraw()
	_player.set_controls_enabled(false)
	_player.set_damage_protection(self, true)
	await ink.play(focus, edge, swap)
	_player.set_damage_protection(self, false)


func _show_past(ink_origin: Node3D) -> void:
	_was_visible.clear()
	for node: Node3D in hide_in_past:
		_was_visible.append(node.visible)
		node.visible = false
	_build_stage()
	if world_environment != null and _stage.environment != null:
		_present_environment = world_environment.environment
		world_environment.environment = _stage.environment
	_player.register_local_respawn(_restart)
	_player.teleport(_stage.entry.global_position, _facing_of(_stage.entry))
	ink_origin.reparent(_player, false)
	ink_origin.reset_physics_interpolation()
	if heal_on_enter:
		_player.health.set_current_health(_player.health.max_health)
	_player.set_controls_enabled(true)
	arrived.emit()
	_stage.begin(_player)


func _show_present() -> void:
	_player.unregister_local_respawn(_restart)
	_drop_stage()
	for i: int in hide_in_past.size():
		hide_in_past[i].visible = _was_visible[i]
	if _present_environment != null:
		world_environment.environment = _present_environment
	_player.health.set_current_health(_health_before)
	_player.energy.set_current(_energy_before)
	_player.teleport(return_point.global_position, _facing_of(return_point))
	_player.set_controls_enabled(true)


## Player gọi (register_local_respawn) khi diễn xong cảnh ngã
func _restart(player: Player) -> void:
	_drop_stage()
	_build_stage()
	player.revive_locally(_stage.entry.global_position, _facing_of(_stage.entry))
	_stage.begin(player)


func _build_stage() -> void:
	_stage_finished = false
	_stage = memory_scene.instantiate() as MemoryStage
	# Tách khỏi biến đổi của cổng và đặt chỗ trước khi vào cây: mọi node con khởi động ở đúng toạ độ
	_stage.top_level = true
	_stage.position = stage_origin
	add_child(_stage)
	_stage.finished.connect(_on_stage_finished)


func _drop_stage() -> void:
	if not is_instance_valid(_stage):
		return
	remove_child(_stage)
	_stage.queue_free()
	_stage = null


## Chuột trái cũng là nút đánh: đang giữ nút bỏ qua thì cáo không chém
func _on_skip_pressed(pressed: bool) -> void:
	if is_instance_valid(_player):
		_player.set_attack_blocked_by_ui(pressed)


func _on_stage_finished() -> void:
	_stage_finished = true
	# Vừa gục đúng lúc cảnh kết thúc thì skip() không làm gì, _restart sẽ dựng lại
	skip()


func _facing_of(point: Node3D) -> Vector3:
	return -point.global_basis.z
