extends AnimatedSprite3D

const TEAM: Array[SpriteFrames] = [
	preload("uid://c8tialk1v2lag"),
	preload("uid://b2s0y8jqx7q3q")
]

const ANIMATIONS: Array[StringName] = [
	&"default",
	&"popcorn",
	&"sign"
]


func _ready() -> void:
	sprite_frames = TEAM.pick_random()
	await get_tree().create_timer(randf_range(0.0, 1.0)).timeout
	play(ANIMATIONS.pick_random())
