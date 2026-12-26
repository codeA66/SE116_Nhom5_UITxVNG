extends RhinoPillarController
## Chỉ tìm cột trong sân chứa boss này, không quét cả màn hình chờ hay sân khác đang mở.


func _find_arena_search_root(owner_boss: Node) -> Node:
	var node := owner_boss
	while node and not node is CoopStage:
		node = node.get_parent()
	return node if node else super(owner_boss)
