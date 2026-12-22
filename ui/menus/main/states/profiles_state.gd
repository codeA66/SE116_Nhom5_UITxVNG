extends MenuState
## Chọn hồ sơ: ô có dữ liệu -> vào game; ô trống -> chọn độ khó rồi mới vào (chỉ một độ khó mở thì vào thẳng);
## Xóa -> hộp xác nhận; Esc -> menu chính.

## Hộp phủ lên màn hồ sơ: đóng hộp thì màn hồ sơ vẫn đang hiện, chỉ trả focus về ô vừa thao tác
const OVERLAYS: Array[StringName] = [CONFIRM_DELETE, DIFFICULTY]

## Ô vừa bấm (chọn / xóa), để đóng hộp phủ thì con trỏ về đúng ô đó
var _focus_slot: int = 1


func enter(previous: StringName) -> void:
	menu.profiles_screen.refresh(menu.data, menu.registry)
	menu.profiles_screen.set_interactive(true)
	if previous in OVERLAYS:
		menu.profiles_screen.get_slot_button(_focus_slot).grab_focus.call_deferred()
	else:
		menu.logo.set_layout(MenuLogo.Layout.HIDDEN, menu.data.logo_move_time)
		menu.profiles_screen.show_screen(menu.data)
	_link(true)


func exit() -> void:
	_link(false)


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_on_back()


func _link(on: bool) -> void:
	link(menu.profiles_screen.slot_chosen, _on_slot_chosen, on)
	link(menu.profiles_screen.delete_requested, _on_delete_requested, on)
	link(menu.profiles_screen.back_pressed, _on_back, on)


func _on_slot_chosen(slot: int) -> void:
	_focus_slot = slot
	# Ô hỏng: chỉ xoá được, không vào chơi để khỏi ghi đè file
	if SaveManager.is_slot_corrupt(slot):
		menu.play_sfx(MainMenu.Sfx.BACK)
		return
	# Độ khó gắn với hồ sơ: ô đã có dữ liệu vào thẳng, chỉ hồ sơ mới mới được chọn
	if SaveManager.slot_has_save(slot):
		_link(false)
		menu.start_profile(slot)
		return
	menu.pending_new_slot = slot
	menu.play_sfx(MainMenu.Sfx.CONFIRM)
	# Chỉ còn một độ khó mở thì không có gì để chọn: vào thẳng. Mở thêm độ khó (bỏ locked trong .tres) là hộp tự hiện lại
	var choices: Array[DifficultyData] = GameState.get_difficulty_registry().get_selectable()
	if choices.size() == 1:
		_link(false)
		menu.start_profile(slot, choices[0].id)
		return
	state_machine.transition_to(DIFFICULTY)


func _on_delete_requested(slot: int) -> void:
	_focus_slot = slot
	menu.pending_delete_slot = slot
	menu.play_sfx(MainMenu.Sfx.CONFIRM)
	state_machine.transition_to(CONFIRM_DELETE)


func _on_back() -> void:
	menu.play_sfx(MainMenu.Sfx.BACK)
	menu.profiles_screen.hide_screen(menu.data)
	state_machine.transition_to(HOME)
