extends Node3D
## Hình nhân luôn ở ngoài Encounter để người chơi còn cách nạp khi chỉ còn xạ thủ.

const Grille = preload("res://levels/zone_1_wind/level_1/rooms/tier_1/wind_trial/grille/trial_grille.gd")
const JADE: CurrencyData = preload("res://resources/player/currency/soul_jade.tres")

@export_group("Phần thưởng")
@export_range(1, 500) var jade_amount: int = 20

var _wake_interval: float

@onready var _prerequisite: FlagSource = get_node_or_null("Prerequisite") as FlagSource
@onready var _gate: Grille = $EntranceGate
@onready var _exit: Grille = get_node_or_null("ExitGate") as Grille
@onready var _fight: Encounter = $Encounter
@onready var _guards: Node3D = $Encounter/Enemies
@onready var _chest: AbilityChest = $Reward
@onready var _interaction: InteractableComponent = $Reward/InteractableComponent
@onready var _body: CollisionShape3D = $Reward/CollisionShape3D


func _ready() -> void:
	# Encounter phải nối đủ tín hiệu chết trước khi bất kỳ quái nào có thể bị hạ.
	_wake_interval = _fight.spawn_interval
	_fight.spawn_interval = 0.0
	for guard: Node in _guards.get_children():
		guard.process_mode = Node.PROCESS_MODE_DISABLED
	# Phải thắng phòng trước để tránh kéo hai nhóm quái vào cùng một trận.
	var unlocked: bool = _prerequisite == null or _prerequisite.is_active()
	_gate.set_open(unlocked, false)
	if not unlocked:
		_prerequisite.activated.connect(_gate.set_open.bind(true), CONNECT_ONE_SHOT)
	_fight.started.connect(_begin)
	_fight.cleared.connect(_clear)
	_chest.opened.connect(_grant_jade, CONNECT_ONE_SHOT)
	var cleared: bool = GameState.has_flag(_fight.persistent_id)
	if _exit:
		_exit.set_open(cleared, false)
	_set_reward_available(cleared)


func _begin() -> void:
	_gate.set_open(false)
	# Chờ Encounter gắn mục tiêu xong và ra khỏi callback va chạm.
	_wake_guards.call_deferred()


func _wake_guards() -> void:
	# Cho nhận tên và gió ngay, chỉ hoãn bước cập nhật FSM của quái.
	for guard: Enemy in _guards.get_children():
		guard.process_mode = Node.PROCESS_MODE_INHERIT
		var delay: float = guard.get_index() * _wake_interval
		if delay > 0.0:
			guard.set_physics_process(false)
			get_tree().create_timer(delay, false).timeout.connect(
					guard.set_physics_process.bind(true))


func _clear() -> void:
	_gate.set_open(true)
	if _exit:
		_exit.set_open(true)
	_set_reward_available(true)


func _set_reward_available(available: bool) -> void:
	_chest.visible = available
	_body.set_deferred(&"disabled", not available)
	_interaction.enabled = available and not _chest.is_opened


func _grant_jade() -> void:
	# Rương có thể đóng lại khi hồi sinh nhưng số ngọc đã nhận vẫn được giữ.
	if GameState.claim_once(_chest.persistent_id):
		GameState.add_currency(JADE.id, jade_amount)
		GameState.set_flag_permanent(_chest.persistent_id)
