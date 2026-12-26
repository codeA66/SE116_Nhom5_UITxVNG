class_name BeaconMill
extends WindTurbineSwitch
## Cối gió mang đèn bến: thổi trúng một lần là đèn sáng và cối quay mãi, không phải thổi lại.
## Đèn cùng kiểu với đèn chỗ ngồi trên thuyền trong ký ức Chuyến thuyền cuối.

## Tường chắn được gió thổi tới cối này
@export var needs_clear_path: bool = false
## Tốc độ quay giữ mãi sau khi được thổi (rad/s)
@export_range(0.1, 12.0, 0.1) var cruise_speed: float = 1.8
@export_range(0.0, 20.0, 0.1) var glow_energy: float = 3.0
## Vầng sáng trên mặt sân là tấm hình cộng sáng, không dùng đèn thật: cả mặt sân là một khối, engine chỉ cho khối đó
## nhận 8 đèn nên đèn thật lúc hiện lúc mất. Đặt cách sàn vài cm để không loang
@export var pool_offset: Vector3 = Vector3(0.0, 0.04, 1.5)
@export_range(0.5, 20.0, 0.1, "suffix:m") var pool_radius: float = 6.0
@export_range(0.05, 5.0, 0.05, "suffix:s") var glow_time: float = 0.9

@export_group("Gợi ý")
## Cánh quạt nhúc nhích trong lúc đèn chớp (rad/s); luôn giữ dưới ngưỡng thắp đèn
@export_range(0.0, 5.0, 0.05) var beckon_speed: float = 0.7
@export_range(0.1, 5.0, 0.05, "suffix:s") var beckon_time: float = 1.0

var _beckon_tween: Tween

@onready var lamp: BoatLamp = $Lamp
@onready var _pool: MeshInstance3D = $Pool


func _ready() -> void:
	activated.connect(_on_activated)
	_pool.position = pool_offset
	_pool.scale = Vector3(pool_radius, 1.0, pool_radius)
	_pool.transparency = 1.0
	_pool.hide()
	($Windmill/WindReceiver as BeaconWindReceiver).needs_clear_path = needs_clear_path
	# Đã thắp từ trước thì lớp cha phát activated ngay trong _ready
	super()


func get_spin_speed() -> float:
	return _windmill.get_spin_speed()


## Gợi ý không lời: có chút gió thì đèn chớp, hết gió thì đèn tắt. Không tính là đã thắp
func beckon() -> void:
	if active or (_beckon_tween != null and _beckon_tween.is_running()):
		return
	_windmill.base_spin_speed = minf(beckon_speed, spin_threshold * 0.8)
	_windmill.set_process(true)
	_pool.transparency = 0.4
	_beckon_tween = create_tween()
	for step: Array in [[true, 0.12], [false, 0.1], [true, beckon_time], [false, 0.08], [true, 0.12]]:
		_beckon_tween.tween_callback(_flicker.bind(step[0]))
		_beckon_tween.tween_interval(step[1])
	_beckon_tween.tween_callback(_stop_beckon)


func _stop_beckon() -> void:
	_flicker(false)
	_windmill.base_spin_speed = 0.0


func _flicker(lit: bool) -> void:
	lamp.lit = lit
	_pool.visible = lit


func _on_activated() -> void:
	if _beckon_tween != null:
		_beckon_tween.kill()
	_pool.transparency = 1.0
	lamp.lit = true
	_windmill.base_spin_speed = cruise_speed
	# Vào lại khu thì cối đang ngủ: bật để nó tự quay lên tốc độ nền
	_windmill.set_process(true)
	_lamp.light_energy = 0.0
	_pool.show()
	create_tween().tween_property(_pool, ^"transparency", 0.0, glow_time).set_trans(Tween.TRANS_SINE)
	create_tween().tween_property(_lamp, ^"light_energy", glow_energy, glow_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
