extends SoulTrade
## Người hái trái: được thả là vội nhặt trái vừa rơi. Ở sảnh thì lấy trái từ rổ lớn, đặt cạnh bục.

const FALL_HEIGHT: float = 1.5

@export var basket: Node3D
## Trái rơi trước mặt, chỉ thấy lúc vừa được thả
@export var fruit: MeshInstance3D
@export_range(0.2, 3.0, 0.05, "suffix:m") var fruit_distance: float = 1.15
@export_range(0.05, 2.0, 0.05, "suffix:s") var fall_time: float = 0.35
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var stoop: float = deg_to_rad(42.0)

var _fall: Tween
var _basket_scale: Vector3 = Vector3.ONE


func _ready() -> void:
	_basket_scale = basket.scale
	fruit.hide()


func add_release(steps: SoulSteps, savior: Vector3) -> void:
	steps.run(_drop.bind(steps.soul)).wait(fall_time + 0.1)
	steps.lean(stoop, 0.28).run(_catch).wait(0.12).lean(0.0, 0.25)
	steps.also(basket, ^"scale", _basket_scale * 1.2, 0.12).then(basket, ^"scale", _basket_scale, 0.12)
	steps.turn_to(savior, 0.2).hop(0.45, 0.32).hop(0.3, 0.26)


func add_work(steps: SoulSteps, spot: WorkSpot) -> void:
	steps.turn_to(spot.get_stop(0), 0.4).lean(stoop, 0.35).wait(0.3).lean(0.0, 0.35)
	steps.turn_to(spot.get_stop(1), 0.45).lean(stoop * 0.55, 0.3).wait(0.25).lean(0.0, 0.3).hop(0.16, 0.24).wait(0.9)


func rest() -> void:
	if _fall:
		_fall.kill()
	fruit.hide()
	basket.scale = _basket_scale


func _drop(soul: LatecomerSoul) -> void:
	var foot: Vector3 = soul.global_position + soul.global_basis.z.normalized() * fruit_distance
	# Nằm yên trên sàn trong lúc người cúi xuống, không nghiêng theo thân
	fruit.top_level = true
	fruit.global_position = foot + Vector3.UP * FALL_HEIGHT
	fruit.reset_physics_interpolation()
	fruit.show()
	_fall = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_fall.tween_property(fruit, ^"global_position:y", foot.y + 0.14, fall_time).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _catch() -> void:
	fruit.hide()
