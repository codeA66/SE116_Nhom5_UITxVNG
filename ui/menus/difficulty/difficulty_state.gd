extends MenuState
## Chọn độ khó cho hồ sơ mới (bấm ô trống), hộp phủ lên màn hồ sơ. Chọn -> vào game; Quay lại / Esc -> về hồ sơ.
## Độ khó gắn với hồ sơ, không đổi được: ô đã có dữ liệu vào thẳng game, không qua state này.


func enter(_previous: StringName) -> void:
	menu.profiles_screen.set_interactive(false)
	menu.difficulty_screen.setup(GameState.get_difficulty_registry())
	menu.difficulty_screen.show_screen(menu.data)
	_link(true)


func exit() -> void:
	_link(false)
	menu.difficulty_screen.hide_screen(menu.data)


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		_on_back()


func _link(on: bool) -> void:
	link(menu.difficulty_screen.chosen, _on_chosen, on)
	link(menu.difficulty_screen.back_pressed, _on_back, on)


func _on_chosen(difficulty_id: StringName) -> void:
	_link(false)
	menu.start_profile(menu.pending_new_slot, difficulty_id)


func _on_back() -> void:
	menu.play_sfx(MainMenu.Sfx.BACK)
	state_machine.transition_to(PROFILES)
