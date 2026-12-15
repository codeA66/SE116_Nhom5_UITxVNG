class_name SpiritSummon
extends Node3D
## Gắn vào miếu: bấm tương tác thì tinh linh (một Npc) hiện ra ở Anchor, nói chuyện và mở dịch vụ của nó, xong thì tan đi.
## Không biết tinh linh là ai hay bán gì: đổi spirit_scene là đổi người. Miếu mới chỉ cần thêm scene này làm con.
## Cha là Checkpoint thì chỉ gọi được khi checkpoint đó đang sáng.
## Hiệu năng: tinh linh chỉ được tạo ở lần gọi đầu rồi giữ lại; không có _process.

## Tinh linh bắt đầu hiện ra
signal summoned(player: Player)
## Tinh linh đã tan hẳn, gọi lại được
signal dismissed

@export var spirit_scene: PackedScene
@export var prompt_text: String = "GỌI THỎ NGỌC"
## Nhóm lời chào dùng khi gọi ở miếu này (Bãi Tập có lời riêng)
@export var greeting_context: StringName = Npc.CONTEXT_GREETING

## Tắt tạm (ví dụ đang có trận đánh): gợi ý cũng ẩn
var enabled: bool = true

var _spirit: Npc
var _form: SpiritForm
var _busy: bool = false

@onready var _interactable: InteractableComponent = $InteractableComponent
@onready var _anchor: Marker3D = $Anchor
@onready var _checkpoint: Checkpoint = get_parent() as Checkpoint


func _ready() -> void:
	if spirit_scene == null:
		push_error("%s: SpiritSummon cần spirit_scene" % get_path())
		_interactable.enabled = false
		return
	_interactable.prompt_text = prompt_text
	_interactable.availability_check = _can_summon
	_interactable.interacted.connect(_on_interacted)


func is_busy() -> bool:
	return _busy


## Tinh linh đang có trong cảnh (null = chưa gọi lần nào)
func get_spirit() -> Npc:
	return _spirit


func summon(player: Player) -> void:
	if player == null or not _can_summon(player):
		return
	_busy = true
	if _spirit == null:
		_create_spirit()
		# FSM của Npc vào state đầu trong _ready; chờ một nhịp để chắc chắn đã nhận được talk_requested
		await get_tree().process_frame
		if not is_instance_valid(player):
			_busy = false
			return
	_spirit.process_mode = Node.PROCESS_MODE_INHERIT
	_spirit.show()
	if _form:
		_form.appear()
	_spirit.request_context(greeting_context)
	_spirit.talk_requested.emit(player)
	summoned.emit(player)


func _create_spirit() -> void:
	_spirit = spirit_scene.instantiate() as Npc
	# Hồn không cản đường và không tự bắt chuyện: chỉ miếu được gọi
	_spirit.collision_layer = 0
	_anchor.add_child(_spirit)
	(_spirit.get_node(^"InteractableComponent") as InteractableComponent).collision_layer = 0
	# Hoãn một nhịp: đổi khu giữa lúc nói chuyện cũng phát signal này khi cây đang gỡ dần, lúc đó không tạo tween được
	_spirit.conversation_ended.connect(_dismiss.unbind(1), CONNECT_DEFERRED)
	_form = SpiritForm.find_on(_spirit)
	if _form:
		_form.hide_now()


func _can_summon(_interactor: Node3D) -> bool:
	return enabled and not _busy and (_checkpoint == null or _checkpoint.is_active())


func _on_interacted(interactor: Node3D) -> void:
	summon(interactor as Player)


func _dismiss() -> void:
	if not is_inside_tree():
		return
	if _form:
		await _form.vanish()
	_spirit.hide()
	_spirit.process_mode = Node.PROCESS_MODE_DISABLED
	_busy = false
	dismissed.emit()
