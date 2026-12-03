class_name RangedAttack
extends Node
## Add as a child of a Unit and assign it to Unit.attack.
## Launches a projectile at a target with a chance to miss.

@export var projectile_scene: PackedScene
@export_range(0.0, 100.0) var hit_chance_percent := 50.0  ## Before any distance falloff.
@export var hit_chance_falloff: Curve ## X = distance in cells, Y = multiplier. No change if null.
@export_range(0, 99) var max_range := 0 ## In hex distance, 0 = unlimited.
@export var damage := 50
@export var launch_height := 0.8 
@export var windup := 0.1  ## seconds in THROWING before the projectile is released
@export var recovery := 0.2  ## seconds in THROWING after the release

@onready var _unit: Unit = get_parent()


## Returns false if there is no other standing unit, it is out of range, or the thrower is busy.
func throw_at_nearest() -> bool:
	var target := _unit.board.nearest_unit(_unit)
	return target != null and throw_at(target.hex)


func in_range(cell: Vector2i) -> bool:
	return max_range <= 0 or _unit.board.grid.distance(_unit.hex, cell) <= max_range


## Chance (0 - 100) that a throw at the cell lands on it.
func hit_chance_at(cell: Vector2i) -> float:
	var chance := hit_chance_percent
	if hit_chance_falloff:
		chance *= hit_chance_falloff.sample(_unit.board.grid.distance(_unit.hex, cell))
	return clampf(chance, 0.0, 100.0)


## On a miss the projectile lands on a random neighboring cell instead.
## Whoever is standing on the landing cell when it arrives takes damage.
## Returns false if the thrower is busy or the cell is beyond max_range.
func throw_at(cell: Vector2i) -> bool:
	if not _unit.can_act() or not in_range(cell):
		return false
	
	if randf() * 100.0 >= hit_chance_at(cell):
		cell = _unit.board.grid.neighbors(cell).pick_random()
	
	_unit.state = Unit.State.THROWING
	_unit.sprite.play("swipe")
	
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
