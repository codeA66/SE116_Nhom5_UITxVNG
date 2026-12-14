class_name BossDamageCrackProfile
extends Resource
## Hồ sơ vết nứt theo từng phase cho một boss. Hỗ trợ cả texture chung và mask UV vẽ từ Blender.

enum MappingMode {
	TRIPLANAR_LOCAL = 0,
	UV_TILE = 1,
	CUSTOM_UV_MASK = 2,
}

@export_group("Texture & Mapping")
@export var mapping_mode: MappingMode = MappingMode.TRIPLANAR_LOCAL
@export var crack_texture: Texture2D
@export var custom_uv_mask: Texture2D
@export var use_uv2_for_custom_mask: bool = false
@export var custom_mask_is_grayscale: bool = false

@export_group("Phases & Filters")
@export var phase_styles: Array[BossDamageCrackPhaseStyle] = []
@export_range(0.0, 1.0, 0.01) var vertex_alpha_cutoff: float = 0.0
@export var excluded_mesh_keywords: PackedStringArray = [
	"eye", "pupil", "iris", "vfx", "fx", "aura", "trail",
	"glow", "spark", "flamevfx", "flamering", "flametrail", "ember",
	"smoke", "ring", "decal", "shadow", "halo", "streak", "dust",
	"mote", "vortex", "vortices", "disc", "crown", "telegraph"
]
