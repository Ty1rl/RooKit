class_name RangedAttack
extends Node
## Add as a child of a Unit.

@export var projectile_scene: PackedScene
@export_range(0.0, 100.0) var hit_chance_percent := 70.0
@export var damage := 100
@export var launch_height := 0.8 
@export var windup := 0.2  ## seconds in THROWING before the projectile is released
@export var recovery := 0.2  ## seconds in THROWING after the release

@onready var _unit: Unit = get_parent()


## Returns false if there is no other standing unit or the thrower is busy.
func throw_at_nearest() -> bool:
	var target := _unit.board.nearest_unit(_unit)
	return target != null and throw_at(target.hex)


## On a miss the projectile lands on a random neighboring cell instead.
## Whoever is standing on the landing cell when it arrives takes damage.
## Returns false if the thrower is busy.
func throw_at(cell: Vector2i) -> bool:
	if not _unit.can_act():
		return false
	
	if randf() * 100.0 >= hit_chance_percent:
		cell = _unit.board.grid.neighbors(cell).pick_random()
	
	_unit.state = Unit.State.THROWING
	
	var tween := create_tween()  # dies with the unit, cancelling the throw
	tween.tween_interval(windup)
	tween.tween_callback(_release.bind(cell))
	tween.tween_interval(recovery)
	tween.tween_callback(_unit.rest)
	
	return true


func _release(cell: Vector2i) -> void:
	var projectile: Projectile = projectile_scene.instantiate()
	projectile.position = _unit.position + Vector3.UP * launch_height
	_unit.board.add_child(projectile)
	projectile.launch(cell, damage, _unit.team)
