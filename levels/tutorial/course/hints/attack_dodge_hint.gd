class_name AttackDodgeHint
extends Node
## Lần đầu một quái trong danh sách vào state đòn đánh (attack_state của quái) thì nhắc lướt né.

@export var enemies: Array[Enemy] = []
@export var hints: JustInTimeHints

var _shown: bool = false


func _ready() -> void:
	for enemy: Enemy in enemies:
		if enemy:
			enemy.state_machine.state_changed.connect(_on_enemy_state_changed.bind(enemy))


func _on_enemy_state_changed(_from: StringName, to: StringName, enemy: Enemy) -> void:
	if _shown or to != enemy.attack_state or hints == null:
		return
	_shown = true
	hints.show_dodge_hint()
