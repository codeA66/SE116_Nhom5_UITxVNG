class_name RopeCake
extends CoursePiece
## Bánh kem nằm giữa dây. Dây chùng quá thì tuột, căng quá thì bật, kiểu nào cũng úp lên đầu một đứa.

## Bánh vừa bung ra và đang bay về phía victim
signal splatted(victim: TwoFox)

enum Phase { WAITING, CARRIED, FALLING, SERVED }

const CREAM_NAME := "CreamHat"

@export var table: CakeTable
@export var cream_scene: PackedScene
## Các chặng dọc đường, theo thứ tự: bánh mới hiện lại ở chặng gần nhất đã qua
@export var stages: Array[Marker3D] = []
@export var stage_radius: float = 4.0
@export var pick_radius: float = 1.1

@export_group("Balance")
## Độ căng dây giữ được bánh
@export_range(0.0, 1.0) var slack_limit: float = 0.42
@export_range(0.5, 1.5) var strain_limit: float = 0.99
## Quá mức bấy lâu thì rớt; bánh lắc càng lúc càng mạnh để báo trước
@export var slack_time: float = 0.8
@export var strain_time: float = 0.55
@export var wobble: float = 0.45

@export_group("Splat")
@export var splat_time: float = 0.42
@export var respawn_time: float = 1.1
@export var cream_max: int = 5

var _phase: Phase = Phase.WAITING
var _home: Vector3
var _next_stage: int = 0
var _slack: float = 0.0
var _strain: float = 0.0
var _time: float = 0.0
var _tween: Tween

@onready var _visual: Node3D = $Visual
@onready var _sound: AudioStreamPlayer = $Sound


func _on_setup() -> void:
	_home = global_position
	table.solved.connect(_on_served)
	process_physics_priority = 10


func on_section_reset() -> void:
	if _phase != Phase.SERVED:
		_wait_at_home()


func get_phase() -> Phase:
	return _phase


func get_stage() -> int:
	return _next_stage


## x = chùng quá bao lâu, y = căng quá bao lâu
func get_imbalance() -> Vector2:
	return Vector2(_slack, _strain)


## Theo chủ phòng: bánh đang chờ hay đang được khiêng, lắc cỡ nào. Lúc bánh bay thì có splat_on lo
func follow_state(phase: Phase, stage: int, imbalance: Vector2) -> void:
	if _phase == Phase.SERVED:
		return
	_next_stage = clampi(stage, 0, stages.size())
	if _next_stage > 0:
		_home = stages[_next_stage - 1].global_position
	_slack = imbalance.x
	_strain = imbalance.y
	if phase == _phase:
		return
	if phase == Phase.CARRIED:
		_wait_at_home()
		_phase = Phase.CARRIED
	elif phase == Phase.WAITING and _phase == Phase.CARRIED:
		_wait_at_home()


func _physics_process(delta: float) -> void:
	_time += delta
	match _phase:
		Phase.WAITING:
			if not is_follower:
				_try_pick()
		Phase.CARRIED:
			_carry(delta)


func _try_pick() -> void:
	var middle := _get_middle()
	var gap := Vector2(middle.x - global_position.x, middle.z - global_position.z).length()
	if gap < pick_radius and _are_grounded() and course.link.tension > slack_limit:
		_phase = Phase.CARRIED
		_slack = 0.0
		_strain = 0.0


func _carry(delta: float) -> void:
	var tension := course.link.tension
	_slack = maxf(_slack + (delta if tension < slack_limit else -delta * 1.5), 0.0)
	_strain = maxf(_strain + (delta if tension > strain_limit else -delta * 1.5), 0.0)
	var danger := clampf(maxf(_slack / slack_time, _strain / strain_time), 0.0, 1.0)
	global_position = _get_middle() + Vector3.UP * (0.8 - 0.55 * _slack / slack_time)
	_visual.rotation = Vector3(sin(_time * 13.0), 0.0, cos(_time * 11.0)) * wobble * danger
	if is_follower:
		return
	if danger >= 1.0 or not _are_grounded():
		_splat()
		return
	_check_stage()
	if table.is_near(global_position):
		table.solve()


func _on_served() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_phase = Phase.SERVED
	_visual.visible = true
	_visual.rotation = Vector3.ZERO
	global_position = table.global_position + Vector3.UP * table.top_height


func _check_stage() -> void:
	if _next_stage >= stages.size():
		return
	if stages[_next_stage].global_position.distance_to(global_position) < stage_radius:
		_home = stages[_next_stage].global_position
		_next_stage += 1


func _splat() -> void:
	var victim := course.foxes[0]
	for fox: TwoFox in course.foxes:
		if fox.global_position.distance_to(global_position) < victim.global_position.distance_to(global_position):
			victim = fox
	# Hai đứa đứng cách đều nhau thì hên xui
	if absf(course.foxes[0].global_position.distance_to(global_position) - course.foxes[1].global_position.distance_to(global_position)) < 0.3:
		victim = course.foxes.pick_random()
	splat_on(victim)


## Bay một vòng cung rồi úp lên đầu victim
func splat_on(victim: TwoFox) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_phase = Phase.FALLING
	splatted.emit(victim)
	var from := global_position
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.tween_method(_fly_to.bind(from, victim), 0.0, 1.0, splat_time)
	_tween.tween_callback(_hit.bind(victim))
	_tween.tween_interval(respawn_time)
	_tween.tween_callback(_wait_at_home)


func _fly_to(ratio: float, from: Vector3, victim: TwoFox) -> void:
	global_position = from.lerp(victim.global_position + Vector3.UP * 1.5, ratio) + Vector3.UP * sin(ratio * PI) * 1.6
	_visual.rotation.x = ratio * PI


func _hit(victim: TwoFox) -> void:
	_visual.visible = false
	_sound.play()
	ScreenShake.add_trauma(0.3)
	course.stats.tally("Vua úp bánh", victim)
	_add_cream(victim)


## Kem ở lại trên đầu tới hết màn, úp thêm thì cao thêm
func _add_cream(victim: TwoFox) -> void:
	var hat := victim.visual.get_node_or_null(CREAM_NAME) as Node3D
	if hat == null:
		hat = cream_scene.instantiate() as Node3D
		hat.name = CREAM_NAME
		victim.visual.add_child(hat)
		return
	hat.scale = (hat.scale + Vector3(0.12, 0.3, 0.12)).min(Vector3(1.0 + 0.12 * cream_max, 1.0 + 0.3 * cream_max, 1.0 + 0.12 * cream_max))


func _wait_at_home() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_phase = Phase.WAITING
	global_position = _home
	reset_physics_interpolation()
	_visual.rotation = Vector3.ZERO
	_visual.visible = true


func _get_middle() -> Vector3:
	return (course.foxes[0].global_position + course.foxes[1].global_position) * 0.5


func _are_grounded() -> bool:
	return not course.foxes[0].is_off_ground() and not course.foxes[1].is_off_ground()
