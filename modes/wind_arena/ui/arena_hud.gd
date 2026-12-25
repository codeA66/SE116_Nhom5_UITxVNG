class_name ArenaHud
extends CanvasLayer
## Giao diện Đấu trường gió: máu của cả đội, đợt mấy, ô kỹ năng đang có, bảng thắng thua.

const HEALTH_BAR: PackedScene = preload("res://ui/hud/health/health_bar.tscn")
const HEALTH_SEGMENT: PackedScene = preload("res://ui/hud/health/segment/health_segment.tscn")
const VIGNETTE: PackedScene = preload("res://ui/hud/health/feedback/hurt_vignette.tscn")

@export var results_lock_time: float = 1.2
@export var results_delay: float = 1.1
## Ô máu của con đang gục mờ đi
@export var downed_tint: Color = Color(1.0, 1.0, 1.0, 0.45)

var _shout_tween: Tween
var _again_action: Callable = _restart
## Cáo của máy này luôn ở góc trái, các bạn xếp dọc ở góc phải
var _corners: Dictionary[ArenaFox, Control] = {}

@onready var _my_seat: Control = %SeatMine
## Mẫu cho từng người bạn
@onready var _friend_seat: Control = %SeatFriend
@onready var _strike_key: KeyGlyph = %StrikeKey
@onready var _roll_key: KeyGlyph = %RollKey
@onready var _wave: Label = %Wave
@onready var _shout: Label = %Shout
@onready var _results: Control = %Results
@onready var _result_title: Label = %ResultTitle
@onready var _result_text: RichTextLabel = %ResultText
@onready var _again: Button = %Again


func _ready() -> void:
	_results.visible = false
	_wave.visible = false
	_shout.modulate.a = 0.0
	_again.pressed.connect(func() -> void: _again_action.call())


func bind(foxes: Array[ArenaFox]) -> void:
	var mine := foxes[foxes.find_custom(func(fox: ArenaFox) -> bool: return fox.is_local)]
	for fox: ArenaFox in foxes:
		var seat := _my_seat
		if fox != mine:
			seat = _friend_seat.duplicate() as Control
			_friend_seat.get_parent().add_child(seat)
		_corners[fox] = seat
		var owner_label := seat.get_node(^"Owner") as Label
		owner_label.text = fox.display_name
		owner_label.add_theme_color_override(&"font_color", fox.accent)
		var bar := HEALTH_BAR.instantiate() as HealthBar
		bar.segment_scene = HEALTH_SEGMENT
		bar.health = fox.health
		bar.alignment = BoxContainer.ALIGNMENT_BEGIN if fox == mine else BoxContainer.ALIGNMENT_END
		seat.add_child(bar)
	_friend_seat.visible = false
	var vignette := VIGNETTE.instantiate() as HurtVignette
	vignette.hurtbox = mine.hurtbox
	vignette.health = mine.health
	add_child(vignette)
	move_child(vignette, 0)
	_strike_key.text = mine.input.get_key_label(FoxInput.Command.SKILL)
	_roll_key.text = mine.input.get_key_label(FoxInput.Command.ROLL)


## Nút ở bảng tổng kết làm việc khác thay vì nạp lại scene
func set_again(action: Callable) -> void:
	_again_action = action


func show_wave(number: int, total: int) -> void:
	_wave.text = "%s %d/%d" % [tr("Đợt"), number, total]
	_wave.visible = true
	_say("%s %d" % [tr("Đợt"), number])


func show_present(fox: ArenaFox, on: bool) -> void:
	_corners[fox].visible = on


func show_downed(fox: ArenaFox) -> void:
	_corners[fox].modulate = downed_tint
	if fox.teammates.any(func(friend: ArenaFox) -> bool: return friend.is_local and friend.is_standing()):
		_say(tr("Cứu bạn!"))


func show_revived(fox: ArenaFox) -> void:
	_corners[fox].modulate = Color.WHITE


func show_results(won: bool, stats: ArenaStats, foxes: Array[ArenaFox]) -> void:
	await get_tree().create_timer(results_delay, true, false, true).timeout
	if not is_inside_tree():
		return
	_result_title.text = "Thắng rồi!" if won else "Cả đội gục rồi!"
	var lines := PackedStringArray()
	@warning_ignore("integer_division")
	lines.append("%s  [b]%02d:%02d[/b]" % [tr("Thời gian"), int(stats.elapsed) / 60, int(stats.elapsed) % 60])
	lines.append("")
	for fox: ArenaFox in foxes:
		var line := "[color=#%s]%s[/color]   %s" % [fox.accent.to_html(false), tr(fox.display_name), tr("hạ %d quái") % stats.kills[fox]]
		if stats.rescues[fox] > 0:
			line += "   %s" % (tr("cứu bạn %d lần") % stats.rescues[fox])
		lines.append(line)
	_result_text.text = "\n".join(lines)
	_results.visible = true
	# Đang bấm chuột chém mà bảng hiện ra thì nút bị bấm luôn: chờ một nhịp mới nhận
	_again.disabled = true
	await get_tree().create_timer(results_lock_time, true, false, true).timeout
	_again.disabled = false
	_again.grab_focus()


func _say(text: String) -> void:
	_shout.text = text
	if _shout_tween:
		_shout_tween.kill()
	_shout.modulate.a = 1.0
	_shout.scale = Vector2.ONE * 1.25
	_shout_tween = create_tween()
	_shout_tween.tween_property(_shout, ^"scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shout_tween.tween_interval(0.8)
	_shout_tween.tween_property(_shout, ^"modulate:a", 0.0, 0.3)


func _restart() -> void:
	get_tree().reload_current_scene()
