class_name IceAgeArea
extends HitboxComponent
## Vòng băng của kỹ năng Băng Giá: hình trụ quanh chân Foxy, bán kính lớn dần từ 0 tới IceAgeData.radius
## trong spread_time giây. Mục tiêu nào chạm vòng thì trúng đòn đúng 1 lần (HitboxComponent lo) rồi bị đóng băng.
## Chỉ lo va chạm; hình ảnh do IceAgeVfx nghe signal spread_started. Đặt sẵn trong player.tscn, dùng lại mỗi lần
## ra chiêu. top_level: đứng yên tại chỗ ra chiêu dù Foxy đi đi.

## Bắt đầu lan băng tại origin, lan tới radius trong spread_time giây
signal spread_started(origin: Vector3, radius: float, spread_time: float)

## Vòng lan xong vẫn bật thêm chừng này giây: Area cần ít nhất một bước vật lý để báo va chạm (spread_time 0)
const HIT_GRACE := 0.1
## Bán kính nhỏ nhất của hình trụ va chạm (m), tránh shape kích thước 0
const MIN_RADIUS := 0.05

var _data: IceAgeData
var _tween: Tween
var _cylinder: CylinderShape3D


func _ready() -> void:
	super()
	_cylinder = _shape.shape as CylinderShape3D
	top_level = true
	hit_applied.connect(_on_hit_applied)


## Ra chiêu tại vị trí at (chân Foxy)
func cast(data: IceAgeData, at: Vector3) -> void:
	_data = data
	global_position = at
	global_rotation = Vector3.ZERO
	if _cylinder:
		_cylinder.height = data.height
		_shape.position = Vector3(0.0, data.height * 0.5, 0.0)
	var spread := maxf(data.spread_time, 0.0)
	_set_radius(MIN_RADIUS if spread > 0.0 else data.radius)
	activate(data.attack, spread + HIT_GRACE)
	if _tween:
		_tween.kill()
	_tween = create_tween()
	if spread > 0.0:
		_tween.tween_method(_set_radius, MIN_RADIUS, data.radius, spread)
	_tween.tween_interval(HIT_GRACE)
	_tween.tween_callback(deactivate)
	spread_started.emit(at, data.radius, spread)


## Bán kính hiện tại của vùng trúng (m)
func get_radius() -> float:
	return _cylinder.radius if _cylinder else 0.0


func _set_radius(radius: float) -> void:
	if _cylinder:
		_cylinder.radius = maxf(radius, MIN_RADIUS)


func _on_hit_applied(hurtbox: HurtboxComponent) -> void:
	if _data == null or _data.freeze_time <= 0.0:
		return
	# Hurtbox nằm đâu đó trong scene quái: đi ngược lên tìm Enemy
	var node: Node = hurtbox
	while node != null and not (node is Enemy):
		node = node.get_parent()
	if node != null:
		(node as Enemy).freeze(_data.freeze_time)
