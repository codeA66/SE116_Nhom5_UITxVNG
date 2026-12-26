extends Node
## Bệ cùng hàng đi cùng pha để giữ khoảng trống. Hai hàng ngược pha khi cùng xuất hiện.

const Pillar = preload("res://levels/zone_1_wind/level_1/rooms/tier_1/archery_trial/rising_pillar.gd")

@export_group("Bệ nổi")
@export_range(0.1, 2.5, 0.05) var amplitude: float = 1.35
@export_range(4.0, 12.0, 0.1) var period: float = 6.8

var _pads: Array[Pillar] = []
var _riders: Dictionary[Pillar, Enemy] = {}
var _phase: float
var _enemies: Node


func _ready() -> void:
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_phase = fmod(_phase + delta * TAU / period, TAU)
	var offset: float = amplitude * sin(_phase)
	for pad: Pillar in _pads:
		var rider: Enemy = _riders.get(pad)
		if is_instance_valid(rider):
			pad.position.x = pad.home.x + offset * pad.motion_sign
			rider.global_position = pad.global_position


func begin(fight: Encounter, pillars: Node3D) -> void:
	_phase = 0.0
	for pad: Pillar in pillars.get_children():
		if fight.has_meta(pad.name):
			_pads.append(pad)
	_enemies = fight.get_node("Enemies")
	_enemies.child_entered_tree.connect(_board)
	fight.cleared.connect(_stop, CONNECT_ONE_SHOT)


func _board(node: Node) -> void:
	if not node is Enemy:
		return
	var rider := node as Enemy
	for pad: Pillar in _pads:
		if pad.global_position.distance_squared_to(rider.global_position) < 0.01:
			_riders[pad] = rider
			rider.died.connect(_leave.bind(pad), CONNECT_ONE_SHOT)
			# Tên rời dây phải bay độc lập với chuyển động của người bắn.
			var pool: Node = rider.get_node("ArrowPool")
			pool.child_entered_tree.connect(_detach_arrow)
			for arrow: Node in pool.get_children():
				_detach_arrow(arrow)
			break
	if _riders.size() == _pads.size():
		set_physics_process(true)


func _leave(_enemy: Enemy, pad: Pillar) -> void:
	_riders.erase(pad)


func _detach_arrow(node: Node) -> void:
	if node is ArrowProjectile:
		node.top_level = true


func _stop() -> void:
	set_physics_process(false)
	_enemies.child_entered_tree.disconnect(_board)
	_riders.clear()
	_pads.clear()
