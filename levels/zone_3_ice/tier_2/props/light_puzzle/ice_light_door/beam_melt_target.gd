class_name BeamMeltTarget
extends LightBeamTarget
## Mặt băng nhận tia: tia (LightSource) chiếu liên tục đủ melt_time thì đặt cờ của IceLightDoor cha -> cửa chìm xuống.
## Tia rời giữa chừng thì băng nguội dần về 0. Chỉ chạy _process khi đang nóng / đang nguội, còn lại tắt.
## Thân va chạm con (Body) nằm trên layer light_beam, ngay trước mặt tấm băng nên tia chạm vào đây trước thân world của cửa.

@export_range(0.1, 10.0, 0.05) var melt_time: float = 1.5
## Nguội từ nóng nhất về 0 mất bao lâu
@export_range(0.1, 10.0, 0.05) var cool_time: float = 1.0
@export var glow_color: Color = Color(1.0, 0.25, 0.12)
@export_range(0.0, 16.0, 0.1) var glow_energy: float = 5.0
## Rung tấm băng khi nóng nhất (m)
@export_range(0.0, 0.2, 0.005) var shake_amount: float = 0.04

var _heat: float = 0.0
var _lit: bool = false
var _done: bool = false
var _slab_base: Vector3

@onready var _door: IceLightDoor = get_parent() as IceLightDoor
@onready var _body: StaticBody3D = $Body
@onready var _glow: OmniLight3D = $Glow
@onready var _slab: Node3D = get_parent().get_node(^"Model").find_child("Slab", true, false) as Node3D


func _ready() -> void:
	set_process(false)
	_glow.light_color = glow_color
	_glow.light_energy = 0.0
	if _slab:
		_slab_base = _slab.position
	if _door == null or _door.unlock_flag.is_empty() or GameState.has_flag(_door.unlock_flag):
		_finish()


func _process(delta: float) -> void:
	_heat += delta / melt_time if _lit else -delta / cool_time
	_heat = clampf(_heat, 0.0, 1.0)
	_glow.light_energy = glow_energy * _heat
	if _slab:
		_slab.position = _slab_base + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * shake_amount * _heat
	if _heat >= 1.0:
		_finish()
		GameState.set_flag(_door.unlock_flag)
	elif _heat <= 0.0 and not _lit:
		set_process(false)


func beam_entered() -> void:
	if _done:
		return
	_lit = true
	set_process(true)


func beam_exited() -> void:
	_lit = false


func _finish() -> void:
	_done = true
	_lit = false
	set_process(false)
	_glow.light_energy = 0.0
	if _slab:
		_slab.position = _slab_base
	# tắt cuối khung: cửa cha sẽ báo nguồn sáng dò lại tia sau khi va chạm của nó cũng tắt
	for c in _body.get_children():
		(c as CollisionShape3D).set_deferred(&"disabled", true)
