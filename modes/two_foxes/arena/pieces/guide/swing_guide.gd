class_name SwingGuide
extends Node3D
## Hướng dẫn qua hố bằng hình, không chữ: vòng tròn chỗ ghì -> đường chấm cú đu -> bên kia ghì -> đường chấm chạy qua.
## Gốc node = chỗ đứng ghì sát mép, trục -Z chỉ sang bờ bên kia. Chỉ chỉ dẫn, không đụng vào cách chơi.

enum Step { NONE, BRACE, SWING, HOLD, FOLLOW }

const PATH_STEP := 1.0 / 30.0
const RUN_STEP := 0.15
const MAX_RUN_STEPS := 40
## Khớp với TwoFoxSwing: rời mép bấy lâu mới xét đáp, và nhịp vồng của cú đu
const MIN_AIR_TIME := 0.12
const HOP_TIME := 0.9
## Lệch sang bên kia quá chừng này mới đổi phía, đứng giữa thì đường chấm không nhảy qua lại
const SIDE_DEADZONE := 1.0

## Từ chỗ ghì tới giữa hố (m): quá mức này là đã sang bờ bên kia
@export var gap_distance: float = 3.0
## Ghì gọn trong vòng tròn mới tính: lùi xa mép hơn 1 m là dây không với tới bờ bên kia
@export var brace_radius: float = 0.85
## Chỗ đứng của người đu so với chỗ ghì; bên trái thì lật lại
@export var launch_offset: Vector3 = Vector3(3.8, 0.0, 1.2)

@export_group("Look")
@export var pulse_rate: float = 5.0
@export var pulse_amount: float = 0.08

var _foxes: Array[TwoFox] = []
var _link: RopeLink
var _step: Step = Step.NONE
## Con cáo mà bước hiện tại nói tới (đang ghì hoặc cần ghì)
var _focus: TwoFox
var _side: float = 1.0
var _shown_side: float = 1.0
var _inside: int = 0
var _done: bool = false

@onready var _zone: Area3D = $Zone
@onready var _brace_ring: MeshInstance3D = $BraceRing
@onready var _launch_ring: MeshInstance3D = $LaunchRing
@onready var _dots: DotPath = $DotPath
@onready var _key: KeyCue = $KeyCue


func _ready() -> void:
	_zone.body_entered.connect(_on_zone_changed.bind(1))
	_zone.body_exited.connect(_on_zone_changed.bind(-1))
	_set_running(false)


## Màn chơi gọi khi mở phòng
func setup(foxes: Array[TwoFox], link: RopeLink) -> void:
	_foxes = foxes
	_link = link


func on_section_reset() -> void:
	_done = false
	_set_running(_inside > 0)


func _physics_process(_delta: float) -> void:
	var previous_focus := _focus
	var step := _find_step()
	if _done:
		_set_running(false)
		return
	if step == _step and _focus == previous_focus and _side == _shown_side:
		return
	_show_step(step)


func _process(_delta: float) -> void:
	var pulse := 1.0 + pulse_amount * sin(Time.get_ticks_msec() * 0.001 * pulse_rate)
	_brace_ring.scale = Vector3(pulse, 1.0, pulse)
	_launch_ring.scale = _brace_ring.scale


func _find_step() -> Step:
	for fox: TwoFox in _foxes:
		if fox.is_off_ground():
			_focus = null
			return Step.NONE
	var crossed: TwoFox = null
	var crossed_count := 0
	for fox: TwoFox in _foxes:
		if to_local(fox.global_position).z < -gap_distance:
			crossed = fox
			crossed_count += 1
	if crossed_count == _foxes.size():
		_done = true
		return Step.NONE
	if crossed:
		_focus = crossed
		return Step.FOLLOW if crossed.is_anchored() else Step.HOLD
	return _find_first_step()


## Chưa ai qua: tìm người ghì đúng chỗ, chưa có thì nhắc người đang đứng trong vòng tròn
func _find_first_step() -> Step:
	_focus = null
	for fox: TwoFox in _foxes:
		if global_position.distance_to(fox.global_position) > brace_radius:
			continue
		_focus = fox
		if fox.is_anchored():
			var partner_x := to_local(_link.get_partner(fox).global_position).x
			if absf(partner_x) > SIDE_DEADZONE:
				_side = signf(partner_x)
			return Step.SWING
	return Step.BRACE


func _show_step(step: Step) -> void:
	_step = step
	_shown_side = _side
	_brace_ring.visible = step == Step.BRACE
	_launch_ring.visible = step == Step.SWING
	_dots.hide_path()
	_key.hide_cue()
	if _focus and (step == Step.BRACE or step == Step.HOLD):
		_key.show_for(_focus, FoxInput.Command.BRACE)
	if step == Step.SWING:
		var launch := Vector3(launch_offset.x * _side, _launch_ring.position.y, launch_offset.z)
		_launch_ring.position = launch
		_dots.show_path(_build_swing_path(to_global(Vector3(launch.x, 0.0, launch.z))))
	elif step == Step.FOLLOW:
		_dots.show_path(PackedVector3Array([global_position, _focus.global_position]))


## Tính đường bay đúng bằng thông số của cú đu, chỉnh tuning thì đường chấm tự đúng theo
func _build_swing_path(start: Vector3) -> PackedVector3Array:
	var swinger := _link.get_partner(_focus)
	var tuning := swinger.tuning
	var pivot := _focus.global_position
	var forward := -global_basis.z.normalized()
	var points := PackedVector3Array([start])
	var point := start
	for i in MAX_RUN_STEPS:
		point += forward * RUN_STEP
		if not _link.find_ground(point, pivot.y).is_finite():
			break
	points.append(point)
	var angle := atan2(point.z - pivot.z, point.x - pivot.x)
	var radius := Vector2(point.x - pivot.x, point.z - pivot.z).length()
	var spin := 1.0 if forward.dot(Vector3(-sin(angle), 0.0, cos(angle))) >= 0.0 else -1.0
	var time := 0.0
	while time < tuning.swing_max_time:
		time += PATH_STEP
		radius = maxf(move_toward(radius, _link.settings.length, tuning.swing_extend_speed * PATH_STEP), 1.0)
		angle += spin * tuning.swing_launch_speed / radius * PATH_STEP
		point = pivot + Vector3(cos(angle), 0.0, sin(angle)) * radius
		point.y = pivot.y + tuning.swing_hop * sin(minf(time / HOP_TIME, 1.0) * PI)
		points.append(point)
		if time > MIN_AIR_TIME and _link.find_ground(point, pivot.y).is_finite():
			break
	return points


func _set_running(running: bool) -> void:
	var active := running and not _done and not _foxes.is_empty()
	set_physics_process(active)
	set_process(active)
	_focus = null
	_show_step(Step.NONE)


func _on_zone_changed(_body: Node3D, change: int) -> void:
	_inside = maxi(_inside + change, 0)
	# Chỉ bật/tắt khi con đầu tiên vào hoặc con cuối cùng ra
	if is_physics_processing() != (_inside > 0):
		_set_running(_inside > 0)
