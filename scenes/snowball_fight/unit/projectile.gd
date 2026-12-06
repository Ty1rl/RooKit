class_name Projectile
extends Node3D
## Flies in an arc to a cell, damages whoever is standing there on arrival, then frees itself.
## Must be a child of the GameBoard and positioned at its launch point before calling launch().

signal landed  ## After the hit has been resolved.

@export var speed := 12.0  ## world units per second
@export var arc_height := 2.5
@export var impact_height := 0.5


func launch(cell: Vector2i, damage: int, attacker_team: int) -> void:
	var board: GameBoard = get_parent()
	var from := position
	var to := board.grid.hex_to_local(cell) + Vector3.UP * impact_height
	var tween := create_tween()
	tween.tween_method(_fly.bind(from, to), 0.0, 1.0, from.distance_to(to) / speed)
	tween.tween_callback(board.hit_cell.bind(cell, damage, attacker_team))
	tween.tween_callback(landed.emit)
	tween.tween_callback(queue_free)


func _fly(t: float, from: Vector3, to: Vector3) -> void:
	position = from.lerp(to, t) + Vector3.UP * (arc_height * 4.0 * t * (1.0 - t))
