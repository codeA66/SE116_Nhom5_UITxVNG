class_name WispPresenter
extends Node3D
## Diễn hình cho pháp sư: tia sáng tụ vào ngọc và trang sách bay lúc niệm, chớp ở đầu trượng lúc bắn, khói xoáy và vòng ấn
## khi dịch chuyển, thân nghiêng theo hướng bay. Chỉ nghe signal của quái, không đổi gì tới sát thương hay nhịp đòn.
## Tắt nội suy vật lý cho cả bộ (scene): hiệu ứng nhảy thẳng tới chỗ mới, bật nội suy thì bị kéo vệt từ chỗ cũ.

## Dưới mức này (rad) coi như đã đứng thẳng lại
const LEAN_EPSILON := 0.0005

@export var actor: WispCaster
## Gốc model để nghiêng (không có animation nào động vào node này)
@export var rig: Node3D
@export var crystal: Node3D
@export var book: Node3D
@export var sigil: MeshInstance3D
@export_group("Lean")
## Nghiêng tối đa khi bay hết tốc độ (độ)
@export_range(0.0, 60.0) var max_lean: float = 20.0
@export var lean_response: float = 7.0
## Xoay quanh điểm cao này (m): gấu áo văng ngược hướng bay
@export var lean_pivot: float = 1.3
@export_group("Teleport")
## Khói còn tan thêm chừng này sau khi người đã biến mất / hiện ra (s)
@export var swirl_linger: float = 0.25
@export_group("Muzzle")
@export var flash_size: float = 1.5
@export_range(0.01, 1.0) var flash_time: float = 0.16

var _lean: Vector2 = Vector2.ZERO
var _flash_tween: Tween
var _swirl_tween: Tween
var _sigil_tween: Tween

@onready var _gather: CPUParticles3D = $Gather
@onready var _pages: CPUParticles3D = $Pages
@onready var _sparks: CPUParticles3D = $Sparks
@onready var _puffs: CPUParticles3D = $Puffs
@onready var _flash: MeshInstance3D = $Flash
@onready var _swirl: MeshInstance3D = $Swirl
@onready var _flash_material: ShaderMaterial = _flash.material_override as ShaderMaterial
@onready var _swirl_material: ShaderMaterial = _swirl.material_override as ShaderMaterial


func _ready() -> void:
	set_process(false)
	_flash.visible = false
	_swirl.visible = false
	if actor == null or rig == null or crystal == null or book == null or sigil == null:
		push_error("%s thiếu node gán trong Inspector" % get_path())
		set_physics_process(false)
		return
	var shrink := FxUtil.make_curve([Vector2(0.0, 1.0), Vector2(1.0, 0.0)])
	_sparks.scale_amount_curve = shrink
	_puffs.scale_amount_curve = shrink
	# Tia tụ: nhỏ ở ngoài, to khi sát ngọc rồi biến vào trong
	_gather.scale_amount_curve = FxUtil.make_curve([Vector2(0.0, 0.2), Vector2(0.75, 1.0), Vector2(1.0, 0.3)])
	_pages.scale_amount_curve = FxUtil.make_curve([Vector2(0.0, 0.3), Vector2(0.2, 1.0), Vector2(0.75, 1.0), Vector2(1.0, 0.0)])
	actor.charge_started.connect(_on_charge_started)
	actor.charge_ended.connect(_on_charge_ended)
	actor.orb_fired.connect(_on_orb_fired)
	actor.vanish_started.connect(_play_swirl)
	actor.appear_started.connect(_play_swirl)
	actor.marker_shown.connect(_on_marker_shown)


func _physics_process(delta: float) -> void:
	var target := Vector2.ZERO
	if not actor.is_dead():
		var local := actor.model.global_basis.orthonormalized().inverse() * actor.velocity
		target = Vector2(local.x, local.z).limit_length(actor.movement.max_speed) / maxf(actor.movement.max_speed, 0.01) * deg_to_rad(max_lean)
	if target.is_zero_approx() and _lean.length() < LEAN_EPSILON:
		if _lean != Vector2.ZERO:
			_lean = Vector2.ZERO
			rig.transform = Transform3D.IDENTITY
		return
	_lean = _lean.lerp(target, 1.0 - exp(-lean_response * delta))
	var tilt := Basis.from_euler(Vector3(_lean.y, 0.0, -_lean.x))
	var pivot := Vector3.UP * lean_pivot
	rig.transform = Transform3D(tilt, pivot - tilt * pivot)


## Chỉ chạy lúc niệm: giữ tia tụ đúng chỗ viên ngọc khi trượng đang giơ lên
func _process(_delta: float) -> void:
	_gather.global_position = crystal.get_global_transform_interpolated().origin


func _on_charge_started(_duration: float) -> void:
	_process(0.0)
	_gather.restart()
	_pages.global_position = book.global_position
	_pages.restart()
	set_process(true)


func _on_charge_ended() -> void:
	_gather.emitting = false
	set_process(false)


func _on_orb_fired(orb: SpiritOrb) -> void:
	_sparks.global_position = orb.global_position
	_sparks.direction = orb.get_direction()
	_sparks.restart()
	_flash.global_position = orb.global_position
	_flash.visible = true
	_restart(_flash_tween)
	_flash_tween = create_tween()
	_flash_tween.tween_method(_set_flash, 0.0, 1.0, flash_time)
	_flash_tween.tween_callback(_flash.hide)


func _set_flash(t: float) -> void:
	_flash.scale = Vector3.ONE * flash_size * maxf(sin(PI * pow(t, 0.6)), 0.01)
	_flash_material.set_shader_parameter(&"spin", t * 0.8)


func _play_swirl(duration: float) -> void:
	var feet := actor.global_position
	_swirl.global_position = feet + Vector3.UP * _swirl_half_height()
	_puffs.global_position = feet + Vector3.UP * lean_pivot * 0.7
	_puffs.restart()
	_set_swirl(0.0)
	_swirl.visible = true
	_restart(_swirl_tween)
	_swirl_tween = create_tween()
	_swirl_tween.tween_method(_set_swirl, 0.0, 1.0, duration + swirl_linger)
	_swirl_tween.tween_callback(_swirl.hide)


func _set_swirl(t: float) -> void:
	_swirl_material.set_shader_parameter(&"progress", t)
	var spread := lerpf(1.15, 0.75, t)
	_swirl.scale = Vector3(spread, 1.0, spread)


func _swirl_half_height() -> float:
	return (_swirl.mesh as CylinderMesh).height * 0.5


func _on_marker_shown(duration: float) -> void:
	_restart(_sigil_tween)
	_sigil_tween = create_tween()
	_set_sigil(0.0)
	_sigil_tween.tween_method(_set_sigil, 0.0, 1.0, duration)


func _set_sigil(t: float) -> void:
	(sigil.material_override as ShaderMaterial).set_shader_parameter(&"gather", t)


func _restart(tween: Tween) -> void:
	if tween:
		tween.kill()
