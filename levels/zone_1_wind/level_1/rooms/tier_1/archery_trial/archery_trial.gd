extends Node3D
## Các đợt dùng chung trụ. Chỉ lưu kết quả cuối để chết giữa chừng không mất trụ.

const Pillar = preload("res://levels/zone_1_wind/level_1/rooms/tier_1/archery_trial/rising_pillar.gd")
const Grille = preload("res://levels/zone_1_wind/level_1/rooms/tier_1/wind_trial/grille/trial_grille.gd")
const JADE: CurrencyData = preload("res://resources/player/currency/soul_jade.tres")
const Archer = preload("res://entities/enemies/palace/wind_archer/wind_archer.gd")
const Motion = preload("res://levels/zone_1_wind/level_1/rooms/combat_trials/moving_platform.gd")

@export_group("Thử thách")
@export var cleared_flag: StringName
@export_range(1, 500) var jade_amount: int = 20
@export var step_delay: float = 0.075
@export var break_time: float = 0.85

var _index: int = 0
var _player: Player

@onready var _waves: Node3D = $Waves
@onready var _pillars: Node3D = $Pillars
@onready var _bridge: Node3D = $Bridge
@onready var _trigger: Area3D = $Start
@onready var _entry: Grille = $EntranceGate
@onready var _exit: Pillar = $ExitGate
@onready var _chest: AbilityChest = $Reward
@onready var _interaction: InteractableComponent = $Reward/InteractableComponent
@onready var _prerequisite: FlagSource = get_node_or_null("Prerequisite") as FlagSource


func _ready() -> void:
	var won: bool = GameState.has_flag(cleared_flag)
	var unlocked: bool = won or not _prerequisite or _prerequisite.is_active()
	_entry.set_open(unlocked, false)
	if not unlocked:
		_prerequisite.activated.connect(_entry.set_open.bind(true), CONNECT_ONE_SHOT)
	_chest.opened.connect(_grant, CONNECT_ONE_SHOT)
	_exit.set_open(won, false)
	_finish_layout(won)
	if won:
		_waves.queue_free()
		for pillar: Pillar in _pillars.get_children():
			pillar.settle(_landing(pillar), true)
		return
	_trigger.body_entered.connect(_entered)


func _entered(body: Node3D) -> void:
	if not body is Player or not _entry.is_open or _player:
		return
	_player = body
	_player.bow_enemy_hit_contact.connect(_refund_hit)
	_trigger.set_deferred("monitoring", false)
	_entry.set_open(false)
	_start_wave.call_deferred()


func _refund_hit(box: HurtboxComponent, _point: Vector3, _direction: Vector3) -> void:
	var archer: Archer = box.owner as Archer
	if archer and _waves.is_ancestor_of(archer):
		_player.energy.set_current(_player.energy.current + archer.mana_refund)


func _start_wave() -> void:
	var fight: Encounter = _waves.get_child(_index)
	var wait: float = 0.0
	for pillar: Pillar in _pillars.get_children():
		var active: bool = fight.has_meta(pillar.name)
		var delay: float = pillar.get_index() * step_delay
		pillar.move_to(pillar.home, active, delay)
		wait = maxf(wait, delay + pillar.travel_time)
	await _pause(wait)
	var motion: Motion = fight.get_node_or_null("Motion") as Motion
	if motion:
		motion.begin(fight, _pillars)
	fight.cleared.connect(_next_wave, CONNECT_ONE_SHOT)
	fight.start()


func _next_wave() -> void:
	_index += 1
	await _pause(break_time)
	if _index < _waves.get_child_count():
		_start_wave()
	else:
		_form_bridge()


func _landing(pillar: Pillar) -> Vector3:
	return (_bridge.get_node(NodePath(pillar.name)) as Marker3D).position


func _form_bridge() -> void:
	_player.bow_enemy_hit_contact.disconnect(_refund_hit)
	var previous: bool = _player.controls_enabled
	_player.set_controls_enabled(false)
	var duration: float = 0.0
	# Dùng hàng xa trước để các trụ không cắt ngang nhau khi ghép cầu.
	for pillar: Pillar in _pillars.get_children():
		var delay: float = (_pillars.get_child_count() - 1 - pillar.get_index()) * step_delay
		pillar.move_to(_landing(pillar), true, delay)
		duration = maxf(duration, delay + pillar.travel_time)
	await _pause(duration)
	GameState.set_flag(cleared_flag)
	_finish_layout(true)
	_exit.set_open(true)
	_entry.set_open(true)
	_player.set_controls_enabled(previous)


func _pause(seconds: float) -> void:
	await create_tween().tween_interval(maxf(0.01, seconds)).finished


func _finish_layout(won: bool) -> void:
	_trigger.monitoring = not won
	_bridge.visible = won
	for shape: CollisionShape3D in _bridge.find_children("*", "CollisionShape3D", true, false):
		shape.set_deferred("disabled", not won)
	_chest.visible = won
	_chest.get_node("CollisionShape3D").set_deferred("disabled", not won)
	_interaction.enabled = won and not _chest.is_opened


func _grant() -> void:
	if GameState.claim_once(_chest.persistent_id):
		GameState.add_currency(JADE.id, jade_amount)
		GameState.set_flag_permanent(_chest.persistent_id)
