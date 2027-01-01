class_name SeasonalSkin
extends Resource

@export var panda: SpriteFrames
@export var background: SpriteFrames
@export var fence: Texture2D
@export var gate: Texture2D

@export_range(1, 12) var start_month: int = 1
@export_range(1, 31) var start_day: int = 1
@export_range(1, 12) var end_month: int = 12
@export_range(1, 31) var end_day: int = 31


func is_active(date: Dictionary) -> bool:
	var today: int = date.month * 100 + date.day
	var start := start_month * 100 + start_day
	var end := end_month * 100 + end_day
	if start <= end:
		return today >= start and today <= end
	return today >= start or today <= end # wraps past new year
