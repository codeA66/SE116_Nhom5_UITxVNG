class_name BestiaryRegion
extends Resource
## Một khu trong Sổ Quái Vật: tiêu đề nhóm và các loài theo đúng thứ tự hiện.

@export var id: StringName
@export var display_name: String = ""
@export var subtitle: String = ""
@export var entries: Array[BestiaryEntryData] = []
