class_name Werewolf
extends WildEnemy
## Sói thử nghiệm dùng cùng FSM tuần tra, đuổi và hồi chiêu với quái hoang dã.

const SNARL_BITE_SFX: AudioStream = preload("res://assets/audio/sfx/enemies/wildlife/wolf_snarl_bite.ogg")

var _snarl_sfx: AudioStreamPlayer3D


func _ready() -> void:
	super()
	_snarl_sfx = AudioStreamPlayer3D.new()
	_snarl_sfx.name = &"SnarlSound"
	_snarl_sfx.stream = SNARL_BITE_SFX
	_snarl_sfx.bus = &"SFX"
	_snarl_sfx.unit_size = 24.0
	_snarl_sfx.max_distance = 36.0
	_snarl_sfx.attenuation_filter_cutoff_hz = 20500.0
	_snarl_sfx.attenuation_filter_db = 0.0
	add_child(_snarl_sfx)
	skill_started.connect(_on_snarl_skill_started)


func _on_snarl_skill_started(_skill: EnemySkillData) -> void:
	if _snarl_sfx != null:
		var base_pitch: float = 1.18 if self is WerewolfCub else 1.0
		_snarl_sfx.pitch_scale = base_pitch * randf_range(0.93, 1.07)
		_snarl_sfx.play()
