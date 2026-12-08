class_name SlipperySlope
extends Area3D
## Dốc băng trơn: player trên dốc có quán tính kiểu băng (tăng tốc / phanh / đổi hướng chậm) và bị kéo tuột xuống dốc,
## đứng yên thì trôi dần về chân dốc. Nhảy, dash, đánh vẫn dùng bình thường.
## Không sửa player.gd: quán tính bằng cách tạm thay MovementStats bằng bản sao (giống ColdZone); lực tuột cộng thẳng vào velocity.
## Lưu ý: ColdZone cũng thay MovementStats, hai vùng chồng lên nhau sẽ đè nhau (map băng tier 1 không có ColdZone).
## Hiệu năng: _physics_process chỉ chạy khi player ở trong vùng (signal vào / ra); chỉ quét lớp player.

@export_group("Quán tính")
## Gia tốc chạy so với bình thường (nhỏ = khởi động chậm)
@export_range(0.05, 1.0, 0.01) var accel_scale: float = 0.35
## Phanh khi buông phím so với bình thường (nhỏ = trôi xa)
@export_range(0.05, 1.0, 0.01) var decel_scale: float = 0.08
## Đổi hướng ngược so với bình thường
@export_range(0.05, 1.0, 0.01) var turn_scale: float = 0.3
@export_group("Tuột dốc")
## Lực kéo xuống dốc (m/s²); phải lớn hơn phanh (ground_decel × decel_scale) thì đứng yên mới tuột
@export_range(0.0, 60.0, 0.5, "or_greater") var slide_accel: float = 14.0
## Tốc độ tuột tối đa theo hướng xuống dốc (m/s)
@export_range(0.0, 30.0, 0.5, "or_greater") var max_slide_speed: float = 6.0
## Mặt nghiêng dưới góc này (độ) coi là phẳng: không kéo (chân / đỉnh dốc nối sàn)
@export_range(0.0, 45.0, 0.5) var min_slope_degrees: float = 5.0

var _player: Player
var _normal_movement: MovementStats
var _slippery_movement: MovementStats


func _ready() -> void:
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player):
		_leave()
		return
	if not _player.is_on_floor():
		return
	var n := _player.get_floor_normal()
	if n.angle_to(Vector3.UP) < deg_to_rad(min_slope_degrees):
		return
	var down := Vector3(n.x, 0.0, n.z).normalized()
	var along := _player.velocity.dot(down)
	if along >= max_slide_speed:
		return
	var add := minf(slide_accel * delta, max_slide_speed - along)
	_player.velocity += down * add


func _on_body_entered(body: Node3D) -> void:
	if body is Player and _player == null:
		_player = body as Player
		_normal_movement = _player.movement
		# tạo lại mỗi lần vào (chỉ lúc vào, không mỗi frame): MovementStats gốc có thể đã đổi (charm, buff)
		_slippery_movement = _make_slippery(_normal_movement)
		_player.movement = _slippery_movement
		set_physics_process(true)


func _on_body_exited(body: Node3D) -> void:
	if body == _player:
		_leave()


func _leave() -> void:
	if is_instance_valid(_player) and _player.movement == _slippery_movement and _normal_movement:
		_player.movement = _normal_movement
	_player = null
	set_physics_process(false)


func _make_slippery(base: MovementStats) -> MovementStats:
	var m := base.duplicate() as MovementStats
	m.ground_accel = base.ground_accel * accel_scale
	m.ground_decel = base.ground_decel * decel_scale
	m.turn_accel = base.turn_accel * turn_scale
	return m
