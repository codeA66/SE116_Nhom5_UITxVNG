class_name HallBlackout
extends Node
## Đèn tắt thật sự: hạ nắng, ánh nền, độ sáng khung hình và tắt các đèn trong sảnh, chỉ chừa quầng trăng lạnh quanh Khỉ Vương.
## Trả lại đúng giá trị cũ khi sáng. HUD không bị tối theo. Chỉ sửa trên bản sao của môi trường và vật liệu kính đèn,
## tài nguyên dùng chung không bị đụng tới. Hiệu năng: chỉ chạy tween lúc đang chuyển.

## Quầng sáng đi theo Khỉ Vương để giữa bóng tối vẫn thấy rõ nó đang làm gì
@export var king_light: Light3D

@export_group("Còn lại khi tối")
## So với bình thường: 0 = tắt hẳn, 1 = giữ nguyên
@export_range(0.0, 1.0, 0.01) var sun_left: float = 0.24
@export_range(0.0, 1.0, 0.01) var ambient_left: float = 0.9
## Độ sáng cả khung hình 3D: làm tối luôn những thứ không ăn theo đèn (trời, mây, bóng ma)
@export_range(0.1, 1.0, 0.01) var picture_left: float = 0.8
## Kính đèn đã tắt vẫn còn thấy màu bấy nhiêu
@export_range(0.0, 1.0, 0.01) var glass_left: float = 0.25
@export_range(0.0, 16.0, 0.1) var king_light_energy: float = 4.0

@export_group("Nhịp")
## Tắt phụt
@export_range(0.01, 3.0, 0.01, "suffix:s") var fall_time: float = 0.16
@export_range(0.01, 5.0, 0.01, "suffix:s") var lift_time: float = 0.7

var _sun: DirectionalLight3D
var _world: WorldEnvironment
var _lamps: Array[Light3D] = []
var _glasses: Array[MeshInstance3D] = []

## 0 = sáng như thường, 1 = tối hẳn
var _depth: float = 0.0
var _dark: bool = false
var _tween: Tween
var _sun_energy: float = 0.0
var _original: Environment
var _night: Environment
var _lamp_energies: PackedFloat32Array = []
var _glass_materials: Array[StandardMaterial3D] = []
var _glass_copies: Array[StandardMaterial3D] = []


func _ready() -> void:
	king_light.light_energy = 0.0
	king_light.hide()


## lamp_root = node chứa các cột đèn của sảnh. Thiếu phần nào thì bỏ qua phần đó
func begin(sun: DirectionalLight3D, world: WorldEnvironment, lamp_root: Node3D) -> void:
	_sun = sun
	_world = world
	if lamp_root == null:
		return
	_lamps.assign(lamp_root.find_children("*", "Light3D", true, false))
	for node: Node in lamp_root.find_children("*", "MeshInstance3D", true, false):
		var paint: StandardMaterial3D = (node as MeshInstance3D).material_override as StandardMaterial3D
		if paint != null and paint.emission_enabled:
			_glasses.append(node as MeshInstance3D)


func is_dark() -> bool:
	return _dark


func fall() -> void:
	if not _dark:
		_dark = true
		_remember()
	_fade_to(1.0, fall_time)


func lift() -> void:
	if not _dark:
		return
	_fade_to(0.0, lift_time)
	_tween.tween_callback(_restore)


func _fade_to(depth: float, time: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_apply, _depth, depth, time).set_trans(Tween.TRANS_SINE)


func _remember() -> void:
	king_light.show()
	if _sun != null:
		_sun_energy = _sun.light_energy
	if _world != null and _world.environment != null:
		_original = _world.environment
		_night = _original.duplicate() as Environment
		_night.adjustment_enabled = true
		_world.environment = _night
	_lamp_energies.clear()
	for lamp: Light3D in _lamps:
		_lamp_energies.append(lamp.light_energy)
	_glass_materials.clear()
	_glass_copies.clear()
	for glass: MeshInstance3D in _glasses:
		var paint: StandardMaterial3D = glass.material_override as StandardMaterial3D
		var copy: StandardMaterial3D = paint.duplicate() as StandardMaterial3D
		_glass_materials.append(paint)
		_glass_copies.append(copy)
		glass.material_override = copy


func _apply(depth: float) -> void:
	_depth = depth
	king_light.light_energy = king_light_energy * depth
	if _sun != null:
		_sun.light_energy = _sun_energy * lerpf(1.0, sun_left, depth)
	if _night != null:
		_night.ambient_light_energy = _original.ambient_light_energy * lerpf(1.0, ambient_left, depth)
		_night.adjustment_brightness = _original.adjustment_brightness * lerpf(1.0, picture_left, depth)
	for i: int in _lamps.size():
		_lamps[i].light_energy = _lamp_energies[i] * (1.0 - depth)
	for i: int in _glass_copies.size():
		var paint: StandardMaterial3D = _glass_materials[i]
		_glass_copies[i].emission_energy_multiplier = paint.emission_energy_multiplier * (1.0 - depth)
		_glass_copies[i].albedo_color = paint.albedo_color.darkened((1.0 - glass_left) * depth)


func _restore() -> void:
	_dark = false
	king_light.hide()
	# Cảnh khác đã đổi môi trường trong lúc này thì không ghi đè lên
	if _night != null and _world.environment == _night:
		_world.environment = _original
	_night = null
	_original = null
	for i: int in _glasses.size():
		_glasses[i].material_override = _glass_materials[i]
	_glass_copies.clear()
