class_name DodgeDrill
extends Node3D
## Chặng tập lướt né: tượng bắn tia thật, nhưng trong hành lang tập tia không trừ máu.
## Một lượt né = từ lúc tượng khoá mục tiêu tới hết lượt quét, người chơi bắt đầu lướt (sau lúc khoá) và không bị tia trúng.
## Đủ step.required lượt thì chặng xong, tượng thôi bắn.

## Tia trúng người chơi (đã bị nuốt, không trừ máu)
signal hit_taken
## Né thành công một lượt
signal dodged(count: int)

@export var statue: LaserStatue
@export var step: CourseStep
## Hành lang tập: chỉ nuốt đòn tia khi người chơi ở trong
@export var zone_area: Area3D
## Bật: tượng không vỡ được (vỡ thì không còn tia để tập, chặng kẹt)
@export var invulnerable_statue: bool = true
@export_group("Chữ nổi")
@export var dodge_text: String = "Né được!"
@export var hit_text: String = "Lướt để né!"
@export var dodge_color: Color = Color(0.95, 0.86, 0.55)
@export var hit_color: Color = Color(1.0, 0.55, 0.4)
## Độ cao chữ trên đầu Foxy
@export var text_height: float = 2.2
@export var text_time: float = 1.1

var _player: Player
var _hurtbox: HurtboxComponent
var _in_shot: bool = false
var _dashed: bool = false
var _hit: bool = false
var _label: Label3D
var _label_tween: Tween
var _interceptor: Callable = _intercept


func _ready() -> void:
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 64
	_label.outline_size = 14
	_label.pixel_size = 0.006
	_label.visible = false
	_label.top_level = true
	add_child(_label)
	if zone_area:
		zone_area.body_entered.connect(_on_body_entered)
		zone_area.body_exited.connect(_on_body_exited)
	if statue:
		statue.hurtbox.invulnerable = invulnerable_statue
		statue.locked.connect(_on_locked)
		statue.fired.connect(_on_fired)
	if step:
		step.activated.connect(_on_step_done)


func _exit_tree() -> void:
	_release_player()


func _on_body_entered(body: Node3D) -> void:
	var player := body as Player
	if player == null or player == _player:
		return
	_player = player
	_hurtbox = player.get_node(^"HurtboxComponent") as HurtboxComponent
	_hurtbox.add_hit_interceptor(_interceptor)
	player.state_machine.state_changed.connect(_on_player_state_changed)


func _on_body_exited(body: Node3D) -> void:
	if body == _player:
		_release_player()


func _release_player() -> void:
	if is_instance_valid(_hurtbox):
		_hurtbox.remove_hit_interceptor(_interceptor)
	if is_instance_valid(_player) and _player.state_machine.state_changed.is_connected(_on_player_state_changed):
		_player.state_machine.state_changed.disconnect(_on_player_state_changed)
	_player = null
	_hurtbox = null


func _intercept(info: DamageInfo) -> bool:
	var source := info.source as Node
	if source == null or not (source == statue or statue.is_ancestor_of(source)):
		return false
	if _in_shot:
		_hit = true
	hit_taken.emit()
	_float_text(hit_text, hit_color)
	return true


func _on_locked(_center: Vector3) -> void:
	_in_shot = true
	_dashed = false
	_hit = false
	# Đang lướt sẵn lúc khoá không tính: chỉ lần bấm lướt sau khi khoá (đi qua cảnh chậm dạy bấm lướt) mới là né


func _on_player_state_changed(_from: StringName, to: StringName) -> void:
	if _in_shot and to == PlayerState.DASH:
		_dashed = true


func _on_fired(_from: Vector3, _to: Vector3) -> void:
	if not _in_shot:
		return
	# Chờ hết lượt quét (thêm chút để đòn trúng cuối lượt kịp báo)
	await get_tree().create_timer(statue.data.sweep_time + 0.1, false).timeout
	_resolve_shot()


func _resolve_shot() -> void:
	if not _in_shot:
		return
	_in_shot = false
	if _dashed and not _hit and is_instance_valid(_player) and step and not step.is_active():
		step.add_progress()
		dodged.emit(step.count)
		_float_text(dodge_text, dodge_color)


func _on_step_done() -> void:
	_in_shot = false
	statue.disable_damage()
	statue.hide_warning()
	statue.set_beam(LaserStatue.BeamMode.OFF)
	# Tween mờ vệt cháy chạy trên chính tượng: tắt xử lý ngay thì tween đứng hình, vệt sáng nằm lại mãi.
	# Cho vệt mờ hết rồi mới tắt (lúc này tượng đang nghỉ cooldown, không ngắm lại kịp)
	statue.fade_trail()
	await get_tree().create_timer(statue.data.trail_fade_time + 0.05, false).timeout
	if is_instance_valid(statue):
		statue.process_mode = Node.PROCESS_MODE_DISABLED


func _float_text(text: String, color: Color) -> void:
	if not is_instance_valid(_player):
		return
	if _label_tween:
		_label_tween.kill()
	_label.text = text
	_label.modulate = color
	_label.global_position = _player.global_position + Vector3.UP * text_height
	_label.visible = true
	_label_tween = create_tween()
	_label_tween.tween_property(_label, ^"global_position:y", _label.global_position.y + 0.6, text_time)
	_label_tween.parallel().tween_property(_label, ^"modulate:a", 0.0, text_time).set_ease(Tween.EASE_IN)
	_label_tween.tween_callback(_label.hide)
