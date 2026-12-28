class_name SmithPost
extends Node3D
## Chỗ của một thợ rèn trong cảnh chia lửa: linh hồn, cây búa và mồi lửa dành cho người đó. Búa và lửa ở lại sau khi người đi,
## để ai bỏ lỡ cảnh vẫn hiểu chuyện gì vừa xảy ra ở đây.

@export var smith: SmithSoul
## Mỗi người thợ một dáng
@export var look: SoulLook
@export var hammer: Node3D
@export var ember: StoryEmber
## Búa lúc còn cầm và lúc đã nằm trên sàn
@export var hammer_held: Marker3D
@export var hammer_down: Marker3D
## Chỗ mồi lửa cháy tiếp trên sàn
@export var ember_rest: Marker3D
@export var clang: AudioStreamPlayer3D
@export_range(0.05, 3.0, 0.01, "suffix:s") var drop_time: float = 0.38
@export_range(0.05, 3.0, 0.01, "suffix:s") var grip_time: float = 0.18
@export_range(0.0, 4.0, 0.01) var rest_size: float = 0.5
@export_range(0.05, 5.0, 0.05, "suffix:s") var settle_time: float = 1.2

var _fall: Tween


func _enter_tree() -> void:
	# Trước _ready của linh hồn: quầng lửa canh theo dáng
	if look == null:
		return
	look.dress(smith)
	hammer_held.position = look.grip * look.body_scale


func _ready() -> void:
	smith.hide()
	hammer.hide()
	ember.hide()


## Cảnh đã diễn từ lần chơi trước: chỉ còn búa và lửa
func show_aftermath() -> void:
	hammer.transform = hammer_down.transform
	hammer.show()
	ember.position = ember_rest.position
	ember.size = rest_size
	ember.show()


## Búa hiện ra ở chỗ tay người thợ từng cầm
func grip() -> void:
	hammer.transform = hammer_held.transform
	hammer.show()
	_restart_fall()
	_fall.tween_property(hammer, ^"scale", Vector3.ONE, grip_time).from(Vector3.ONE * 0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func drop_hammer() -> void:
	_restart_fall()
	_fall.tween_property(hammer, ^"transform", hammer_down.transform, drop_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fall.tween_callback(clang.play)


## Người thợ đi, mồi lửa rời ngực xuống cạnh cây búa
func leave_ember() -> void:
	smith.depart()
	ember.fly(ember_rest.global_position, settle_time, 0.0)
	ember.resize(rest_size, settle_time)


func _restart_fall() -> void:
	if _fall:
		_fall.kill()
	_fall = create_tween()
