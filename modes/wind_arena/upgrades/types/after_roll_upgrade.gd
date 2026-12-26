class_name AfterRollUpgrade
extends DamageUpgrade
## Chỉ mạnh ở nhát chém ngay sau khi lăn.


func applies(fox: ArenaFox) -> bool:
	return fox.upgrades.is_after_roll
