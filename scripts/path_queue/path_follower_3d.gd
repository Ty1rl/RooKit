class_name PathFollower3D
extends PathFollow3D
## A character riding a PathQueue3D's path.

var character: Node3D
var sprite: AnimatedSprite3D
var speed: float
var walk_animation: StringName
var distance := 0.0 # Copy of progress, so comparisons are exact.
var next_checkpoint := 0
var is_at_checkpoint := false
var is_removed := false

var _walk_tween: Tween


func _init() -> void:
	loop = false
	rotation_mode = PathFollow3D.ROTATION_NONE


func move_to(new_distance: float) -> void:
	var previous_position := global_position
	distance = new_distance
	progress = new_distance
	face(global_position - previous_position)


## Flips the sprite to match a world-space movement, as seen from the active camera.
func face(movement: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var screen_dx := movement.dot(camera.global_basis.x)
	if not is_zero_approx(screen_dx):
		sprite.flip_h = screen_dx < 0.0


## Walks the character off the path to a global position, at this follower's speed.
func walk_to(target: Vector3) -> void:
	if is_removed:
		return
	face(target - character.global_position)
	sprite.play(walk_animation)
	_walk_tween = create_tween()
	_walk_tween.tween_property(character, "global_position", target, character.global_position.distance_to(target) / speed)
	await _walk_tween.finished


## Marks this follower as gone and wakes any checkpoint coroutine still waiting on it.
func remove() -> void:
	is_removed = true
	if _walk_tween and _walk_tween.is_running():
		_walk_tween.kill()
		_walk_tween.finished.emit() # kill() doesn't emit it, so the await in walk_to would hang.
	sprite.animation_finished.emit() # Same for a step awaiting this character's animation.
