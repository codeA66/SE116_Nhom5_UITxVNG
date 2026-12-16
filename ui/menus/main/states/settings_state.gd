extends MenuState
## Màn Cài đặt (khung dùng chung với menu tạm dừng và màn Tab). Quay lại / Esc -> menu chính;
## Esc lúc đang chờ phím mới chỉ huỷ việc chờ.


func enter(_previous: StringName) -> void:
	menu.logo.set_layout(MenuLogo.Layout.HIDDEN, menu.data.logo_move_time)
	menu.settings_screen.show_screen(menu.data)
	link(menu.settings_screen.back_pressed, _on_back, true)
	link(menu.settings_screen.panel.sound_requested, _on_panel_sound, true)


func exit() -> void:
	link(menu.settings_screen.back_pressed, _on_back, false)
	link(menu.settings_screen.panel.sound_requested, _on_panel_sound, false)
	menu.settings_screen.hide_screen(menu.data)


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		if menu.settings_screen.panel.handle_cancel():
			menu.play_sfx(MainMenu.Sfx.OPTION)
			return
		_on_back()


func _on_panel_sound(kind: StringName) -> void:
	match kind:
		&"page":
			menu.play_sfx(MainMenu.Sfx.TAB)
		&"option", &"confirm":
			menu.play_sfx(MainMenu.Sfx.OPTION)


func _on_back() -> void:
	menu.play_sfx(MainMenu.Sfx.OPTION)
	state_machine.transition_to(HOME)
