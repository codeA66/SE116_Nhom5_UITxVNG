extends SkillShrineState
## Đến gần bệ: cột năng lượng và đèn rọi mạnh lên, gió bụi trôi về bệ.
## Không làm tối màn hình: lớp phủ đọc screen texture vẽ hỏng trên bản web (màn xanh nhạt che kín, 08/12/2026).
## Rời đi thì trả lại; nhặt sách thì sang Ceremony.


func enter(_previous: StringName) -> void:
	shrine.set_presence(shrine.approach_aura, shrine.beam_approach_energy, shrine.glow_approach_energy, true, shrine.approach_time)
	_listen(shrine.player_exited, _on_player_exited)
	_listen(shrine.ceremony_started, _on_ceremony_started)


func exit() -> void:
	_unlisten(shrine.player_exited, _on_player_exited)
	_unlisten(shrine.ceremony_started, _on_ceremony_started)


func _on_player_exited() -> void:
	state_machine.transition_to(&"Idle")


func _on_ceremony_started() -> void:
	state_machine.transition_to(&"Ceremony")
