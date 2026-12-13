class_name PathCheckpoint3D
extends Marker3D
## A stop on a PathQueue3D's path. Characters wait here while the CheckpointStep3D
## children run top to bottom.

## Emitted when a follower may leave this checkpoint.
signal follower_released(follower: PathFollower3D)

## Remove the character after the last step instead of letting it walk on.
## GroupCheckpoint3D overrides this: it despawns exactly when it has an exit_point.
@export var despawns_character := false

## Distance along the path of this checkpoint.
var offset: float


func _ready() -> void:
	assert(get_parent() is PathQueue3D, "PathCheckpoint3D must be a direct child of a PathQueue3D.")
	offset = (get_parent() as PathQueue3D).curve.get_closest_offset(position)


## Closed checkpoints don't accept arrivals, followers queue up behind them.
func is_open() -> bool:
	return true


## Distance at which the next arriving follower stops.
func stop_distance(_spacing: float) -> float:
	return offset


## Starts this checkpoint for a follower.
## follower_released is emitted when the follower may leave.
func arrive(follower: PathFollower3D) -> void:
	await play_steps(self, follower)
	follower_released.emit(follower)


## Called when a follower is pulled out of the queue.
func forget(_follower: PathFollower3D) -> void:
	pass


func play_steps(container: Node, follower: PathFollower3D = null) -> void:
	var character := follower.sprite if follower else null
	if container is CheckpointStep3D:
		if not (follower and follower.is_removed):
			await container.play(character)
	elif container:
		for child in container.get_children():
			if follower and follower.is_removed:
				return
			if child is CheckpointStep3D:
				await child.play(character)
