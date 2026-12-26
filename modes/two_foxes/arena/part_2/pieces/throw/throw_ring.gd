class_name ThrowRing
extends CoursePiece
## Sân quăng: một đứa ghì, đứa kia chạy quanh lấy đà. Thả tay thì cả hai cùng bay theo hướng đang chạy.
## Đường chấm chỉ hiện đúng lúc thả ra là bay tới đất: nhìn nó mà canh tay.

## Người đang ghì ở máy này vừa thả tay: bạn ở máy kia phải bay cùng vận tốc
signal thrown(velocity: Vector3)

enum Hint { NONE, BRACE, RUN, FLY }

const PREVIEW_POINTS := 10
const TRACK_POINTS := 24

## Ra xa tâm hơn chừng này thì hết tác dụng
@export var reach: float = 9.0
## Dây phải căng tới mức này và chạy ngang đủ nhanh mới vào vòng quay
@export_range(0.0, 1.0) var start_tension: float = 0.72
@export var start_side_speed: float = 3.0
@export var lift: float = 11.5
## Lệch hướng ít hơn góc này thì kéo bớt về phía bờ bên kia (trục -Z)
@export_range(0.0, 90.0) var assist_angle: float = 45.0
@export_range(0.0, 1.0) var assist_pull: float = 0.6

## Đứng gần tâm chừng này thì hiện phím ghì trên đầu
@export var hint_radius: float = 1.6
@export var track_radius: float = 5.4

var _hint: Hint = Hint.NONE
var _hint_fox: TwoFox

@onready var _dots: DotPath = $DotPath
@onready var _cue: KeyCue = $KeyCue


func _on_setup() -> void:
	for fox: TwoFox in course.foxes:
		(fox.state_machine.get_node(^"Whirl") as TwoFoxWhirl).released.connect(_on_released)


func _on_section_changed(section: CourseSection) -> void:
	super(section)
	_clear_hint()


func _physics_process(_delta: float) -> void:
	for fox: TwoFox in course.foxes:
		var whirl := fox.state() as TwoFoxWhirl
		if whirl:
			_preview(fox, whirl)
			_release_remote(fox, whirl)
			return
	_show_hint()
	for fox: TwoFox in course.foxes:
		if _can_start(fox):
			fox.state_machine.transition_to(&"Whirl")
			return


func _can_start(fox: TwoFox) -> bool:
	var partner := course.link.get_partner(fox)
	if not fox.is_local or fox.state().name != &"Run" or not partner.is_anchored() or course.link.tension < start_tension:
		return false
	if partner.global_position.distance_to(global_position) > reach:
		return false
	var toward := course.link.direction_to_partner(fox)
	var side := fox.velocity - toward * fox.velocity.dot(toward)
	return Vector2(side.x, side.z).length() > start_side_speed


## Trước khi quay: đứng giữa thì nhắc phím ghì, có đứa ghì rồi thì chấm chạy vòng quanh chỉ đường cho đứa kia
func _show_hint() -> void:
	var hint := Hint.NONE
	var hinted: TwoFox = null
	for fox: TwoFox in course.foxes:
		if fox.is_off_ground() or fox.global_position.distance_to(global_position) > hint_radius:
			continue
		hinted = fox
		if fox.is_anchored():
			hint = Hint.RUN
			break
		hint = Hint.BRACE
	if hint == _hint and hinted == _hint_fox:
		return
	_clear_hint()
	_hint = hint
	_hint_fox = hinted
	if hint == Hint.BRACE:
		_cue.show_for(hinted, FoxInput.Command.BRACE)
	elif hint == Hint.RUN:
		var points := PackedVector3Array()
		for i in TRACK_POINTS + 1:
			points.append(global_position + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / TRACK_POINTS) * track_radius)
		_dots.show_path(points)


func _clear_hint() -> void:
	_hint = Hint.NONE
	_hint_fox = null
	_cue.hide_cue()
	_dots.hide_path()


func _preview(fox: TwoFox, whirl: TwoFoxWhirl) -> void:
	var velocity := _get_launch(whirl.get_direction(), whirl.speed)
	var flight := 2.0 * lift / fox.tuning.toss_gravity
	var landing := fox.global_position + Vector3(velocity.x, 0.0, velocity.z) * flight
	var partner_landing := course.link.get_partner(fox).global_position + Vector3(velocity.x, 0.0, velocity.z) * flight
	var is_good := _is_across(landing) and _is_across(partner_landing)
	if not is_good:
		if _hint != Hint.NONE:
			_clear_hint()
		return
	if _hint != Hint.FLY:
		_clear_hint()
		_hint = Hint.FLY
	var points := PackedVector3Array()
	for i in PREVIEW_POINTS + 1:
		var time := flight * i / PREVIEW_POINTS
		points.append(fox.global_position + velocity * time + Vector3.DOWN * 0.5 * fox.tuning.toss_gravity * time * time)
	_dots.show_path(points)


func _is_across(point: Vector3) -> bool:
	return to_local(point).z < -reach and course.link.find_ground(point, global_position.y).is_finite()


func _get_launch(direction: Vector3, speed: float) -> Vector3:
	var forward := -global_basis.z.normalized()
	var aimed := direction
	if direction.angle_to(forward) < deg_to_rad(assist_angle):
		aimed = direction.slerp(forward, assist_pull)
	return aimed * speed + Vector3.UP * lift


## Bạn chạy ở máy khác, mình ghì ở máy này: máy này biết lúc thả tay nên ra lệnh quăng
func _release_remote(runner: TwoFox, whirl: TwoFoxWhirl) -> void:
	var partner := course.link.get_partner(runner)
	if runner.is_local or not partner.is_local or partner.is_anchored() or partner.is_off_ground():
		return
	thrown.emit(_get_launch(whirl.get_direction(), whirl.speed))
	_on_released(runner, whirl.get_direction(), whirl.speed)


## Máy của người ghì báo sang: con cáo của máy này bay
func throw_local(velocity: Vector3) -> void:
	for fox: TwoFox in course.foxes:
		if not fox.is_off_ground():
			TwoFoxTossed.launch(fox, velocity)
	_clear_hint()
	ScreenShake.add_trauma(0.4)


func _on_released(runner: TwoFox, direction: Vector3, speed: float) -> void:
	if not is_physics_processing():
		return
	var velocity := _get_launch(direction, speed)
	for fox: TwoFox in [course.link.get_partner(runner), runner]:
		if not fox.is_off_ground():
			TwoFoxTossed.launch(fox, velocity)
	_clear_hint()
	ScreenShake.add_trauma(0.4)
