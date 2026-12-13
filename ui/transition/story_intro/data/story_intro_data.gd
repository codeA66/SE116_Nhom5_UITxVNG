class_name StoryIntroData
extends Resource

@export var pages: Array[StoryPageData] = []
@export_range(0.05, 1.5, 0.05) var fade_duration: float = 0.3
@export_range(0.1, 5.0, 0.05) var skip_hold_duration: float = 1.0
@export_range(0.5, 20.0, 0.1) var motion_duration: float = 7.0
