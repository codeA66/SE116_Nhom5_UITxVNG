class_name ElephantCaller
extends SmithSoul
## Ông gọi voi: việc cả đời là gõ đe gọi con voi đi làm và báo cho nó nghỉ. Lưng còng, râu lửa dài, lúc nào cũng cầm búa.
## Biết giơ búa, nện xuống, giơ lên mà không nỡ nện. Cảnh nào cần gì thì gọi hàm ở đây.

@export var look: SoulLook
## Búa quay quanh chỗ hai tay nắm
@export var hammer: Node3D
@export var ash: SoulAsh
@export_group("Vung búa")
@export_range(-180.0, 180.0, 1.0, "radians_as_degrees") var raised_angle: float = deg_to_rad(-28.0)
@export_range(-180.0, 180.0, 1.0, "radians_as_degrees") var struck_angle: float = deg_to_rad(88.0)
@export_range(0.05, 3.0, 0.05, "suffix:s") var raise_time: float = 0.75
@export_range(0.02, 1.0, 0.01, "suffix:s") var swing_time: float = 0.14
@export_range(0.05, 3.0, 0.05, "suffix:s") var lower_time: float = 0.9
## Người ngả theo búa
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var swing_lean: float = deg_to_rad(13.0)
@export_group("Run tay")
@export_range(0.0, 30.0, 0.5, "radians_as_degrees") var tremble_angle: float = deg_to_rad(5.0)
@export_range(0.02, 0.5, 0.01, "suffix:s") var tremble_step: float = 0.07
@export_range(1, 20) var tremble_count: int = 6

var _swing: Tween


func _enter_tree() -> void:
	# Trước _ready: quầng lửa canh theo dáng
	if look != null:
		look.dress(self)
		hammer.position = look.grip


## Búa hiện ra cùng người
func rise(toward: Vector3) -> void:
	super(toward)
	hammer.show()
	ash.burst()
	_restart_swing()
	_swing.tween_property(hammer, ^"scale", Vector3.ONE, rise_time).from(Vector3.ONE * 0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func depart() -> void:
	super()
	ash.burst()
	let_go(leave_time * 0.6)


## Giơ búa lên. Trả về tween để người gọi chờ
func raise_hammer() -> Tween:
	_restart_swing()
	_swing.tween_property(hammer, ^"rotation:x", raised_angle, raise_time).set_trans(Tween.TRANS_SINE)
	_swing.parallel().tween_property(self, ^"rotation:x", -swing_lean * 0.6, raise_time).set_trans(Tween.TRANS_SINE)
	return _swing


## Nện xuống; đúng lúc chạm đe thì gọi hit
func strike(hit: Callable) -> Tween:
	raise_hammer()
	_swing.tween_property(hammer, ^"rotation:x", struck_angle, swing_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_swing.parallel().tween_property(self, ^"rotation:x", swing_lean, swing_time)
	_swing.tween_callback(hit)
	_swing.tween_interval(0.12)
	_swing.tween_property(hammer, ^"rotation:x", 0.0, lower_time).set_trans(Tween.TRANS_SINE)
	_swing.parallel().tween_property(self, ^"rotation:x", 0.0, lower_time).set_trans(Tween.TRANS_SINE)
	return _swing


## Giơ lên, tay run, rồi hạ xuống mà không gõ
func falter() -> Tween:
	raise_hammer()
	for i: int in tremble_count:
		var side: float = tremble_angle if i % 2 == 0 else -tremble_angle
		_swing.tween_property(hammer, ^"rotation:x", raised_angle + side, tremble_step)
	_swing.tween_property(hammer, ^"rotation:x", 0.0, lower_time).set_trans(Tween.TRANS_SINE)
	_swing.parallel().tween_property(self, ^"rotation:x", 0.0, lower_time).set_trans(Tween.TRANS_SINE)
	return _swing


## Buông búa: búa rời tay, tan đi
func let_go(time: float) -> void:
	_restart_swing()
	_swing.tween_property(hammer, ^"scale", Vector3.ONE * 0.01, time).set_trans(Tween.TRANS_SINE)
	_swing.tween_callback(hammer.hide)


## Ngồi tựa: hạ thấp người và ngả lưng về sau
func sit(depth: float, lean: float, time: float) -> void:
	_restart_tween()
	_tween.set_parallel()
	_tween.tween_property(self, ^"position:y", position.y - depth, time).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(self, ^"rotation:x", -lean, time).set_trans(Tween.TRANS_SINE)


func _restart_swing() -> void:
	if _swing:
		_swing.kill()
	_swing = create_tween()
