class_name LatecomerSoul
extends MemoryShade
## Một người không kịp về trong đêm đóng cổng. Mỗi người một nghề (node con SoulTrade): được thả thì diễn theo nghề rồi bay
## lên; hiện ra ở chỗ mới thì hạ xuống, đèn trên tay sáng, làm việc của mình.
## Cảnh nào cần họ làm gì (sảnh, sân đấu, lối ra cổng) thì gọi hàm ở đây, node này không biết về cảnh.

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
@export_range(0.05, 5.0, 0.05, "suffix:s") var leave_time: float = 1.3
@export_range(0.0, 20.0, 0.1, "suffix:m") var leave_height: float = 5.0

@export_group("Hiện ra")
@export_range(0.0, 20.0, 0.1, "suffix:m") var descend_height: float = 3.5
@export_range(0.05, 5.0, 0.05, "suffix:s") var descend_time: float = 0.7

@export_range(0.05, 3.0, 0.05, "suffix:s") var pool_time: float = 0.35

@export_group("Lao ra thổi")
@export_range(0.02, 2.0, 0.01, "suffix:s") var surge_time: float = 0.16
@export_range(0.0, 3.0, 0.05, "suffix:s") var surge_hold: float = 0.45
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var surge_lean: float = deg_to_rad(18.0)
@export_range(0.05, 3.0, 0.05, "suffix:s") var fold_time: float = 0.35

@export_group("Sợ")
@export_range(0.0, 2.0, 0.05, "suffix:m") var startle_height: float = 0.35
@export_range(0.5, 20.0, 0.1, "suffix:m/s") var flee_speed: float = 8.5
@export_range(0.0, 60.0, 1.0, "radians_as_degrees") var cower_lean: float = deg_to_rad(12.0)
## Run khe khẽ: góc nghiêng qua lại và thời gian một nhịp
@export_range(0.0, 20.0, 0.5, "radians_as_degrees") var shiver_angle: float = deg_to_rad(2.0)
@export_range(0.02, 1.0, 0.01, "suffix:s") var shiver_time: float = 0.09

@export_group("Nhún theo trống")
@export_range(0.5, 1.0, 0.01) var bounce_squash: float = 0.9
@export_range(0.05, 1.0, 0.01, "suffix:s") var bounce_time: float = 0.26

## Nghề, null = không có
var trade: SoulTrade

var _lamp_scale: Vector3 = Vector3.ONE
var _rest_scale: Vector3 = Vector3.ONE
var _pool_tween: Tween
var _bounce_tween: Tween
var _shiver_tween: Tween
var _pool_target: float = 1.0
## Độ cao chỗ đang đứng (toạ độ của cha), để dừng giữa cú nhảy thì hạ xuống đúng sàn
var _ground: float = 0.0
## Giữ chuỗi động tác sống cùng tween: tween chỉ gọi hàm của nó chứ không giữ nó lại
var _steps: SoulSteps


func _ready() -> void:
	super()
	_lamp_scale = lamp.scale
	_rest_scale = scale
	for child: Node in get_children():
		if child is SoulTrade:
			trade = child as SoulTrade


## Hiện ra ở at, diễn theo nghề trước mặt savior rồi bay lên và tan (toạ độ thế giới)
func free_at(at: Vector3, savior: Vector3) -> void:
	_place(at, savior)
	_restart_tween()
	lamp.hide()
	fade = 1.0
	_hide_tools()
	_tween.tween_property(self, ^"fade", 0.0, wake_time)
	_grow_tools(1.0, wake_time)
	if trade != null:
		_steps = SoulSteps.new(self, _tween)
		trade.add_release(_steps, savior)
	_tween.tween_property(self, ^"position:y", position.y + leave_height, leave_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(self, ^"fade", 1.0, leave_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_grow_tools(0.01, leave_time)
	_tween.tween_callback(hide)
	_tween.tween_callback(departed.emit.bind(self))


## Từ trên cao hạ xuống at, mặt nhìn về toward, tới nơi thì đèn sáng. pool_size = cỡ vũng sáng dưới chân
func arrive(at: Vector3, toward: Vector3, pool_size: float = 1.0) -> void:
	_place(at, toward)
	_restart_tween()
	_pool_target = pool_size
	_hide_tools()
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
	_grow_tools(1.0, descend_time)
	_tween.tween_callback(_light_up)


## Đứng sẵn ở đó từ trước (vào lại khu)
func stand(at: Vector3, toward: Vector3) -> void:
	_place(at, toward)
	_pool_target = 1.0
	fade = 0.0
	lamp.scale = _lamp_scale
	lamp.show()
	lamp.lit = true
	_spread_pool(_pool_target)


## Làm việc của mình ở spot, lặp mãi tới khi có lệnh khác
func work(spot: WorkSpot) -> void:
	if trade == null:
		return
	_restart_tween()
	_tween.set_loops()
	_steps = SoulSteps.new(self, _tween)
	trade.add_work(_steps, spot)


## Tạm dừng khi không ai nhìn, đi tiếp đúng chỗ đang dở
func set_awake(awake: bool) -> void:
	if _tween == null or not _tween.is_valid():
		return
	if awake:
		_tween.play()
	else:
		_tween.pause()


## Dừng tay, đứng thẳng quay về phía một điểm (toạ độ thế giới)
func attend(point: Vector3) -> void:
	_restart_tween()
	_tween.set_parallel()
	_tween.tween_property(self, ^"rotation", Vector3(0.0, _yaw_to(global_position, point), 0.0), turn_time).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(self, ^"position:y", _ground, turn_time)
	_tween.tween_property(self, ^"drift", 0.0, turn_time)


## Giật mình, chạy qua lần lượt các điểm rồi co lại run, mặt nhìn về threat (toạ độ thế giới)
func cower(points: Array[Vector3], threat: Vector3) -> void:
	_restart_tween()
	_steps = SoulSteps.new(self, _tween)
	_steps.settle(_ground, 0.1).turn_to(threat, 0.12).hop(startle_height, 0.24)
	for point: Vector3 in points:
		_steps.go(point, flee_speed)
	_steps.halt(0.12).turn_to(threat, 0.2).lean(cower_lean, 0.2).run(_shiver)


## Hết sợ: đi qua các điểm về chỗ cũ rồi làm tiếp việc của mình
func resume(points: Array[Vector3], spot: WorkSpot) -> void:
	_restart_tween()
	_steps = SoulSteps.new(self, _tween)
	_steps.settle(_ground, 0.25)
	for point: Vector3 in points:
		_steps.go(point, walk_speed)
	_steps.go(spot.global_position, walk_speed).halt().run(work.bind(spot))


## Đèn trên tay tắt phụt
func snuff() -> void:
	lamp.lit = false
	_spread_pool(0.0)


func relight() -> void:
	lamp.lit = true
	_spread_pool(_pool_target)


## Nhún một cái theo tiếng trống, không ngắt việc đang làm
func bounce() -> void:
	if _bounce_tween:
		_bounce_tween.kill()
	scale = _rest_scale * Vector3(1.0, bounce_squash, 1.0)
	_bounce_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_bounce_tween.tween_property(self, ^"scale", _rest_scale, bounce_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Từ from lao ra to, người chúi theo hướng way như đang cùng thổi, rồi tan theo gió
func surge(from: Vector3, to: Vector3, way: Vector3) -> void:
	_place(from, from + way)
	_restart_tween()
	fade = 1.0
	_hide_tools()
	lamp.scale = _lamp_scale * 0.01
	lamp.lit = true
	lamp.show()
	drift = 1.0
	var parent: Node3D = get_parent_node_3d()
	var beyond: Vector3 = parent.to_local(to + way)
	_tween.tween_property(self, ^"position", parent.to_local(to), surge_time).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(self, ^"fade", 0.0, surge_time)
	_tween.parallel().tween_property(self, ^"rotation:x", surge_lean, surge_time)
	_tween.parallel().tween_property(lamp, ^"scale", _lamp_scale, surge_time)
	_grow_tools(1.0, surge_time)
	_tween.tween_interval(surge_hold)
	_tween.tween_property(self, ^"position", beyond, fold_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(self, ^"fade", 1.0, fold_time)
	_tween.parallel().tween_property(lamp, ^"scale", _lamp_scale * 0.01, fold_time)
	_grow_tools(0.01, fold_time)
	_tween.tween_callback(vanish)


## Tan tại chỗ, bay nhẹ lên
func fold() -> void:
	if not visible:
		return
	_restart_tween()
	_spread_pool(0.0)
	_tween.tween_property(self, ^"position:y", position.y + 0.9, fold_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(self, ^"fade", 1.0, fold_time)
	_tween.parallel().tween_property(lamp, ^"scale", _lamp_scale * 0.01, fold_time)
	_grow_tools(0.01, fold_time)
	_tween.tween_callback(vanish)


## Biến mất ngay, bỏ mọi việc đang làm
func vanish() -> void:
	_restart_tween()
	# Tween trống thì báo lỗi: kết thúc luôn, lần diễn sau tạo cái mới
	_tween.kill()
	hide()


## Lướt tới at trong time giây rồi nhìn về toward. Đang ẩn thì hiện ra ở đó
func move_to(at: Vector3, toward: Vector3, time: float) -> void:
	if not visible:
		arrive(at, toward)
		return
	_restart_tween()
	_pool_target = 1.0
	_ground = get_parent_node_3d().to_local(at).y
	if trade != null:
		trade.scale = Vector3.ONE
	_tween.set_parallel()
	_tween.tween_property(self, ^"position", get_parent_node_3d().to_local(at), time).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(self, ^"rotation", Vector3(0.0, _yaw_to(at, toward), 0.0), time)
	_tween.tween_property(self, ^"fade", 0.0, minf(time, descend_time))
	_tween.tween_property(self, ^"drift", 1.0, time * 0.3)
	_tween.chain().tween_property(self, ^"drift", 0.0, turn_time)
	_tween.chain().tween_callback(_light_up)


## Đi vào through và tan dần trên đường
func go_home(through: Vector3) -> Tween:
	var time: float = global_position.distance_to(through) / walk_speed
	_spread_pool(0.0)
	var melt: Tween = create_tween().set_parallel()
	melt.tween_property(self, ^"fade", 1.0, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if trade != null:
		melt.tween_property(trade, ^"scale", Vector3.ONE * 0.01, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var tween: Tween = walk_to([through])
	tween.tween_callback(hide)
	return tween


func _shiver() -> void:
	_shiver_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_loops()
	_shiver_tween.tween_property(self, ^"rotation:z", shiver_angle, shiver_time).set_trans(Tween.TRANS_SINE)
	_shiver_tween.tween_property(self, ^"rotation:z", -shiver_angle, shiver_time).set_trans(Tween.TRANS_SINE)


func _light_up() -> void:
	lamp.scale = _lamp_scale
	lamp.show()
	lamp.lit = true
	_spread_pool(_pool_target)
	arrived.emit(self)


## Đồ nghề là vật đặc, không mờ theo người được: thu nhỏ lại rồi to dần lên cùng lúc người hiện ra
func _hide_tools() -> void:
	if trade != null:
		trade.scale = Vector3.ONE * 0.01


## Đồ nghề to dần / nhỏ dần cùng lúc với bước ngay trước của _tween
func _grow_tools(size: float, time: float) -> void:
	if trade != null:
		_tween.parallel().tween_property(trade, ^"scale", Vector3.ONE * size, time)


## Việc sau cắt ngang việc trước: đồ nghề cũng phải thôi đổ nước, thôi đung đưa
func _restart_tween() -> void:
	super()
	if _shiver_tween:
		_shiver_tween.kill()
	_steps = null
	if trade != null:
		trade.rest()


func _place(at: Vector3, toward: Vector3) -> void:
	if _tween:
		_tween.kill()
	if _bounce_tween:
		_bounce_tween.kill()
	if _shiver_tween:
		_shiver_tween.kill()
	scale = _rest_scale
	if trade != null:
		trade.scale = Vector3.ONE
	position = get_parent_node_3d().to_local(at)
	rotation = Vector3(0.0, _yaw_to(at, toward), 0.0)
	_ground = position.y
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
