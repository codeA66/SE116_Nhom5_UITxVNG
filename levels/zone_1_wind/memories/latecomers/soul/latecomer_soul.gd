class_name LatecomerSoul
extends MemoryShade
## Một người không kịp về trong đêm đóng cổng. Được thả thì cúi chào rồi bay lên; hiện ra ở chỗ mới thì hạ xuống, đèn
## trên tay sáng. Cảnh nào cần họ làm gì (sảnh, sân đấu, lối ra cổng) thì gọi hàm ở đây, node này không biết về cảnh.

## Đã bay khỏi chỗ được thả
signal departed(soul: LatecomerSoul)
## Đã đứng ở chỗ mới, đèn đã sáng
signal arrived(soul: LatecomerSoul)

@export var lamp: BoatLamp
## Vũng sáng ấm dưới chân khi đèn sáng: nhìn từ xa giữa ban ngày vẫn đếm được có bao nhiêu người
@export var pool: MeshInstance3D

@export_group("Được thả")
@export_range(0.05, 5.0, 0.05, "suffix:s") var wake_time: float = 0.8
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var bow_angle: float = deg_to_rad(26.0)
@export_range(0.05, 3.0, 0.05, "suffix:s") var bow_time: float = 0.4
@export_range(0.05, 5.0, 0.05, "suffix:s") var leave_time: float = 1.3
@export_range(0.0, 20.0, 0.1, "suffix:m") var leave_height: float = 5.0

@export_group("Hiện ra")
@export_range(0.0, 20.0, 0.1, "suffix:m") var descend_height: float = 3.5
@export_range(0.05, 5.0, 0.05, "suffix:s") var descend_time: float = 0.7

@export_range(0.05, 3.0, 0.05, "suffix:s") var pool_time: float = 0.35

var _lamp_scale: Vector3 = Vector3.ONE
var _pool_tween: Tween


func _ready() -> void:
	super()
	_lamp_scale = lamp.scale


## Hiện ra ở at, cúi chào savior rồi bay lên và tan (toạ độ thế giới)
func free_at(at: Vector3, savior: Vector3) -> void:
	_place(at, savior)
	_restart_tween()
	lamp.hide()
	fade = 1.0
	_tween.tween_property(self, ^"fade", 0.0, wake_time)
	_tween.tween_property(self, ^"rotation:x", bow_angle, bow_time).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(self, ^"rotation:x", 0.0, bow_time).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(self, ^"position:y", position.y + leave_height, leave_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(self, ^"fade", 1.0, leave_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(hide)
	_tween.tween_callback(departed.emit.bind(self))


## Từ trên cao hạ xuống at, mặt nhìn về toward, tới nơi thì đèn sáng
func arrive(at: Vector3, toward: Vector3) -> void:
	_place(at, toward)
	_restart_tween()
	var ground: float = position.y
	position.y = ground + descend_height
	reset_physics_interpolation()
	fade = 1.0
	lamp.lit = false
	lamp.scale = _lamp_scale * 0.01
	lamp.show()
	_tween.tween_property(self, ^"position:y", ground, descend_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(self, ^"fade", 0.0, descend_time)
	_tween.parallel().tween_property(lamp, ^"scale", _lamp_scale, descend_time)
	_tween.tween_callback(_light_up)


## Đứng sẵn ở đó từ trước (vào lại khu)
func stand(at: Vector3, toward: Vector3) -> void:
	_place(at, toward)
	fade = 0.0
	lamp.scale = _lamp_scale
	lamp.show()
	lamp.lit = true
	_spread_pool(1.0)


## Lướt tới at trong time giây rồi nhìn về toward. Đang ẩn thì hiện ra ở đó
func move_to(at: Vector3, toward: Vector3, time: float) -> void:
	if not visible:
		arrive(at, toward)
		return
	_restart_tween()
	_tween.set_parallel()
	_tween.tween_property(self, ^"position", get_parent_node_3d().to_local(at), time).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(self, ^"rotation", Vector3(0.0, _yaw_to(at, toward), 0.0), time)
	_tween.tween_property(self, ^"fade", 0.0, minf(time, descend_time))
	_tween.tween_property(self, ^"drift", 1.0, time * 0.3)
	_tween.chain().tween_property(self, ^"drift", 0.0, turn_time)
	_tween.chain().tween_callback(_light_up)


func bow_once() -> Tween:
	return bow(bow_angle, bow_time)


## Đi vào through và tan dần trên đường
func go_home(through: Vector3) -> Tween:
	var time: float = global_position.distance_to(through) / walk_speed
	_spread_pool(0.0)
	create_tween().tween_property(self, ^"fade", 1.0, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var tween: Tween = walk_to([through])
	tween.tween_callback(hide)
	return tween


func _light_up() -> void:
	lamp.scale = _lamp_scale
	lamp.show()
	lamp.lit = true
	_spread_pool(1.0)
	arrived.emit(self)


func _place(at: Vector3, toward: Vector3) -> void:
	if _tween:
		_tween.kill()
	position = get_parent_node_3d().to_local(at)
	rotation = Vector3(0.0, _yaw_to(at, toward), 0.0)
	drift = 0.0
	called = 0.0
	_pool_size(0.0)
	reset_physics_interpolation()
	show()


func _yaw_to(from: Vector3, toward: Vector3) -> float:
	var parent: Node3D = get_parent_node_3d()
	var way: Vector3 = parent.to_local(toward) - parent.to_local(from)
	return _turned(rotation.y, atan2(way.x, way.z))


func _spread_pool(size: float) -> void:
	if _pool_tween:
		_pool_tween.kill()
	_pool_tween = create_tween()
	_pool_tween.tween_method(_pool_size, pool.scale.x if pool.visible else 0.0, size, pool_time).set_trans(Tween.TRANS_SINE)


func _pool_size(size: float) -> void:
	pool.visible = size > 0.01
	pool.scale = Vector3(maxf(size, 0.01), 1.0, maxf(size, 0.01))
