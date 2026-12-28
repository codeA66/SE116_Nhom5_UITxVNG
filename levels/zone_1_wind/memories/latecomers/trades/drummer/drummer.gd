extends SoulTrade
## Người đánh trống: được thả thì gõ thử hai tiếng. Ở sảnh thì gõ một câu ngắn trên trống lớn, cả sảnh nhún theo.

@export var drum: Node3D
@export var sound: AudioStreamPlayer3D
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var strike_angle: float = deg_to_rad(15.0)
## Khoảng cách giữa các tiếng trong một câu; mỗi số là một tiếng
@export var phrase: Array[float] = [0.5, 0.5, 0.25, 0.25, 0.5]
## Nghỉ giữa hai câu: đủ lâu để tiếng trống không làm phiền
@export_range(0.5, 30.0, 0.1, "suffix:s") var phrase_gap: float = 4.0

var _bounce: Tween
var _struck: Node3D
var _struck_scale: Vector3 = Vector3.ONE


func add_release(steps: SoulSteps, savior: Vector3) -> void:
	_add_strike(steps, drum, 0.4)
	_add_strike(steps, drum, 0.3)
	steps.turn_to(savior, 0.15).hop(0.4, 0.32)


func add_work(steps: SoulSteps, spot: WorkSpot) -> void:
	drum.hide()
	steps.turn_to(spot.get_stop(0), 0.4)
	for gap: float in phrase:
		_add_strike(steps, spot.stops[0], gap)
	steps.wait(phrase_gap)


func rest() -> void:
	drum.show()
	_settle_drum()


func _add_strike(steps: SoulSteps, target: Node3D, gap: float) -> void:
	steps.lean(strike_angle, 0.07).run(_strike.bind(target)).lean(0.0, 0.1).wait(gap - 0.17)


func _strike(target: Node3D) -> void:
	_settle_drum()
	_struck = target
	_struck_scale = target.scale
	target.scale = _struck_scale * Vector3(1.1, 0.86, 1.1)
	_bounce = create_tween()
	_bounce.tween_property(target, ^"scale", _struck_scale, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	sound.pitch_scale = randf_range(0.96, 1.05)
	sound.play()
	beat.emit()


## Tiếng sau tới khi trống còn đang nảy: trả đúng cỡ gốc trước rồi mới nén tiếp
func _settle_drum() -> void:
	if _bounce:
		_bounce.kill()
	if is_instance_valid(_struck):
		_struck.scale = _struck_scale
	_struck = null
