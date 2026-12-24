class_name MainMenu
extends Node
## Menu chính: nền là khu trung tâm (camera bay chậm), giao diện chia màn, chuyển màn bằng FSM node
## (StateMachine/Title, Home, Profiles, ConfirmDelete, Settings, Difficulty). Thêm màn mới = thêm MenuScreen + MenuState,
## không sửa các màn cũ. Script này chỉ giữ tham chiếu dùng chung, âm thanh và việc vào game.

enum Sfx { MOVE, CONFIRM, BACK, DELETE, OPTION, TAB }

const STORY_INTRO_FLAG: StringName = &"intro.story_seen"
const STORY_INTRO_REQUIRED_FLAG: StringName = &"intro.story_required"
## Chơi hai người qua mạng. Chỉ giữ đường dẫn để mở menu không phải nạp cả màn chơi
const TWO_FOXES_SCENE: String = "res://modes/two_foxes/net/session/two_foxes_online.tscn"

@export var data: MainMenuData
@export var registry: ZoneRegistry

## Ô đang chờ xác nhận xóa (state hồ sơ đặt, state xác nhận đọc)
var pending_delete_slot: int = 1
## Ô trống đang chờ chọn độ khó (state hồ sơ đặt, state độ khó đọc)
var pending_new_slot: int = 1

var _launching: bool = false
var _sfx: Dictionary[Sfx, AudioStreamPlayer] = {}

@onready var logo: MenuLogo = $UI/Root/Logo
@onready var title_screen: TitleScreen = $UI/Root/TitleScreen
@onready var home_screen: HomeScreen = $UI/Root/HomeScreen
@onready var profiles_screen: ProfilesScreen = $UI/Root/ProfilesScreen
@onready var settings_screen: SettingsScreen = $UI/Root/SettingsScreen
@onready var confirm_screen: ConfirmScreen = $UI/Root/ConfirmScreen
@onready var difficulty_screen: DifficultyScreen = $UI/Root/DifficultyScreen
@onready var _state_machine: StateMachine = $StateMachine
@onready var _fade: ColorRect = $UI/Root/Fade
@onready var _story_intro: StoryIntro = $UI/Root/StoryIntro
@onready var _music: AudioStreamPlayer = $Audio/Music
## Nền menu; nền nào có play_launch() thì được diễn hiệu ứng trước khi vào hành trình mới
@onready var _backdrop: Node = $Background/MenuBackground


func _ready() -> void:
	_sfx = {
		Sfx.MOVE: $Audio/Move,
		Sfx.CONFIRM: $Audio/Confirm,
		Sfx.BACK: $Audio/Back,
		Sfx.DELETE: $Audio/Delete,
		Sfx.OPTION: $Audio/Option,
		Sfx.TAB: $Audio/Tab,
	}
	logo.set_text(data.title_text)
	title_screen.setup(data)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	if _music.stream:
		_music.play()
	_fade.color.a = 1.0
	create_tween().tween_property(_fade, ^"color:a", 0.0, data.intro_fade_time)
	logo.play_reveal()


func _unhandled_input(event: InputEvent) -> void:
	if _launching:
		return
	var state := _state_machine.current_state as MenuState
	if state:
		state.handle_input(event)


func play_sfx(kind: Sfx) -> void:
	var player: AudioStreamPlayer = _sfx.get(kind)
	# Chưa có file âm thanh thì bỏ qua (chỗ cắm sẵn trong scene)
	if player and player.stream:
		if kind == Sfx.MOVE:
			player.pitch_scale = randf_range(0.94, 1.06)
		elif kind == Sfx.CONFIRM or kind == Sfx.OPTION or kind == Sfx.TAB:
			player.pitch_scale = randf_range(0.96, 1.04)
		else:
			player.pitch_scale = 1.0
		player.play()


## Vào game với ô hồ sơ đã chọn: có dữ liệu thì chơi tiếp ở checkpoint (giữ độ khó của hồ sơ), trống thì bắt đầu
## hành trình mới (khu trung tâm) với difficulty_id (rỗng = mặc định). Khóa menu ngay để bấm liên tục không gọi
## chuyển cảnh hai lần.
func start_profile(slot: int, difficulty_id: StringName = &"") -> void:
	# Ô hỏng không phải ô trống: bắt đầu mới ở đây sẽ ghi đè mất file của người chơi
	if _launching or SaveManager.is_slot_corrupt(slot):
		return
	_launching = true
	play_sfx(Sfx.CONFIRM)
	get_viewport().gui_release_focus()
	SaveManager.select_slot(slot)
	var is_new := not SaveManager.load_game()
	if is_new:
		var fresh := PlayerProgress.new()
		fresh.difficulty_id = difficulty_id
		# Nếu tắt game giữa intro, hồ sơ được lưu ngay dưới đây vẫn biết cần chiếu lại.
		fresh.flags[STORY_INTRO_REQUIRED_FLAG] = true
		GameState.replace_progress(fresh)
		SaveManager.save_game()
	if _music.playing:
		create_tween().tween_property(_music, ^"volume_db", -40.0, data.screen_fade_time * 2.0)
	if GameState.has_flag(STORY_INTRO_REQUIRED_FLAG) and not GameState.has_flag(STORY_INTRO_FLAG):
		if _backdrop and _backdrop.has_method(&"play_launch"):
			await _backdrop.call(&"play_launch")
		if _story_intro.play():
			SceneManager.prefetch_opening()
			await _story_intro.finished
			# Mốc intro độc lập với checkpoint và cảnh camera trong Hub.
			GameState.set_flag_permanent(STORY_INTRO_FLAG)
			SaveManager.save_game()
			SceneManager.go_to_last_checkpoint(_story_intro)
			return
	SceneManager.go_to_last_checkpoint()


## Đấu Boss: không đụng hồ sơ nào (BossRush thay tiến trình tạm, trả lại khi xong)
func start_boss_rush() -> void:
	if _launching:
		return
	_launching = true
	play_sfx(Sfx.CONFIRM)
	get_viewport().gui_release_focus()
	if _music.playing:
		create_tween().tween_property(_music, ^"volume_db", -40.0, data.screen_fade_time * 2.0)
	if not BossRush.start():
		_launching = false


## Hai cáo một sợi dây: chế độ riêng, không đọc cũng không ghi hồ sơ nào
func start_two_foxes() -> void:
	if _launching:
		return
	_launching = true
	play_sfx(Sfx.CONFIRM)
	get_viewport().gui_release_focus()
	var tween := create_tween()
	tween.tween_property(_fade, ^"color:a", 1.0, data.screen_fade_time)
	if _music.playing:
		tween.parallel().tween_property(_music, ^"volume_db", -40.0, data.screen_fade_time)
	await tween.finished
	if get_tree().change_scene_to_file(TWO_FOXES_SCENE) != OK:
		_launching = false
		_fade.color.a = 0.0


func is_launching() -> bool:
	return _launching


func quit_game() -> void:
	_launching = true
	play_sfx(Sfx.BACK)
	var tween := create_tween()
	tween.tween_property(_fade, ^"color:a", 1.0, data.screen_fade_time)
	tween.tween_callback(get_tree().quit)


func _on_focus_changed(_control: Control) -> void:
	if not _launching:
		play_sfx(Sfx.MOVE)
