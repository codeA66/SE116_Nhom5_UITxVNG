class_name GardenBossGateLock
extends Node
## Đóng cổng khi người chơi vào vùng bắt đầu trận và mở lại khi thắng.
@export var encounter: GardenKingEncounter
@export var gate: GardenOfferingGate

func _ready() -> void:
	encounter.approached.connect(gate.lock_for_battle.unbind(1))
	encounter.cleared.connect(gate.unlock_after_battle)
