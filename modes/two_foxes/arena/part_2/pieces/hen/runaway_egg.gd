class_name RunawayEgg
extends CoursePiece
## Trứng trộm: chạm vào là ôm. Ôm thì chạy chậm, nút kỹ năng thành nút ném cho bạn.

signal taken
signal nested

enum Phase { RESTING, HELD, FLYING, NESTED }

@export var nest: EggNest
@export var grab_radius: float = 1.1
@export_range(0.1, 1.0) var carry_speed: float = 0.7
@export var throw_height: float = 2.0
@export var throw_time: float = 0.45
## Vừa văng ra thì chưa nhặt lại được ngay
@export var loose_time: float = 0.5
@export var head_height: float = 1.75
## Gà tới gần hơn chừng này thì nhắc nút ném
@export var warn_distance: float = 5.0

var holder: TwoFox

var _phase: Phase = Phase.RESTING
var _receiver: TwoFox
var _last_holder: TwoFox
var _home: Vector3
var _safe_ground: Vector3
var _from: Vector3
var _fly_time: float = 0.0
var _loose_left: float = 0.0
var _skill: StringName

@onready var _sound: AudioStreamPlayer = $Sound
@onready var _cue: KeyCue = $KeyCue


func _on_setup() -> void:
	_home = global_position
	_safe_ground = _home
	process_physics_priority = 10
	for fox: TwoFox in course.foxes:
		fox.state_machine.state_changed.connect(_on_fox_state_changed.bind(fox))


func on_section_reset() -> void:
	if _phase == Phase.NESTED:
		return
	_let_go()
	_last_holder = null
	_loose_left = 0.0
	_rest_at(_home)


## Đứa mà gà nên rượt: đang ôm, sắp bắt được, hoặc vừa làm rơi
func get_thief() -> TwoFox:
	if _phase == Phase.FLYING:
		return _receiver
	return holder if holder else _last_holder


## Bị mổ: trứng văng ra trước mặt
func knock_loose(direction: Vector3) -> void:
	if _phase != Phase.HELD:
		return
	var spot := holder.global_position + direction * 2.5
	_let_go()
	var ground := course.link.find_ground(spot, _safe_ground.y)
	_rest_at(ground if ground.is_finite() else _safe_ground)
	_loose_left = loose_time


func warn(hen_distance: float) -> void:
	var close := _phase == Phase.HELD and hen_distance < warn_distance
	if close == _cue.visible:
		return
	if close:
		_cue.show_for(holder, FoxInput.Command.SKILL)
	else:
		_cue.hide_cue()


func _physics_process(delta: float) -> void:
	match _phase:
		Phase.RESTING:
			_loose_left = maxf(_loose_left - delta, 0.0)
			if _loose_left <= 0.0:
				_try_grab()
		Phase.HELD:
			_follow_holder()
		Phase.FLYING:
			_fly(delta)


func _try_grab() -> void:
	for fox: TwoFox in course.foxes:
		if not _can_hold(fox):
			continue
		if Vector2(fox.global_position.x - global_position.x, fox.global_position.z - global_position.z).length() < grab_radius:
			_hold(fox)
			return


func _can_hold(fox: TwoFox) -> bool:
	return not fox.is_off_ground() and not fox.state() is TwoFoxSquashed


func _hold(fox: TwoFox) -> void:
	_phase = Phase.HELD
	holder = fox
	_last_holder = fox
	_skill = fox.skill_state
	fox.skill_state = &"Throw"
	fox.move_speed_scale = carry_speed
	_sound.play()
	taken.emit()


func _let_go() -> void:
	_cue.hide_cue()
	if holder == null:
		return
	holder.skill_state = _skill
	holder.move_speed_scale = 1.0
	holder = null


func _follow_holder() -> void:
	global_position = holder.global_position + Vector3.UP * head_height
	if holder.is_off_ground():
		return
	_safe_ground = holder.global_position
	if nest.is_near(holder.global_position):
		_let_go()
		_phase = Phase.NESTED
		global_position = nest.global_position + Vector3.UP * 0.2
		nest.place()
		nested.emit()


func _throw() -> void:
	_receiver = course.link.get_partner(holder)
	_from = global_position
	_fly_time = 0.0
	_let_go()
	_phase = Phase.FLYING


func _fly(delta: float) -> void:
	_fly_time += delta
	var ratio := minf(_fly_time / throw_time, 1.0)
	var to := _receiver.global_position + Vector3.UP * head_height
	global_position = _from.lerp(to, ratio) + Vector3.UP * sin(ratio * PI) * throw_height
	if ratio < 1.0:
		return
	if _can_hold(_receiver):
		_hold(_receiver)
		return
	var ground := course.link.find_ground(_receiver.global_position, _safe_ground.y)
	_rest_at(ground if ground.is_finite() else _safe_ground)


func _rest_at(spot: Vector3) -> void:
	_phase = Phase.RESTING
	global_position = spot
	reset_physics_interpolation()


func _on_fox_state_changed(_from_state: StringName, to: StringName, fox: TwoFox) -> void:
	if to == &"Throw" and fox == holder and _phase == Phase.HELD:
		_throw()
