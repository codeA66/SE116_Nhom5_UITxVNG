class_name TwoFoxesHud
extends CanvasLayer
## Giao diện trong lúc chơi: tên phòng, ô kỹ năng của từng người, đồng hồ và bảng tổng kết.

@export var cues: Array[FoxCue] = []
## Hình trên ô kỹ năng theo state kỹ năng của cáo; cáo mới thì thêm một dòng
@export var skill_icons: Dictionary[StringName, Texture2D] = {}
@export var fall_lines: PackedStringArray = [
	"Tại ai?", "Hai đứa rơi rồi!", "Ghì đi chứ!", "Lại nào!", "Chưa đổ lỗi vội!",
]
@export var results_lock_time: float = 1.5

var _tween: Tween
## Nguồn điều khiển của từng người, theo thứ tự góc màn hình
var _seats: Array[FoxInput] = []
var _again_action: Callable = _restart

@onready var _title: Label = %Title
@onready var _clock: Label = %Clock
@onready var _shout: Label = %Shout
@onready var _keys: Array[Control] = [%KeysA, %KeysB]
@onready var _results: Control = %Results
@onready var _result_text: RichTextLabel = %ResultText
@onready var _again: Button = %Again


func _ready() -> void:
	_results.visible = false
	_shout.modulate.a = 0.0
	_again.pressed.connect(func() -> void: _again_action.call())


func bind(foxes: Array[TwoFox], link: RopeLink) -> void:
	for i in foxes.size():
		cues[i].bind(foxes[i], link)
		_seats.append(foxes[i].input)
	show_keys(foxes)


## Mỗi góc là một người chơi, ghi con cáo người đó đang điều khiển. Gọi lại khi hai người đổi cáo
func show_keys(foxes: Array[TwoFox]) -> void:
	for fox: TwoFox in foxes:
		var seat := _seats.find(fox.input)
		var corner := _keys[seat]
		var owner_label := corner.get_node(^"Owner") as Label
		owner_label.text = fox.display_name
		owner_label.add_theme_color_override(&"font_color", fox.accent)
		(corner.get_node(^"Tiles/Skill/Tile/Icon") as TextureRect).texture = skill_icons.get(fox.skill_state)
		_set_key(corner, ^"Tiles/Skill/Key", fox.input, FoxInput.Command.SKILL)
		_set_key(corner, ^"Tiles/Roll/Key", fox.input, FoxInput.Command.ROLL)
		_set_key(corner, ^"Tiles/Brace/Key", fox.input, FoxInput.Command.BRACE)


## Nút ở bảng tổng kết làm việc khác thay vì chơi lại từ đầu
func set_again(text: String, action: Callable) -> void:
	_again.text = text
	# Nút giấy mực chỉ đọc lại chữ khi đổi ngôn ngữ hoặc đổi cỡ
	_again.notification(NOTIFICATION_TRANSLATION_CHANGED)
	_again_action = action


func show_section(section: CourseSection, number: int, total: int) -> void:
	_title.text = "%d/%d  %s" % [number, total, tr(section.title)]


func set_progress(elapsed: float, falls: int) -> void:
	@warning_ignore("integer_division")
	_clock.text = "%02d:%02d    %s %d" % [int(elapsed) / 60, int(elapsed) % 60, tr("Rơi"), falls]


func show_fall() -> void:
	_shout.text = tr(fall_lines[randi() % fall_lines.size()])
	if _tween:
		_tween.kill()
	_shout.modulate.a = 1.0
	_shout.scale = Vector2.ONE * 1.25
	_tween = create_tween()
	_tween.tween_property(_shout, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(0.7)
	_tween.tween_property(_shout, "modulate:a", 0.0, 0.3)


func show_results(stats: CourseStats, _foxes: Array[TwoFox]) -> void:
	var lines := PackedStringArray()
	@warning_ignore("integer_division")
	lines.append("%s  [b]%02d:%02d[/b]" % [tr("Thời gian"), int(stats.elapsed) / 60, int(stats.elapsed) % 60])
	lines.append("%s  [b]%d[/b]" % [tr("Cả hai cùng rơi"), stats.team_falls])
	lines.append("")
	_append_award(lines, stats.leader(stats.hangs), stats.hangs, tr("Chuyên gia rớt hố"))
	_append_award(lines, stats.leader(stats.rescues), stats.rescues, tr("Người kéo dây"))
	_append_award(lines, stats.leader(stats.friendly_gusts), stats.friendly_gusts, tr("Thổi nhầm bạn mình"))
	for award: String in stats.tallies:
		var book: Dictionary[TwoFox, int] = stats.tallies[award]
		_append_award(lines, stats.leader(book), book, tr(award))
	if stats.team_falls == 0:
		lines.append(tr("Danh hiệu chung: Không rời nửa bước"))
	_result_text.text = "\n".join(lines)
	_results.visible = true
	# Đang giữ phím ghì mà bảng hiện ra thì nút bị bấm luôn: chờ một nhịp mới nhận
	_again.disabled = true
	await get_tree().create_timer(results_lock_time).timeout
	_again.disabled = false
	_again.grab_focus()


func _set_key(corner: Control, path: NodePath, input: FoxInput, command: FoxInput.Command) -> void:
	(corner.get_node(path) as KeyGlyph).text = input.get_key_label(command)


func _append_award(lines: PackedStringArray, fox: TwoFox, book: Dictionary[TwoFox, int], award: String) -> void:
	if fox == null:
		return
	lines.append("%s: [color=#%s]%s[/color] (%d)" % [award, fox.accent.to_html(false), fox.display_name, book[fox]])


func _restart() -> void:
	get_tree().reload_current_scene()
