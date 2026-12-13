class_name BossDamageCrackProfile
extends Resource
## Hồ sơ vết nứt theo từng phase cho một boss. Thêm/đổi màu chỉ cần chỉnh file .tres.

@export var phase_styles: Array[BossDamageCrackPhaseStyle] = []
@export_range(0.0, 1.0, 0.01) var vertex_alpha_cutoff: float = 0.0
@export var excluded_mesh_keywords: PackedStringArray = [
	"eye", "pupil", "iris", "vfx", "fx", "aura", "trail",
	"glow", "spark", "flamevfx", "flamering", "flametrail", "ember",
	"smoke", "ring", "decal", "shadow", "halo", "streak", "dust",
	"mote", "vortex", "vortices", "disc", "crown", "telegraph"
]
