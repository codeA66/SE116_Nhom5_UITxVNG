class_name ArcheryTarget
extends StaticBody3D
## Bia tập bắn: mũi tên (hay nhát chém) trúng thì nháy sáng và báo hit; máu hồi đầy ngay nên bắn mãi không vỡ.
## Là nguồn của StoneGate: bật sau lần trúng đầu.

signal activated
signal hit

@export var flash_time: float = 0.15

var _active: bool = false

@onready var _health: HealthComponent = $HealthComponent
@onready var _hurtbox: HurtboxComponent = $HurtboxComponent
@onready var _face: MeshInstance3D = $Face


func _ready() -> void:
	_hurtbox.hurt.connect(_on_hurt)


func is_active() -> bool:
	return _active


func _on_hurt(_info: DamageInfo, _taken: int) -> void:
	_health.heal_full()
	_flash()
	hit.emit()
	if not _active:
		_active = true
		activated.emit()


func _flash() -> void:
	var tween := create_tween()
	tween.tween_property(_face, ^"scale", Vector3.ONE * 1.12, flash_time * 0.5)
	tween.tween_property(_face, ^"scale", Vector3.ONE, flash_time * 0.5)
