class_name HaloUpgrade
extends ArenaUpgrade
## Vòng Cổ Thần: cả đội được tặng trước khi gặp trùm, không nằm trong các lựa chọn.

@export var halo_scene: PackedScene
@export_range(0.0, 10.0, 0.1, "suffix:s") var charge_time: float = 2.0
## Cộng thẳng vào nhát kiếm sau khi các nâng cấp khác đã nhân; 100 = một đòn chuẩn
@export_range(0, 1000, 10) var bonus_damage: int = 100


func on_added(fox: ArenaFox) -> void:
	if fox.halo:
		return
	fox.halo = halo_scene.instantiate() as ArenaHalo
	fox.halo.configure(fox, charge_time, bonus_damage)
	fox.add_child(fox.halo)
